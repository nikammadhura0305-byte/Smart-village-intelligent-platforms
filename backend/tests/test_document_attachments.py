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
from app.api.routes.documents import UPLOAD_DOCUMENTS_DIR as UPLOAD_DOCS_DIR
from app.models import DocumentApplication, DocumentAttachment, User, Village


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture(scope="module")
def setup_users():
    suffix = uuid.uuid4().hex[:6]
    pwd = "password123"

    with SessionLocal() as db:
        village = Village(name=f"Doc Village {suffix}", district="Pune", taluka="Haveli")
        db.add(village)
        db.flush()

        citizen1 = User(
            full_name="Doc Citizen One",
            email=f"citizen1_{suffix}@test.example",
            phone_number=f"98220{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="villager",
            village_id=village.id,
            is_active=True,
        )
        citizen2 = User(
            full_name="Doc Citizen Two",
            email=f"citizen2_{suffix}@test.example",
            phone_number=f"98221{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="villager",
            village_id=village.id,
            is_active=True,
        )
        officer = User(
            full_name="Doc Officer",
            email=f"officer_{suffix}@test.example",
            phone_number=f"98222{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="village_officer",
            village_id=village.id,
            is_active=True,
        )
        db.add_all([citizen1, citizen2, officer])
        db.commit()

        c1_id = citizen1.id
        c2_id = citizen2.id
        off_id = officer.id

    return {
        "citizen1_token": create_access_token(str(c1_id)),
        "citizen2_token": create_access_token(str(c2_id)),
        "officer_token": create_access_token(str(off_id)),
        "citizen1_id": c1_id,
        "citizen2_id": c2_id,
        "officer_id": off_id,
    }


def test_valid_pdf_attachment_upload(client, setup_users):
    """Verifies that a valid PDF attachment is decoded, persisted to disk, and saved to DB."""
    c1_token = setup_users["citizen1_token"]

    pdf_content = b"%PDF-1.4\n1 0 obj\n<<>>\nendobj\ntrailer\n<<>>\n%%EOF"
    pdf_b64 = base64.b64encode(pdf_content).decode("ascii")

    payload = {
        "document_type": "birth_certificate",
        "document_title": "Birth Certificate",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "email": "citizen1@test.example",
        "details": {"child_name": "Aarav", "birth_place": "Pune"},
        "attachments": [
            {
                "document_tag": "Hospital Proof",
                "file_name": "hospital_card.pdf",
                "data_base64": pdf_b64,
                "mime_type": "application/pdf",
            }
        ],
    }

    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json=payload,
    )
    assert resp.status_code == 201
    data = resp.json()

    assert "application_number" in data
    assert data["status"] == "Submitted"
    assert len(data["attachments"]) == 1

    att = data["attachments"][0]
    assert att["document_tag"] == "Hospital Proof"
    assert att["file_name"] == "hospital_card.pdf"
    assert att["file_size_bytes"] == len(pdf_content)
    assert att["mime_type"] == "application/pdf"
    assert att["file_path"].startswith("/documents/attachments/doc_")
    assert att["file_path"].endswith(".pdf")

    # Verify physical file existence on disk
    server_filename = att["file_path"].split("/")[-1]
    disk_file = UPLOAD_DOCS_DIR / server_filename
    assert disk_file.exists()
    assert disk_file.read_bytes() == pdf_content


def test_valid_jpg_and_png_attachment_upload(client, setup_users):
    """Verifies that valid JPG and PNG attachments are decoded and properly saved with unique names."""
    c1_token = setup_users["citizen1_token"]

    # JPEG magic bytes: FF D8 FF
    jpg_content = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00\xff\xd9"
    jpg_b64 = base64.b64encode(jpg_content).decode("ascii")

    # PNG magic bytes: 89 50 4E 47 0D 0A 1A 0A
    png_content = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15c4"
    png_b64 = base64.b64encode(png_content).decode("ascii")

    payload = {
        "document_type": "income_certificate",
        "document_title": "Income Certificate",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "details": {"annual_income": "75000"},
        "attachments": [
            {
                "document_tag": "Aadhaar Photo",
                "file_name": "aadhaar.jpg",
                "data_base64": jpg_b64,
                "mime_type": "image/jpeg",
            },
            {
                "document_tag": "Ration Card",
                "file_name": "ration.png",
                "data_base64": png_b64,
                "mime_type": "image/png",
            },
        ],
    }

    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json=payload,
    )
    assert resp.status_code == 201
    data = resp.json()
    assert len(data["attachments"]) == 2

    att_jpg = next(a for a in data["attachments"] if a["document_tag"] == "Aadhaar Photo")
    assert att_jpg["mime_type"] == "image/jpeg"
    assert att_jpg["file_path"].endswith(".jpg")

    att_png = next(a for a in data["attachments"] if a["document_tag"] == "Ration Card")
    assert att_png["mime_type"] == "image/png"
    assert att_png["file_path"].endswith(".png")

    # Verify unique filenames
    assert att_jpg["file_path"] != att_png["file_path"]


def test_invalid_base64_rejection(client, setup_users):
    """Rejects malformed Base64 data with 422 Unprocessable Entity."""
    c1_token = setup_users["citizen1_token"]

    payload = {
        "document_type": "caste_certificate",
        "document_title": "Caste Certificate",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "details": {},
        "attachments": [
            {
                "document_tag": "Caste Proof",
                "file_name": "proof.pdf",
                "data_base64": "NOT_A_VALID_BASE64_!@#$%",
                "mime_type": "application/pdf",
            }
        ],
    }

    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json=payload,
    )
    assert resp.status_code == 422
    assert "Invalid Base64" in resp.json()["detail"]


