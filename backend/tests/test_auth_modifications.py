import os
import sys
import uuid
from pathlib import Path

backend_dir = str(Path(__file__).resolve().parents[1])
if backend_dir not in sys.path:
    sys.path.insert(0, backend_dir)

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.security import hash_password
from app.core.config import settings
from app.db.init_db import init_db
from app.db.session import SessionLocal
from app.main import app
from app.models import User, Village


@pytest.fixture(scope="module", autouse=True)
def setup_test_db():
    init_db()
    with SessionLocal() as db:
        # Seed test village
        v = db.scalar(select(Village).where(Village.name == "Auth Village", Village.district == "Pune"))
        if not v:
            v = Village(
                name="Auth Village",
                district="Pune",
                taluka="Haveli",
                latitude=18.5204,
                longitude=73.8567,
                boundary_radius_km=3.0,
            )
            db.add(v)

        # Seed admin
        admin = db.scalar(select(User).where(User.email == "admin_auth@example.com"))
        if not admin:
            admin = User(
                full_name="Admin Auth",
                email="admin_auth@example.com",
                phone_number="9111111111",
                password_hash=hash_password("admin-password123"),
                role="admin",
                is_active=True,
            )
            db.add(admin)

        # Seed existing user with NULL phone number (pre-Phase 9 legacy user)
        legacy_user = db.scalar(select(User).where(User.email == "legacy_user@example.com"))
        if not legacy_user:
            legacy_user = User(
                full_name="Legacy Villager",
                email="legacy_user@example.com",
                phone_number=None,
                password_hash=hash_password("legacy-password123"),
                role="villager",
                is_active=True,
            )
            db.add(legacy_user)

        db.commit()

    yield

def test_1_successful_citizen_registration():
    """1. Successful citizen registration with email and mobile."""
    with TestClient(app) as client:
        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Ramesh Patil",
                "email": "ramesh.patil@example.com",
                "phone_number": "9823012345",
                "password": "strong-citizen-pwd",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 201
        data = res.json()
        assert data["token_type"] == "bearer"
        assert "access_token" in data
        assert data["user"]["full_name"] == "Ramesh Patil"
        assert data["user"]["email"] == "ramesh.patil@example.com"
        assert data["user"]["phone_number"] == "9823012345"
        assert data["user"]["role"] == "villager"


def test_2_successful_login_using_email():
    """2. Successful login using email identifier."""
    with TestClient(app) as client:
        res = client.post(
            "/api/v1/auth/login",
            json={
                "identifier": "ramesh.patil@example.com",
                "password": "strong-citizen-pwd",
            },
        )
        assert res.status_code == 200
        data = res.json()
        assert "access_token" in data
        assert data["user"]["email"] == "ramesh.patil@example.com"
        assert data["user"]["phone_number"] == "9823012345"


def test_3_successful_login_using_mobile_number():
    """3. Successful login using mobile number identifier."""
    with TestClient(app) as client:
        res = client.post(
            "/api/v1/auth/login",
            json={
                "identifier": "9823012345",
                "password": "strong-citizen-pwd",
            },
        )
        assert res.status_code == 200
        data = res.json()
        assert "access_token" in data
        assert data["user"]["phone_number"] == "9823012345"
        assert data["user"]["email"] == "ramesh.patil@example.com"


def test_4_invalid_email_validation():
    """4. Invalid email validation returns 422."""
    with TestClient(app) as client:
        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Invalid Email User",
                "email": "not-an-email",
                "phone_number": "9823012346",
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 422


def test_5_invalid_mobile_number_validation():
    """5. Invalid mobile number validation returns 422 for various bad formats."""
    with TestClient(app) as client:
        # Too short (9 digits)
        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Short Phone",
                "email": "short@example.com",
                "phone_number": "982301234",
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 422

        # Too long (11 digits)
        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Long Phone",
                "email": "long@example.com",
                "phone_number": "98230123456",
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 422

        # Starts with 5 (not 6, 7, 8, or 9)
        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Bad Start Phone",
                "email": "badstart@example.com",
                "phone_number": "5823012345",
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 422

        # Non-numeric
        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Alpha Phone",
                "email": "alpha@example.com",
                "phone_number": "98230ABCDE",
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 422


