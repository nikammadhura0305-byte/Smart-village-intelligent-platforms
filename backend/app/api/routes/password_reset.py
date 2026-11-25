import hashlib
import hmac
import logging
import re
import secrets
from datetime import UTC, datetime, timedelta

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.security import hash_password
from app.db.session import get_db
from app.models import PasswordResetToken, User
from app.schemas.password_reset import (
    ForgotPasswordRequest,
    ForgotPasswordResponse,
    ResetPasswordRequest,
    VerifyOtpRequest,
    VerifyOtpResponse,
)
from app.services.email_service import (
    EmailAuthenticationError,
    EmailConnectionError,
    EmailNotConfiguredError,
    EmailRecipientRefusedError,
    mask_email,
    send_password_reset_otp,
)
from app.services.sms_service import (
    InvalidPhoneNumberError,
    SMSDeliveryError,
    SMSNotConfiguredError,
    mask_phone_number,
    send_sms_otp,
    validate_indian_phone_number,
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/auth", tags=["password-reset"])

OTP_EXPIRY_MINUTES = 5
OTP_MAX_ATTEMPTS = 5
OTP_REQUEST_COOLDOWN_SECONDS = 60


def get_otp_hash(user_id: int, otp: str) -> str:
    message = f"{user_id}:{otp}".encode("utf-8")
    return hmac.new(
        settings.secret_key.encode("utf-8"),
        message,
        hashlib.sha256,
    ).hexdigest()


def to_utc(value: datetime) -> datetime:
    if value.tzinfo is None:
        return value.replace(tzinfo=UTC)
    return value.astimezone(UTC)


def is_phone_number(val: str) -> bool:
    cleaned = re.sub(r"[\s\-\(\)\.]", "", val)
    return cleaned.isdigit() or (cleaned.startswith("+") and cleaned[1:].isdigit())


@router.post(
    "/forgot-password",
    response_model=ForgotPasswordResponse,
)
def forgot_password(
    payload: ForgotPasswordRequest,
    db: Session = Depends(get_db),
) -> ForgotPasswordResponse:
    raw_identifier = str(payload.email).strip()
    identifier_lower = raw_identifier.lower()

    # Determine channel and normalized lookup
    channel = payload.channel.lower().strip()
    clean_phone: str | None = None

    if is_phone_number(raw_identifier):
        try:
            clean_phone = validate_indian_phone_number(raw_identifier)
        except InvalidPhoneNumberError as e:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=str(e),
            )
        if channel == "auto":
            channel = "sms"
    else:
        if channel == "auto":
            channel = "email"

    # Search user account by email or phone number
    user = None
    if clean_phone:
        user = db.scalar(select(User).where(User.phone_number == clean_phone))
        if user is None:
            user = db.scalar(select(User).where(func.lower(User.email) == identifier_lower))
    else:
        user = db.scalar(select(User).where(func.lower(User.email) == identifier_lower))

    # Generic security message when account doesn't exist
    generic_neutral_msg = (
        "If this account is registered with GramSaksham, a verification OTP will be dispatched."
    )

    if user is None:
        # Return 200 without revealing account absence
        return ForgotPasswordResponse(
            message=generic_neutral_msg,
            channel=channel,
            recipient_masked=None,
            delivery_status="unregistered",
        )

    now = datetime.now(UTC)

    # Cooldown check
    latest_token = db.scalar(
        select(PasswordResetToken)
        .where(PasswordResetToken.user_id == user.id)
        .order_by(PasswordResetToken.created_at.desc())
        .limit(1)
    )

    if latest_token and latest_token.created_at:
        elapsed = (now - to_utc(latest_token.created_at)).total_seconds()
        if elapsed < OTP_REQUEST_COOLDOWN_SECONDS:
            remaining = int(OTP_REQUEST_COOLDOWN_SECONDS - elapsed)
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=f"Please wait {remaining} seconds before requesting a new OTP.",
            )

    # Invalidate all previous unused OTPs for this user
    previous_tokens = db.scalars(
        select(PasswordResetToken).where(
            PasswordResetToken.user_id == user.id,
            PasswordResetToken.used_at.is_(None),
        )
    ).all()

    for token in previous_tokens:
        token.used_at = now

    # Generate cryptographically secure 6-digit OTP
    otp = f"{secrets.randbelow(1_000_000):06d}"

    # Store hashed OTP in database
    reset_token = PasswordResetToken(
        user_id=user.id,
        otp_hash=get_otp_hash(user.id, otp),
        expires_at=now + timedelta(minutes=OTP_EXPIRY_MINUTES),
        attempts=0,
    )
    db.add(reset_token)
    db.commit()

    # Deliver OTP based on requested channel
    if channel == "sms":
        target_phone = user.phone_number
        if not target_phone:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No registered mobile number associated with this account.",
            )

        try:
            sms_res = send_sms_otp(
                phone_number=target_phone,
                otp=otp,
                expiry_minutes=OTP_EXPIRY_MINUTES,
            )
            masked = sms_res.get("recipient", mask_phone_number(target_phone))
            return ForgotPasswordResponse(
                message=f"OTP has been sent to your registered mobile number {masked}.",
                channel="sms",
                recipient_masked=masked,
                delivery_status="delivered",
            )
        except SMSNotConfiguredError as err:
            logger.warning("SMS OTP dispatch failed: %s", err)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="SMS gateway is not configured on the server. Please set SMS_API_KEY in the environment.",
            )
        except (SMSDeliveryError, InvalidPhoneNumberError) as err:
            logger.error("SMS OTP provider rejected delivery: %s", err)
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"SMS delivery failed: {err}",
            )

    else:
        # Default: Email delivery
        target_email = user.email
        if not target_email or "@" not in target_email:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No registered email address associated with this account.",
            )

        try:
            send_password_reset_otp(
                recipient_email=target_email,
                otp=otp,
                expiry_minutes=OTP_EXPIRY_MINUTES,
            )
            masked = mask_email(target_email)
            return ForgotPasswordResponse(
                message=f"OTP has been sent to your registered email address {masked}.",
                channel="email",
                recipient_masked=masked,
                delivery_status="delivered",
            )
        except EmailNotConfiguredError as err:
            logger.warning("Email OTP dispatch failed: %s", err)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Email delivery service is not configured. Please set SMTP_USERNAME and SMTP_PASSWORD in backend .env file.",
            )
        except EmailAuthenticationError as err:
            logger.error("Email OTP SMTP auth error: %s", err)
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Email delivery failed due to SMTP authentication error. Please verify Gmail credentials.",
            )
        except (EmailConnectionError, EmailRecipientRefusedError, RuntimeError) as err:
            logger.error("Email OTP delivery failed: %s", err)
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Email delivery failed: {err}",
            )


