import sys
from datetime import UTC, datetime, timedelta
from pathlib import Path
from unittest.mock import patch

backend_dir = str(Path(__file__).resolve().parents[1])
if backend_dir not in sys.path:
    sys.path.insert(0, backend_dir)

import pytest
from fastapi import HTTPException
from sqlalchemy import select

from app.api.routes.auth import login
from app.api.routes.password_reset import forgot_password, reset_password, verify_otp
from app.core.security import hash_password, verify_password
from app.db.init_db import init_db
from app.db.session import SessionLocal
from app.models import PasswordResetToken, User, Village
from app.schemas.auth import LoginRequest
from app.schemas.password_reset import (
    ForgotPasswordRequest,
    ResetPasswordRequest,
    VerifyOtpRequest,
)
from app.services.email_service import (
    EmailAuthenticationError,
    EmailConnectionError,
    EmailNotConfiguredError,
)
from app.services.sms_service import (
    SMSDeliveryError,
    SMSNotConfiguredError,
)


@pytest.fixture(scope="module", autouse=True)
def setup_test_db():
    init_db()
    with SessionLocal() as db:
        v = db.scalar(select(Village).where(Village.name == "Suite Village"))
        if not v:
            v = Village(
                name="Suite Village",
                district="Pune",
                taluka="Haveli",
                latitude=18.5204,
                longitude=73.8567,
                boundary_radius_km=3.0,
            )
            db.add(v)
            db.flush()

        # Clear any conflicting user who holds 9876543210 from prior test runs
        conflicting_phone_user = db.scalar(
            select(User).where(User.phone_number == "9876543210", User.email != "ramesh_citizen@example.com")
        )
        if conflicting_phone_user:
            conflicting_phone_user.phone_number = None
            db.flush()

        # Seed primary test citizen
        u1 = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
        if not u1:
            u1 = User(
                full_name="Ramesh Patil",
                email="ramesh_citizen@example.com",
                phone_number="9876543210",
                password_hash=hash_password("OldPassword@123"),
                role="citizen",
                is_active=True,
                village_id=v.id,
            )
            db.add(u1)
        else:
            u1.phone_number = "9876543210"
            u1.password_hash = hash_password("OldPassword@123")
            u1.is_active = True

        # Seed user without phone number
        u2 = db.scalar(select(User).where(User.email == "nophone_user@example.com"))
        if not u2:
            u2 = User(
                full_name="No Phone User",
                email="nophone_user@example.com",
                phone_number=None,
                password_hash=hash_password("OldPassword@123"),
                role="citizen",
                is_active=True,
                village_id=v.id,
            )
            db.add(u2)

        db.commit()

    yield

@pytest.fixture
def db():
    session = SessionLocal()
    try:
        yield session
    finally:
        session.close()


def _clear_cooldown(db, user_id):
    tokens = db.scalars(select(PasswordResetToken).where(PasswordResetToken.user_id == user_id)).all()
    for t in tokens:
        t.created_at = datetime.now(UTC) - timedelta(seconds=70)
    db.commit()


