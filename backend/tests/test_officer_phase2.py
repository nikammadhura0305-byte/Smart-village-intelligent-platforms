import base64
import os
import sys
import uuid
from pathlib import Path
import pytest

backend_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if backend_dir not in sys.path:
    sys.path.insert(0, backend_dir)

from fastapi.testclient import TestClient

from app.core.security import create_access_token, hash_password
from app.db.session import SessionLocal
from app.main import app
from app.models import User, Village, DocumentApplication, Complaint


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture(scope="module")
def setup_data():
    suffix = uuid.uuid4().hex[:6]
    pwd = "password123"

    with SessionLocal() as db:
        v1 = Village(name=f"Shivaji Nagar {suffix}", district="Pune", taluka="Haveli")
        v2 = Village(name=f"Khed Shivapur {suffix}", district="Pune", taluka="Haveli")
        db.add_all([v1, v2])
        db.flush()

        officer = User(
            full_name=f"Officer {suffix}",
            email=f"officer_{suffix}@test.example",
            phone_number=f"98111{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="village_officer",
            village_id=v1.id,
            is_active=True,
        )
        citizen = User(
            full_name=f"Citizen {suffix}",
            email=f"citizen_{suffix}@test.example",
            phone_number=f"98222{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="villager",
            village_id=v1.id,
            is_active=True,
        )
        admin = User(
            full_name=f"Admin {suffix}",
            email=f"admin_{suffix}@test.example",
            phone_number=f"98333{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="admin",
            village_id=None,
            is_active=True,
        )
        db.add_all([officer, citizen, admin])
        db.flush()

        complaint = Complaint(
            text="Pipeline broken at chowk",
            user_id=citizen.id,
            village_id=v1.id,
            status="Pending",
            evidence_url="/officer/complaints/1/evidence/test_photo.jpg",
        )
        db.add(complaint)

        app_record = DocumentApplication(
            application_number=f"APP-{suffix}-001",
            user_id=citizen.id,
            village_id=v1.id,
            document_type="birth_certificate",
            document_title="जन्म प्रमाणपत्र",
            applicant_name=citizen.full_name,
            phone_number=citizen.phone_number,
            status="Under Review",
            official_portal_url="https://aaplesarkar.mahaonline.gov.in",
        )
        db.add(app_record)
        db.commit()

        v1_id = v1.id
        v2_id = v2.id
        officer_id = officer.id
        citizen_id = citizen.id
        admin_id = admin.id
        app_id = app_record.id
        complaint_id = complaint.id

    officer_token = create_access_token(officer_id)
    citizen_token = create_access_token(citizen_id)
    admin_token = create_access_token(admin_id)

    return {
        "v1_id": v1_id,
        "v2_id": v2_id,
        "officer_headers": {"Authorization": f"Bearer {officer_token}"},
        "citizen_headers": {"Authorization": f"Bearer {citizen_token}"},
        "admin_headers": {"Authorization": f"Bearer {admin_token}"},
        "app_id": app_id,
        "complaint_id": complaint_id,
    }


def test_services_config_flow(client: TestClient, setup_data: dict):
    headers = setup_data["officer_headers"]

    # 1. GET default services config
    res = client.get("/api/v1/officer/services-config", headers=headers)
    assert res.status_code == 200
    services = res.json()
    assert isinstance(services, list)
    assert len(services) >= 5
    birth_cert = next((s for s in services if s["service_id"] == "birth_cert"), None)
    assert birth_cert is not None
    assert birth_cert["is_available"] is True

    # 2. POST update service config (e.g., mark birth_cert temporarily unavailable)
    payload = {
        "service_id": "birth_cert",
        "is_available": False,
        "local_instructions": "निबंधक रजेवर असल्याने २ दिवस सेवा बंद",
        "office_contact": "०२०-२४५६७८९०",
        "rts_days": "७ कामाचे दिवस",
    }
    update_res = client.post("/api/v1/officer/services-config", json=payload, headers=headers)
    assert update_res.status_code == 200
    assert update_res.json()["is_available"] is False

    # 3. GET verify persistence
    res2 = client.get("/api/v1/officer/services-config", headers=headers)
    assert res2.status_code == 200
    updated_cert = next((s for s in res2.json() if s["service_id"] == "birth_cert"), None)
    assert updated_cert is not None
    assert updated_cert["is_available"] is False


def test_property_records_flow(client: TestClient, setup_data: dict):
    headers = setup_data["officer_headers"]

    # 1. Create Property Record
    payload = {
        "record_type": "नमुना ८ (Form 8)",
        "property_number": "GP-104/A",
        "owner_name": "राजाराम बापू पाटील",
        "assessment_amount": 1450.0,
        "tax_status": "Paid",
        "notes": "वार्षिक घरपट्टी व दिवाबत्ती कर भरणा पूर्ण",
    }
    create_res = client.post("/api/v1/officer/property-records", json=payload, headers=headers)
    assert create_res.status_code == 201
    created = create_res.json()
    assert created["property_number"] == "GP-104/A"
    assert created["assessment_amount"] == 1450.0

    # 2. GET property records with search
    search_res = client.get("/api/v1/officer/property-records?search=104", headers=headers)
    assert search_res.status_code == 200
    records = search_res.json()
    assert len(records) >= 1
    assert any(r["property_number"] == "GP-104/A" for r in records)


