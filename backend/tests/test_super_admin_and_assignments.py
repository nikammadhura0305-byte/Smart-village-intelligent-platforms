import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from sqlalchemy.pool import StaticPool

from app.core.security import create_access_token, hash_password
from app.db.session import Base, get_db
from app.main import app
from app.models.administration import AuditLog, DigitalHandover, OfficerAssignment, OfficerTransfer
from app.models.user import User, Village

# Dedicated SQLite in-memory engine for unit testing
TEST_DATABASE_URL = "sqlite:///:memory:"
engine = create_engine(TEST_DATABASE_URL, connect_args={"check_same_thread": False}, poolclass=StaticPool)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


@pytest.fixture(scope="module")
def db_session():
    Base.metadata.create_all(bind=engine)
    db = TestingSessionLocal()
    try:
        # 1. Seed villages
        v1 = Village(name="Shivaji Nagar", district="Pune", taluka="Haveli")
        v2 = Village(name="Gandhi Gram", district="Satara", taluka="Karad")
        db.add_all([v1, v2])
        db.commit()
        db.refresh(v1)
        db.refresh(v2)

        # 2. Seed Super Admin
        admin = User(
            full_name="State Administrator",
            email="superadmin@gramsaksham.gov.in",
            password_hash=hash_password("adminpass123"),
            role="admin",
            is_active=True,
        )
        # 3. Seed pending officer
        officer = User(
            full_name="Ramesh Patil",
            email="ramesh.officer@gramsaksham.gov.in",
            password_hash=hash_password("officerpass123"),
            role="village_officer",
            is_active=False,
            village_id=v1.id,
        )
        db.add_all([admin, officer])
        db.commit()
        db.refresh(admin)
        db.refresh(officer)

        yield db
    finally:
        db.close()
        Base.metadata.drop_all(bind=engine)


@pytest.fixture(scope="module")
def client(db_session):
    def override_get_db():
        try:
            yield db_session
        finally:
            pass

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


def test_admin_overview_requires_auth(client):
    res = client.get("/api/v1/admin/overview")
    assert res.status_code == 401


def test_admin_overview_success(client, db_session):
    admin = db_session.query(User).filter(User.role == "admin").first()
    token = create_access_token(admin.id)
    headers = {"Authorization": f"Bearer {token}"}

    res = client.get("/api/v1/admin/overview", headers=headers)
    assert res.status_code == 200
    data = res.json()["data"]
    assert data["total_villages"] >= 2
    assert data["pending_officers_approval"] >= 1


def test_approve_officer_registration(client, db_session):
    admin = db_session.query(User).filter(User.role == "admin").first()
    officer = db_session.query(User).filter(User.email == "ramesh.officer@gramsaksham.gov.in").first()
    token = create_access_token(admin.id)
    headers = {"Authorization": f"Bearer {token}"}

    # Approve officer
    res = client.post(
        f"/api/v1/admin/officers/{officer.id}/approval",
        headers=headers,
        json={"is_approved": True, "order_number": "GOV-PUN-001"},
    )
    assert res.status_code == 200
    assert "approved" in res.json()["message"].lower()

    db_session.refresh(officer)
    assert officer.is_active is True


def test_officer_assignment_and_transfer(client, db_session):
    admin = db_session.query(User).filter(User.role == "admin").first()
    officer = db_session.query(User).filter(User.email == "ramesh.officer@gramsaksham.gov.in").first()
    v1 = db_session.query(Village).filter(Village.name == "Shivaji Nagar").first()
    v2 = db_session.query(Village).filter(Village.name == "Gandhi Gram").first()

    token = create_access_token(admin.id)
    headers = {"Authorization": f"Bearer {token}"}

    # 1. Additional charge assignment
    assign_res = client.post(
        "/api/v1/admin/assignments",
        headers=headers,
        json={
            "officer_id": officer.id,
            "village_id": v2.id,
            "assignment_type": "ADDITIONAL_CHARGE",
            "order_number": "ADD-CHARGE-01",
        },
    )
    assert assign_res.status_code == 200
    assert assign_res.json()["status"] == "success"

    # 2. Transfer officer from v1 to v2
    transfer_res = client.post(
        "/api/v1/admin/transfers",
        headers=headers,
        json={
            "officer_id": officer.id,
            "from_village_id": v1.id,
            "to_village_id": v2.id,
            "transfer_order_no": "TR-MAH-2026-99",
            "reason": "Routine Administrative Rotation",
        },
    )
    assert transfer_res.status_code == 200
    assert "transfer_id" in transfer_res.json()
    assert "handover_id" in transfer_res.json()

    # Verify handover was created
    handovers = db_session.query(DigitalHandover).filter(DigitalHandover.from_officer_id == officer.id).all()
    assert len(handovers) >= 1

    # Verify audit log was recorded
    logs = db_session.query(AuditLog).filter(AuditLog.action == "OFFICER_TRANSFERRED").all()
    assert len(logs) >= 1