def test_6_duplicate_email_rejection():
    """6. Duplicate email rejection returns 409 Conflict."""
    with TestClient(app) as client:
        suffix = uuid.uuid4().hex
        email = f"duplicate-email-{suffix}@example.com"
        existing_phone = f"9{int(suffix[:8], 16) % 1_000_000_000:09d}"
        duplicate_phone = f"8{int(suffix[8:16], 16) % 1_000_000_000:09d}"

        existing = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Existing Villager",
                "email": email,
                "phone_number": existing_phone,
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert existing.status_code == 201

        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Duplicate Email Villager",
                "email": email,
                "phone_number": duplicate_phone,
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 409
        assert "Email is already registered" in res.json()["detail"]


def test_7_duplicate_mobile_number_rejection():
    """7. Duplicate mobile number rejection returns 409 Conflict."""
    with TestClient(app) as client:
        suffix = uuid.uuid4().hex
        existing_email = f"existing-phone-{suffix}@example.com"
        phone_number = f"9{int(suffix[:8], 16) % 1_000_000_000:09d}"

        existing = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Existing Villager",
                "email": existing_email,
                "phone_number": phone_number,
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert existing.status_code == 201

        res = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Duplicate Phone Villager",
                "email": f"duplicate-phone-{suffix}@example.com",
                "phone_number": phone_number,
                "password": "password123",
                "village": {"name": "Auth Village", "district": "Pune"},
            },
        )
        assert res.status_code == 409
        assert "Mobile number is already registered" in res.json()["detail"]


def test_8_incorrect_password_rejection():
    """8. Incorrect password rejection returns 401 Unauthorized."""
    with TestClient(app) as client:
        # Email with wrong password
        res = client.post(
            "/api/v1/auth/login",
            json={
                "identifier": "ramesh.patil@example.com",
                "password": "wrong-password",
            },
        )
        assert res.status_code == 401

        # Mobile with wrong password
        res = client.post(
            "/api/v1/auth/login",
            json={
                "identifier": "9823012345",
                "password": "wrong-password",
            },
        )
        assert res.status_code == 401


def test_9_missing_login_identifier_rejection():
    """9. Missing login identifier rejection returns 422 Unprocessable Entity."""
    with TestClient(app) as client:
        # No identifier or email provided
        res = client.post(
            "/api/v1/auth/login",
            json={"password": "some-password"},
        )
        assert res.status_code == 422

        # Empty identifier
        res = client.post(
            "/api/v1/auth/login",
            json={"identifier": "   ", "password": "some-password"},
        )
        assert res.status_code == 422


def test_10_backward_compatibility_legacy_email_login():
    """10. Backward compatibility with legacy email-based login payload."""
    with TestClient(app) as client:
        res = client.post(
            "/api/v1/auth/login",
            json={
                "email": "ramesh.patil@example.com",
                "password": "strong-citizen-pwd",
            },
        )
        assert res.status_code == 200
        assert "access_token" in res.json()


def test_11_officer_registration_with_email_and_mobile(monkeypatch):
    """11. Officer registration with email and mobile."""
    monkeypatch.setattr(settings, "environment", "development")
    with TestClient(app) as client:
        with SessionLocal() as db:
            village = db.scalar(select(Village).where(Village.name == "Auth Village"))
            village_id = village.id

        res = client.post(
            "/auth/register-officer",
            json={
                "full_name": "Officer Suresh",
                "email": "suresh.officer@example.com",
                "phone_number": "9876500001",
                "password": "officer-password-123",
                "village_id": village_id,
            },
        )
        assert res.status_code == 202
        assert "development mode" in res.json()["message"].lower()


def test_12_officer_login_allowed_without_approval_in_development(monkeypatch):
    """12. Pending officers can log in in development without approval."""
    monkeypatch.setattr(settings, "environment", "development")
    with TestClient(app) as client:
        res_email = client.post(
            "/auth/login",
            json={
                "identifier": "suresh.officer@example.com",
                "password": "officer-password-123",
            },
        )
        assert res_email.status_code == 200
        assert "access_token" in res_email.json()

        res_mobile = client.post(
            "/auth/login",
            json={
                "identifier": "9876500001",
                "password": "officer-password-123",
            },
        )
        assert res_mobile.status_code == 200
        assert "access_token" in res_mobile.json()