@router.post(
    "/verify-otp",
    response_model=VerifyOtpResponse,
)
def verify_otp(
    payload: VerifyOtpRequest,
    db: Session = Depends(get_db),
) -> VerifyOtpResponse:
    identifier = str(payload.email).strip().lower()

    # Search user
    user = db.scalar(
        select(User).where(
            (func.lower(User.email) == identifier) | (User.phone_number == identifier)
        )
    )

    invalid_msg = "Invalid or expired OTP. Please check the code or request a new one."

    if user is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=invalid_msg)

    reset_token = db.scalar(
        select(PasswordResetToken)
        .where(
            PasswordResetToken.user_id == user.id,
            PasswordResetToken.used_at.is_(None),
        )
        .order_by(PasswordResetToken.created_at.desc())
        .limit(1)
    )

    if reset_token is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=invalid_msg)

    now = datetime.now(UTC)

    if to_utc(reset_token.expires_at) <= now:
        reset_token.used_at = now
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="OTP has expired. Please request a new OTP.",
        )

    if reset_token.attempts >= OTP_MAX_ATTEMPTS:
        reset_token.used_at = now
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many failed attempts. This OTP has been invalidated. Please request a new one.",
        )

    expected_hash = get_otp_hash(user.id, payload.otp)

    if not hmac.compare_digest(reset_token.otp_hash, expected_hash):
        reset_token.attempts += 1
        db.commit()
        remaining = OTP_MAX_ATTEMPTS - reset_token.attempts
        if remaining > 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Incorrect OTP. {remaining} attempt(s) remaining.",
            )
        else:
            reset_token.used_at = now
            db.commit()
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Too many failed attempts. This OTP has been invalidated.",
            )

    return VerifyOtpResponse(valid=True, message="OTP verified successfully.")


@router.post(
    "/reset-password",
    response_model=ForgotPasswordResponse,
)
def reset_password(
    payload: ResetPasswordRequest,
    db: Session = Depends(get_db),
) -> ForgotPasswordResponse:
    identifier = str(payload.email).strip().lower()

    user = db.scalar(
        select(User).where(
            (func.lower(User.email) == identifier) | (User.phone_number == identifier)
        )
    )

    invalid_msg = "Invalid or expired OTP. Please check the code or request a new one."

    if user is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=invalid_msg)

    reset_token = db.scalar(
        select(PasswordResetToken)
        .where(
            PasswordResetToken.user_id == user.id,
            PasswordResetToken.used_at.is_(None),
        )
        .order_by(PasswordResetToken.created_at.desc())
        .limit(1)
    )

    if reset_token is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=invalid_msg)

    now = datetime.now(UTC)

    if to_utc(reset_token.expires_at) <= now:
        reset_token.used_at = now
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="OTP has expired. Please request a new OTP.",
        )

    if reset_token.attempts >= OTP_MAX_ATTEMPTS:
        reset_token.used_at = now
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many failed attempts. Please request a new OTP.",
        )

    expected_hash = get_otp_hash(user.id, payload.otp)

    if not hmac.compare_digest(reset_token.otp_hash, expected_hash):
        reset_token.attempts += 1
        db.commit()
        remaining = OTP_MAX_ATTEMPTS - reset_token.attempts
        if remaining > 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Incorrect OTP. {remaining} attempt(s) remaining.",
            )
        else:
            reset_token.used_at = now
            db.commit()
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Too many failed attempts. This OTP has been invalidated.",
            )

    # Valid OTP: Update password with secure bcrypt hash and consume token
    user.password_hash = hash_password(payload.new_password)
    reset_token.used_at = now
    db.commit()

    logger.info("Password successfully updated for user_id=%s", user.id)

    return ForgotPasswordResponse(
        message="Password reset successfully. You can now log in with your new password.",
        delivery_status="completed",
    )