def test_development_plans_flow(client: TestClient, setup_data: dict):
    headers = setup_data["officer_headers"]

    # 1. GET development plans
    res = client.get("/api/v1/officer/development-info", headers=headers)
    assert res.status_code == 200
    assert len(res.json()) >= 1

    # 2. POST create development plan
    payload = {
        "category": "GPDP (ग्रामविकास आराखडा)",
        "title": "स्मशानभूमी सिमेंट काँक्रीट रस्ता व शेड बांधकाम",
        "financial_year": "२०२४-२५",
        "allocated_amount": 500000.0,
        "spent_amount": 350000.0,
        "description": "१५ व्या वित्त आयोगांतर्गत काम प्रगतीपथावर",
        "status": "In Progress",
        "official_reference": "GPDP/2024/CW-09",
        "is_published": True,
    }
    create_res = client.post("/api/v1/officer/development-info", json=payload, headers=headers)
    assert create_res.status_code == 201
    assert create_res.json()["allocated_amount"] == 500000.0


def test_village_profile_flow(client: TestClient, setup_data: dict):
    headers = setup_data["officer_headers"]

    # 1. GET village profile
    get_res = client.get("/api/v1/officer/village-profile", headers=headers)
    assert get_res.status_code == 200
    prof = get_res.json()
    assert "population" in prof

    # 2. PUT update village profile
    payload = {
        "population": "४,२०० (अद्ययावत)",
        "households": "८५०",
        "farmers_count": "५२०",
        "schools_count": "३ (२ प्राथमिक, १ माध्यमिक)",
        "anganwadi_count": "३ केंद्र",
        "drinking_water": "जल जीवन मिशन १००% नळ जोडणी पूर्ण",
        "road_condition": "९०% काँक्रीट व डांबरी रस्ते",
        "sanitation_status": "१००% ODF Plus गाव",
        "electricity": "२४ तास महावितरण वीज + सौर ऊर्जा प्रकल्प",
        "development_projects": "डिजिटल ग्रामपंचायत कार्यालय व जलसंधारण बंधारा पूर्ण",
        "source": "ग्रामपंचायत वार्षिक पाहणी २०२४-२५",
    }
    put_res = client.put("/api/v1/officer/village-profile", json=payload, headers=headers)
    assert put_res.status_code == 200


def test_schemes_and_beneficiaries_flow(client: TestClient, setup_data: dict):
    headers = setup_data["officer_headers"]

    # 1. GET Schemes
    schemes_res = client.get("/api/v1/officer/schemes", headers=headers)
    assert schemes_res.status_code == 200
    schemes = schemes_res.json()
    assert len(schemes) >= 4

    # 2. POST Beneficiary
    ben_payload = {
        "scheme_id": "pmayg",
        "beneficiary_name": "ज्ञानोबा पांडुरंग माने",
        "masked_aadhaar": "XXXX-XXXX-८८९०",
        "masked_phone": "९८XXXX३३४४",
        "sanction_year": "२०२४-२५",
        "benefit_details": "पक्के घरकुल अनुदान ₹१,२०,००० (मंजूर)",
        "status": "Sanctioned",
    }
    create_ben = client.post("/api/v1/officer/beneficiaries", json=ben_payload, headers=headers)
    assert create_ben.status_code == 201


def test_officer_application_upload_completed_document(client: TestClient, setup_data: dict):
    headers = setup_data["officer_headers"]
    app_id = setup_data["app_id"]

    # Dummy valid PDF bytes
    pdf_bytes = b"%PDF-1.4\n1 0 obj\n<<>>\nendobj\ntrailer\n<<>>\n%%EOF"
    b64 = base64.b64encode(pdf_bytes).decode("ascii")

    upload_payload = {
        "file_name": "birth_certificate_signed.pdf",
        "content_base64": b64,
        "mime_type": "application/pdf",
        "document_tag": "completed_document",
    }
    res = client.post(
        f"/api/v1/documents/officer/applications/{app_id}/upload",
        json=upload_payload,
        headers=headers,
    )
    assert res.status_code == 200
    data = res.json()
    assert any(a["document_tag"] == "completed_document" for a in data["attachments"])


def test_officer_endpoints_reject_villagers(client: TestClient, setup_data: dict):
    citizen_headers = setup_data["citizen_headers"]

    # Villager must be rejected on /officer routes with 403
    res1 = client.get("/api/v1/officer/services-config", headers=citizen_headers)
    assert res1.status_code == 403

    res2 = client.get("/api/v1/officer/property-records", headers=citizen_headers)
    assert res2.status_code == 403

    res3 = client.get("/api/v1/officer/development-info", headers=citizen_headers)
    assert res3.status_code == 403

    res4 = client.get("/api/v1/officer/village-profile", headers=citizen_headers)
    assert res4.status_code == 403
