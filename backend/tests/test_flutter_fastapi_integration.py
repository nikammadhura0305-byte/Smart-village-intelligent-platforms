import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.db.init_db import init_db
from app.core.security import hash_password
from app.db.session import SessionLocal
from app.models import User, Village


@pytest.fixture(scope="module", autouse=True)
def setup_database():
    init_db()
    with SessionLocal() as db:
        for u in db.query(User).filter((User.email == "villager_e2e_test@example.com") | (User.phone_number == "9876543210")).all():
            db.delete(u)
        db.commit()


def test_flutter_fastapi_e2e_integration():
    with TestClient(app) as client:
        # 1. Directory Cascading (Used in Flutter Registration)
        districts_res = client.get("/api/v1/auth/districts")
        assert districts_res.status_code == 200
        districts = districts_res.json()
        assert "Pune" in districts

        talukas_res = client.get("/api/v1/auth/talukas", params={"district": "Pune"})
        assert talukas_res.status_code == 200
        talukas = talukas_res.json()
        assert "Haveli" in talukas

        villages_res = client.get("/api/v1/auth/villages", params={"district": "Pune", "taluka": "Haveli"})
        assert villages_res.status_code == 200
        villages = villages_res.json()
        assert len(villages) > 0
        target_village = villages[0]
        village_id = target_village["id"]
        village_name = target_village["name"]

        # 2. Citizen Registration
        unique_citizen_email = "villager_e2e_test@example.com"
        reg_payload = {
            "full_name": "Ramesh Patil",
            "email": unique_citizen_email,
            "phone_number": "9876543210",
            "password": "Password123!",
            "village": {
                "name": village_name,
                "district": "Pune",
                "taluka": "Haveli",
                "state": "Maharashtra",
            },
        }
        reg_res = client.post("/api/v1/auth/register", json=reg_payload)
        # If user exists from previous run, login instead
        if reg_res.status_code in {400, 409}:
            login_res = client.post(
                "/api/v1/auth/login",
                json={"identifier": unique_citizen_email, "password": "Password123!"},
            )
            assert login_res.status_code == 200
            token = login_res.json()["access_token"]
        else:
            assert reg_res.status_code == 201
            token = reg_res.json()["access_token"]

        headers = {"Authorization": f"Bearer {token}"}

        # 3. Profile Fetch (/users/me)
        me_res = client.get("/api/v1/users/me", headers=headers)
        assert me_res.status_code == 200
        user_profile = me_res.json()
        assert user_profile["role"] == "villager"
        assert user_profile["village"]["name"] == village_name

        # 4. Citizen Complaint Submission (POST /complaints)
        complaint_payload = {
            "complaint_text": "Water pipeline burst near the primary health center, leaking heavily",
            "language": "english",
            "affected_people": 50,
            "location_importance": 2,
            "lane": "Lane 4",
            "exact_location": f"Near Health Center, {village_name}",
            "latitude": 18.5204,
            "longitude": 73.8567,
        }
        comp_res = client.post("/api/v1/complaints", json=complaint_payload, headers=headers)
        assert comp_res.status_code == 201
        comp_data = comp_res.json()
        complaint_id = comp_data["complaint_id"]
        assert complaint_id > 0
        assert comp_data["status"] == "Pending"
        assert comp_data["category"] == "Water"

        # 5. Evidence Upload (POST /complaints/{id}/evidence)
        import base64
        dummy_image = base64.b64encode(b"\xff\xd8\xff\xe0dummy_jpeg_data").decode("utf-8")
        evidence_payload = {
            "filename": "pipeline_leak.jpg",
            "media_type": "image/jpeg",
            "content_base64": dummy_image,
        }
        ev_res = client.post(f"/api/v1/complaints/{complaint_id}/evidence", json=evidence_payload, headers=headers)
        assert ev_res.status_code == 200

        # 6. Citizen Complaint History (GET /complaints)
        list_res = client.get("/api/v1/complaints", headers=headers)
        assert list_res.status_code == 200
        my_list = list_res.json()
        assert any(c["complaint_id"] == complaint_id for c in my_list)

        # 7. Officer Login & Review (Officer for this village)
        with SessionLocal() as db:
            officer = db.query(User).filter(User.role == "village_officer", User.village_id == user_profile["village_id"]).first()
            if not officer:
                officer = User(
                    full_name="Gram Sevak Officer",
                    email="officer_e2e_test@example.com",
                    phone_number="9876543299",
                    password_hash=hash_password("OfficerPass123!"),
                    role="village_officer",
                    is_active=True,
                    village_id=user_profile["village_id"],
                )
                db.add(officer)
                db.commit()
                db.refresh(officer)

        off_login = client.post(
            "/api/v1/auth/login",
            json={"identifier": officer.email, "password": "OfficerPass123!" if officer.email == "officer_e2e_test@example.com" else "Password123!"},
        )
        if off_login.status_code == 200:
            off_token = off_login.json()["access_token"]
            off_headers = {"Authorization": f"Bearer {off_token}"}

            officer_complaints = client.get(
                "/api/v1/officer/complaints",
                headers=off_headers,
            )
            assert officer_complaints.status_code == 200
            assert any(
                complaint["id"] == complaint_id
                for complaint in officer_complaints.json()
            )

            # Officer Status Update -> Resolved
            status_update = client.patch(
                f"/api/v1/officer/complaints/{complaint_id}/status",
                json={"status": "Resolved", "notes": "Pipeline repaired by technical crew"},
                headers=off_headers,
            )
            assert status_update.status_code == 200
            assert status_update.json()["status"] == "Resolved"

            # 8. Citizen Peer Verification (POST /complaints/{id}/verification)
            ver_res = client.post(
                f"/api/v1/complaints/{complaint_id}/verification",
                json={"solved": True, "reason": "Water supply restored perfectly"},
                headers=headers,
            )
            assert ver_res.status_code == 200
            ver_data = ver_res.json()
            assert ver_data["solved"] is True
            assert ver_data["complaint_id"] == complaint_id

            # Verify complaint is now closed
            detail_res = client.get(f"/api/v1/complaints/{complaint_id}", headers=headers)
            assert detail_res.status_code == 200
            assert detail_res.json()["status"] == "Closed"