def test_16_officer_approval_remains_required_outside_development(monkeypatch):
    with TestClient(app) as client:
        monkeypatch.setattr(settings, "environment", "production")
        with SessionLocal() as db:
            village = db.scalar(select(Village).where(Village.name == "Auth Village"))
            village_id = village.id

        registration = client.post(
            "/auth/register-officer",
            json={
                "full_name": "Production Officer",
                "email": "production.officer@example.com",
                "phone_number": "9876500099",
                "password": "officer-password-123",
                "village_id": village_id,
            },
        )
        assert registration.status_code == 202
        assert "approve" in registration.json()["message"].lower()

        login = client.post(
            "/auth/login",
            json={
                "identifier": "production.officer@example.com",
                "password": "officer-password-123",
            },
        )
        assert login.status_code == 403
        assert "pending administrator approval" in login.json()["detail"].lower()


def test_13_officer_login_allowed_after_administrator_approval():
    """13. Officer login allowed after administrator approval."""
    with TestClient(app) as client:
        # Admin login
        admin_login = client.post(
            "/auth/login",
            json={"email": "admin_auth@example.com", "password": "admin-password123"},
        )
        assert admin_login.status_code == 200
        admin_token = admin_login.json()["access_token"]
        admin_headers = {"Authorization": f"Bearer {admin_token}"}

        # Check pending officers list includes phone_number
        pending = client.get("/auth/pending-officers", headers=admin_headers)
        assert pending.status_code == 200
        officer_record = next(
            (o for o in pending.json() if o["email"] == "suresh.officer@example.com"),
            None,
        )
        assert officer_record is not None
        assert officer_record["phone_number"] == "9876500001"
        officer_id = officer_record["id"]

        # Approve officer
        approval = client.post(f"/auth/officers/{officer_id}/approve", headers=admin_headers)
        assert approval.status_code == 200
        assert approval.json()["role"] == "village_officer"
        assert approval.json()["phone_number"] == "9876500001"

        # Now officer can log in with email
        login_email = client.post(
            "/auth/login",
            json={"identifier": "suresh.officer@example.com", "password": "officer-password-123"},
        )
        assert login_email.status_code == 200

        # And officer can log in with mobile
        login_mobile = client.post(
            "/auth/login",
            json={"identifier": "9876500001", "password": "officer-password-123"},
        )
        assert login_mobile.status_code == 200


def test_14_existing_users_with_null_phone_numbers_can_login_using_email():
    """14. Existing users with NULL phone numbers can still log in through email."""
    with TestClient(app) as client:
        # Login with email succeeds
        res = client.post(
            "/api/v1/auth/login",
            json={
                "identifier": "legacy_user@example.com",
                "password": "legacy-password123",
            },
        )
        assert res.status_code == 200
        data = res.json()
        assert data["user"]["email"] == "legacy_user@example.com"
        assert data["user"]["phone_number"] is None

        # Legacy email payload also succeeds
        res_legacy = client.post(
            "/api/v1/auth/login",
            json={
                "email": "legacy_user@example.com",
                "password": "legacy-password123",
            },
        )
        assert res_legacy.status_code == 200


def test_15_existing_user_profile_endpoints_continue_returning_correct_data():
    """15. Existing user/profile endpoints (/users/me) continue returning correct data."""
    with TestClient(app) as client:
        # Profile of user with phone number
        login_new = client.post(
            "/api/v1/auth/login",
            json={"identifier": "9823012345", "password": "strong-citizen-pwd"},
        )
        token_new = login_new.json()["access_token"]
        prof_new = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token_new}"})
        assert prof_new.status_code == 200
        assert prof_new.json()["email"] == "ramesh.patil@example.com"
        assert prof_new.json()["phone_number"] == "9823012345"

        # Profile of legacy user with NULL phone number
        login_legacy = client.post(
            "/api/v1/auth/login",
            json={"identifier": "legacy_user@example.com", "password": "legacy-password123"},
        )
        token_legacy = login_legacy.json()["access_token"]
        prof_legacy = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token_legacy}"})
        assert prof_legacy.status_code == 200
        assert prof_legacy.json()["email"] == "legacy_user@example.com"
        assert prof_legacy.json()["phone_number"] is None