def test_unsupported_file_format_rejection(client, setup_users):
    """Rejects unsupported format (e.g. text/plain or executable) with 422."""
    c1_token = setup_users["citizen1_token"]

    fake_text = b"Hello world! This is plain text, not a PDF, JPG, or PNG."
    text_b64 = base64.b64encode(fake_text).decode("ascii")

    payload = {
        "document_type": "residence_certificate",
        "document_title": "Residence Certificate",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "details": {},
        "attachments": [
            {
                "document_tag": "Light Bill",
                "file_name": "bill.txt",
                "data_base64": text_b64,
                "mime_type": "text/plain",
            }
        ],
    }

    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json=payload,
    )
    assert resp.status_code == 422
    assert "Unsupported document format" in resp.json()["detail"]


def test_oversized_file_rejection(client, setup_users):
    """Rejects files larger than 5 MB with 422."""
    c1_token = setup_users["citizen1_token"]

    # 5.1 MB of dummy PDF bytes
    oversized_pdf = b"%PDF-1.4\n" + (b"X" * (5 * 1024 * 1024 + 100))
    oversized_b64 = base64.b64encode(oversized_pdf).decode("ascii")

    payload = {
        "document_type": "form_8_extract",
        "document_title": "Namuna 8 Extract",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "details": {},
        "attachments": [
            {
                "document_tag": "Tax Receipt",
                "file_name": "huge_receipt.pdf",
                "data_base64": oversized_b64,
                "mime_type": "application/pdf",
            }
        ],
    }

    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json=payload,
    )
    assert resp.status_code == 422
    assert "exceeds maximum allowed size of 5 MB" in resp.json()["detail"]


def test_empty_optional_attachments_success(client, setup_users):
    """Verifies backward compatibility: applications without attachments submit cleanly."""
    c1_token = setup_users["citizen1_token"]

    payload = {
        "document_type": "general_application",
        "document_title": "General Panchayat Request",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "details": {"subject": "Need street cleaning"},
        "attachments": [],
    }

    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json=payload,
    )
    assert resp.status_code == 201
    data = resp.json()
    assert data["status"] == "Submitted"
    assert data["details"] == {"subject": "Need street cleaning"}
    assert data["attachments"] == []


def test_officer_can_update_application_status_and_preserve_details(
    client,
    setup_users,
):
    payload = {
        "document_type": "birth_certificate",
        "document_title": "Birth Certificate",
        "applicant_name": "Doc Citizen One",
        "phone_number": "9822012345",
        "details": {"child_name": "Aarav", "purpose": "School admission"},
        "attachments": [],
    }
    submitted = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {setup_users['citizen1_token']}"},
        json=payload,
    )
    assert submitted.status_code == 201
    application_id = submitted.json()["id"]

    updated = client.patch(
        f"/api/v1/documents/officer/applications/{application_id}/status",
        headers={"Authorization": f"Bearer {setup_users['officer_token']}"},
        json={
            "status": "Under Review",
            "officer_remarks": "Documents are being reviewed.",
        },
    )
    assert updated.status_code == 200
    assert updated.json()["status"] == "Under Review"
    assert updated.json()["officer_remarks"] == "Documents are being reviewed."
    assert updated.json()["details"] == payload["details"]


def test_attachment_access_authorization(client, setup_users):
    """Verifies access control: applicant citizen and officer can access; other citizen is forbidden."""
    c1_token = setup_users["citizen1_token"]
    c2_token = setup_users["citizen2_token"]
    off_token = setup_users["officer_token"]

    pdf_content = b"%PDF-1.4\nSample Private Document Attachment\n%%EOF"
    pdf_b64 = base64.b64encode(pdf_content).decode("ascii")

    # 1. Citizen 1 submits
    resp = client.post(
        "/api/v1/documents/apply",
        headers={"Authorization": f"Bearer {c1_token}"},
        json={
            "document_type": "death_certificate",
            "document_title": "Death Certificate",
            "applicant_name": "Doc Citizen One",
            "phone_number": "9822012345",
            "details": {},
            "attachments": [
                {
                    "document_tag": "Doctor Certificate",
                    "file_name": "doctor_cert.pdf",
                    "data_base64": pdf_b64,
                    "mime_type": "application/pdf",
                }
            ],
        },
    )
    assert resp.status_code == 201
    file_path = resp.json()["attachments"][0]["file_path"]
    filename = file_path.split("/")[-1]

    # 2. Citizen 1 (owner) can download
    resp_owner = client.get(
        f"/api/v1/documents/attachments/{filename}",
        headers={"Authorization": f"Bearer {c1_token}"},
    )
    assert resp_owner.status_code == 200
    assert resp_owner.content == pdf_content

    # 3. Officer can download
    resp_officer = client.get(
        f"/api/v1/documents/attachments/{filename}",
        headers={"Authorization": f"Bearer {off_token}"},
    )
    assert resp_officer.status_code == 200
    assert resp_officer.content == pdf_content

    # 4. Citizen 2 (unrelated user) is rejected with 403 Forbidden
    resp_c2 = client.get(
        f"/api/v1/documents/attachments/{filename}",
        headers={"Authorization": f"Bearer {c2_token}"},
    )
    assert resp_c2.status_code == 403

    # 5. Unauthenticated request is rejected with 401
    resp_anon = client.get(f"/api/v1/documents/attachments/{filename}")
    assert resp_anon.status_code == 401