# ---------------------------------------------------------------------------
# Test 1: Valid email address with OTP delivery (Mock SMTP success)
# ---------------------------------------------------------------------------
def test_1_valid_email_otp_delivery(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        mock_email.return_value = {"status": "sent", "recipient": "r****h@example.com"}

        req = ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email")
        res = forgot_password(payload=req, db=db)

        assert res.channel == "email"
        assert res.delivery_status == "delivered"
        assert "@example.com" in res.recipient_masked
        assert res.recipient_masked.startswith("r")

        # Verify send_password_reset_otp was dispatched with 6-digit OTP
        assert mock_email.called
        call_args = mock_email.call_args[1]
        assert call_args["recipient_email"] == "ramesh_citizen@example.com"
        assert len(call_args["otp"]) == 6
        assert call_args["otp"].isdigit()

        # Verify HMAC-SHA256 hashed OTP in database
        tok = db.scalar(
            select(PasswordResetToken)
            .where(PasswordResetToken.user_id == user.id)
            .order_by(PasswordResetToken.created_at.desc())
            .limit(1)
        )
        assert tok is not None
        assert tok.otp_hash != call_args["otp"]
        assert len(tok.otp_hash) == 64


# ---------------------------------------------------------------------------
# Test 2: Valid mobile number with SMS delivery (Mock SMS gateway success)
# ---------------------------------------------------------------------------
def test_2_valid_mobile_sms_delivery(db):
    user = db.scalar(select(User).where(User.phone_number == "9876543210"))
    _clear_cooldown(db, user.id)

    with patch("app.api.routes.password_reset.send_sms_otp") as mock_sms:
        mock_sms.return_value = {"status": "sent", "recipient": "******3210"}

        req = ForgotPasswordRequest(email="9876543210", channel="sms")
        res = forgot_password(payload=req, db=db)

        assert res.channel == "sms"
        assert res.delivery_status == "delivered"
        assert "******3210" in res.recipient_masked

        assert mock_sms.called
        call_args = mock_sms.call_args[1]
        assert call_args["phone_number"] == "9876543210"
        assert len(call_args["otp"]) == 6


# ---------------------------------------------------------------------------
# Test 3: Invalid email / mobile formatting & non-existent accounts
# ---------------------------------------------------------------------------
def test_3_invalid_input_and_nonexistent_account(db):
    # Non-existent account returns neutral response without leaking existence
    req_unknown = ForgotPasswordRequest(email="unknown_citizen_999@example.com", channel="email")
    res_unknown = forgot_password(payload=req_unknown, db=db)
    assert res_unknown.delivery_status == "unregistered"
    assert "registered" in res_unknown.message

    # Invalid Indian phone number format returns 422
    with pytest.raises(HTTPException) as exc_info:
        forgot_password(payload=ForgotPasswordRequest(email="12345", channel="sms"), db=db)
    assert exc_info.value.status_code == 422

    # Account without registered phone requesting SMS returns 400
    u_nophone = db.scalar(select(User).where(User.email == "nophone_user@example.com"))
    _clear_cooldown(db, u_nophone.id)
    with pytest.raises(HTTPException) as exc_info:
        forgot_password(payload=ForgotPasswordRequest(email="nophone_user@example.com", channel="sms"), db=db)
    assert exc_info.value.status_code == 400
    assert "No registered mobile number" in exc_info.value.detail


# ---------------------------------------------------------------------------
# Test 4: Expired OTP
# ---------------------------------------------------------------------------
def test_4_expired_otp(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    captured_otp = None
    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        def capture(**kwargs):
            nonlocal captured_otp
            captured_otp = kwargs["otp"]
            return {"status": "sent"}
        mock_email.side_effect = capture
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # Expire token in DB
    token = db.scalar(
        select(PasswordResetToken)
        .where(PasswordResetToken.user_id == user.id, PasswordResetToken.used_at.is_(None))
        .order_by(PasswordResetToken.created_at.desc())
        .limit(1)
    )
    token.expires_at = datetime.now(UTC) - timedelta(minutes=10)
    db.commit()

    with pytest.raises(HTTPException) as exc_info:
        verify_otp(payload=VerifyOtpRequest(email="ramesh_citizen@example.com", otp=captured_otp), db=db)
    assert exc_info.value.status_code == 400
    assert "expired" in exc_info.value.detail.lower()


# ---------------------------------------------------------------------------
# Test 5: Incorrect OTP increments attempt counter
# ---------------------------------------------------------------------------
def test_5_incorrect_otp_increments_attempts(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        mock_email.return_value = {"status": "sent"}
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # Submit wrong OTP
    with pytest.raises(HTTPException) as exc_info:
        verify_otp(payload=VerifyOtpRequest(email="ramesh_citizen@example.com", otp="000000"), db=db)
    assert exc_info.value.status_code == 400
    assert "attempt" in exc_info.value.detail.lower()

    # Check attempt count is 1 in DB
    tok = db.scalar(
        select(PasswordResetToken)
        .where(PasswordResetToken.user_id == user.id, PasswordResetToken.used_at.is_(None))
        .order_by(PasswordResetToken.created_at.desc())
        .limit(1)
    )
    assert tok.attempts == 1


# ---------------------------------------------------------------------------
# Test 6: Reused OTP is blocked once used
# ---------------------------------------------------------------------------
def test_6_reused_otp_blocked(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    captured_otp = None
    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        def capture(**kwargs):
            nonlocal captured_otp
            captured_otp = kwargs["otp"]
            return {"status": "sent"}
        mock_email.side_effect = capture
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # Use OTP successfully for reset
    reset_res = reset_password(
        payload=ResetPasswordRequest(
            email="ramesh_citizen@example.com",
            otp=captured_otp,
            new_password="TempPassword@123",
        ),
        db=db,
    )
    assert reset_res.delivery_status == "completed"

    # Reusing the same OTP must fail
    with pytest.raises(HTTPException) as exc_info:
        reset_password(
            payload=ResetPasswordRequest(
                email="ramesh_citizen@example.com",
                otp=captured_otp,
                new_password="AnotherPassword@123",
            ),
            db=db,
        )
    assert exc_info.value.status_code == 400
    assert "invalid or expired" in exc_info.value.detail.lower()


# ---------------------------------------------------------------------------
# Test 7: Resend OTP invalidates older tokens
# ---------------------------------------------------------------------------
def test_7_resend_otp_invalidates_older_token(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    otp1 = None
    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        def cap1(**k):
            nonlocal otp1
            otp1 = k["otp"]
            return {"status": "sent"}
        mock_email.side_effect = cap1
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # Fast forward cooldown
    _clear_cooldown(db, user.id)

    otp2 = None
    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        def cap2(**k):
            nonlocal otp2
            otp2 = k["otp"]
            return {"status": "sent"}
        mock_email.side_effect = cap2
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # Verify older token has used_at set and latest token is active
    tokens = db.scalars(
        select(PasswordResetToken)
        .where(PasswordResetToken.user_id == user.id)
        .order_by(PasswordResetToken.created_at.desc())
    ).all()
    assert tokens[0].used_at is None
    assert tokens[1].used_at is not None

    # First OTP must now fail
    with pytest.raises(HTTPException) as exc_info:
        verify_otp(payload=VerifyOtpRequest(email="ramesh_citizen@example.com", otp=otp1), db=db)
    assert exc_info.value.status_code == 400


# ---------------------------------------------------------------------------
# Test 8: Max attempts lockout (Invalidated after 5 failed tries)
# ---------------------------------------------------------------------------
def test_8_max_attempts_lockout(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    captured_otp = None
    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        def capture(**kwargs):
            nonlocal captured_otp
            captured_otp = kwargs["otp"]
            return {"status": "sent"}
        mock_email.side_effect = capture
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # 4 wrong attempts
    for i in range(1, 5):
        with pytest.raises(HTTPException) as exc_info:
            verify_otp(payload=VerifyOtpRequest(email="ramesh_citizen@example.com", otp=f"{i:06d}"), db=db)
        assert exc_info.value.status_code == 400
        assert f"{5 - i} attempt" in exc_info.value.detail.lower()

    # 5th failed attempt invalidates the token
    with pytest.raises(HTTPException) as exc_info:
        verify_otp(payload=VerifyOtpRequest(email="ramesh_citizen@example.com", otp="999999"), db=db)
    assert exc_info.value.status_code == 400
    assert "invalidated" in exc_info.value.detail.lower()


# ---------------------------------------------------------------------------
# Test 9: SMTP Authentication Error Handling (Returns 502, no fake success)
# ---------------------------------------------------------------------------
def test_9_smtp_authentication_error(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        mock_email.side_effect = EmailAuthenticationError("Username and Password not accepted")

        with pytest.raises(HTTPException) as exc_info:
            forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

        assert exc_info.value.status_code == 502
        assert "SMTP authentication error" in exc_info.value.detail


# ---------------------------------------------------------------------------
# Test 10: SMS Provider Failure Handling (Returns 503/502, no fake success)
# ---------------------------------------------------------------------------
def test_10_sms_provider_failure(db):
    user = db.scalar(select(User).where(User.phone_number == "9876543210"))
    _clear_cooldown(db, user.id)

    # Case A: SMS Gateway Not Configured (Returns 503)
    with patch("app.api.routes.password_reset.send_sms_otp") as mock_sms:
        mock_sms.side_effect = SMSNotConfiguredError("SMS gateway API key not set")

        with pytest.raises(HTTPException) as exc_info:
            forgot_password(payload=ForgotPasswordRequest(email="9876543210", channel="sms"), db=db)
        assert exc_info.value.status_code == 503
        assert "SMS gateway is not configured" in exc_info.value.detail

    # Case B: SMS Provider Delivery Rejection (Returns 502)
    _clear_cooldown(db, user.id)
    with patch("app.api.routes.password_reset.send_sms_otp") as mock_sms:
        mock_sms.side_effect = SMSDeliveryError("Insufficient provider wallet balance")

        with pytest.raises(HTTPException) as exc_info:
            forgot_password(payload=ForgotPasswordRequest(email="9876543210", channel="sms"), db=db)
        assert exc_info.value.status_code == 502
        assert "SMS delivery failed" in exc_info.value.detail


# ---------------------------------------------------------------------------
# Test 11: Successful Password Reset End-to-End
# ---------------------------------------------------------------------------
def test_11_successful_password_reset(db):
    user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    _clear_cooldown(db, user.id)

    captured_otp = None
    with patch("app.api.routes.password_reset.send_password_reset_otp") as mock_email:
        def capture(**kwargs):
            nonlocal captured_otp
            captured_otp = kwargs["otp"]
            return {"status": "sent"}
        mock_email.side_effect = capture
        forgot_password(payload=ForgotPasswordRequest(email="ramesh_citizen@example.com", channel="email"), db=db)

    # Step: Verify OTP
    v_res = verify_otp(payload=VerifyOtpRequest(email="ramesh_citizen@example.com", otp=captured_otp), db=db)
    assert v_res.valid is True

    # Step: Reset Password
    r_res = reset_password(
        payload=ResetPasswordRequest(
            email="ramesh_citizen@example.com",
            otp=captured_otp,
            new_password="BrandNewSecurePassword#2026",
        ),
        db=db,
    )
    assert r_res.delivery_status == "completed"

    # Step: Verify password hash updated in DB
    updated_user = db.scalar(select(User).where(User.email == "ramesh_citizen@example.com"))
    assert verify_password("BrandNewSecurePassword#2026", updated_user.password_hash)


# ---------------------------------------------------------------------------
# Test 12: Login with New Password Succeeds
# ---------------------------------------------------------------------------
def test_12_login_with_new_password_succeeds(db):
    res = login(
        payload=LoginRequest(
            email="ramesh_citizen@example.com",
            password="BrandNewSecurePassword#2026",
        ),
        db=db,
    )
    assert res.access_token is not None
    assert res.token_type == "bearer"


# ---------------------------------------------------------------------------
# Test 13: Login with Old Password Fails
# ---------------------------------------------------------------------------
def test_13_login_with_old_password_fails(db):
    with pytest.raises(HTTPException) as exc_info:
        login(
            payload=LoginRequest(
                email="ramesh_citizen@example.com",
                password="OldPassword@123",
            ),
            db=db,
        )
    assert exc_info.value.status_code == 401
    assert "Invalid email/mobile number or password" in exc_info.value.detail
