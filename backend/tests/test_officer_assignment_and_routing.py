import os
import sys
import uuid
from pathlib import Path
import pytest

backend_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if backend_dir not in sys.path:
    sys.path.insert(0, backend_dir)

from fastapi import HTTPException
from app.db.init_db import init_db
from app.db.session import Base, SessionLocal, engine
from app.core.security import hash_password, verify_password
from app.models import (
    User, Village, Complaint, DocumentApplication, DocumentAttachment, Notification
)
from app.api.routes.officer import (
    assign_officer_village, OfficerAssignVillageRequest,
    get_complaint_in_scope, complaint_rows,
)
from app.api.routes.citizen import submit_complaint, ComplaintCreateRequest
from app.api.routes.documents import (
    apply_document, ApplyDocumentRequest,
    list_officer_applications, update_application_status, UpdateApplicationStatusRequest,
    upload_completed_application_document, OfficerDocumentUploadRequest,
    get_document_attachment,
)
from app.services.village_scope import selected_village_ids


def setup_test_environment():
    with engine.begin() as connection:
        Base.metadata.create_all(bind=connection)
        for table in reversed(Base.metadata.sorted_tables):
            connection.execute(table.delete())
    init_db()
    
    suffix = uuid.uuid4().hex[:6]
    pwd = "securepassword123"

    with SessionLocal() as db:
        # Create 3 Villages
        v1 = Village(name=f"Wagholi_{suffix}", district="Pune", taluka="Haveli")
        v2 = Village(name=f"Khed_Shivapur_{suffix}", district="Pune", taluka="Haveli")
        v3 = Village(name=f"Baramati_Rural_{suffix}", district="Pune", taluka="Baramati")
        db.add_all([v1, v2, v3])
        db.flush()

        # Admin
        admin = User(
            full_name=f"Admin_{suffix}",
            email=f"admin_{suffix}@test.example",
            phone_number=f"98000{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="admin",
            is_active=True,
            village_id=None,
        )

        # Unassigned Officer (First Login Scenario)
        unassigned_officer = User(
            full_name=f"Officer_New_{suffix}",
            email=f"officer_new_{suffix}@test.example",
            phone_number=f"98111{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="village_officer",
            is_active=True,
            village_id=None,
        )

        # Officer 1 for Village 1
        officer1 = User(
            full_name=f"Officer_V1_{suffix}",
            email=f"officer1_{suffix}@test.example",
            phone_number=f"98222{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="village_officer",
            is_active=True,
            village_id=v1.id,
        )

        # Officer 2 for Village 2
        officer2 = User(
            full_name=f"Officer_V2_{suffix}",
            email=f"officer2_{suffix}@test.example",
            phone_number=f"98333{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="village_officer",
            is_active=True,
            village_id=v2.id,
        )

        # Citizen 1 in Village 1
        citizen1 = User(
            full_name=f"Citizen_V1_{suffix}",
            email=f"citizen1_{suffix}@test.example",
            phone_number=f"98444{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="villager",
            is_active=True,
            village_id=v1.id,
        )

        # Citizen 2 in Village 2
        citizen2 = User(
            full_name=f"Citizen_V2_{suffix}",
            email=f"citizen2_{suffix}@test.example",
            phone_number=f"98555{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="villager",
            is_active=True,
            village_id=v2.id,
        )

        # Unassigned Citizen (No village)
        unassigned_citizen = User(
            full_name=f"Citizen_NoVillage_{suffix}",
            email=f"citizen_novillage_{suffix}@test.example",
            phone_number=f"98666{suffix[:5]}",
            password_hash=hash_password(pwd),
            role="villager",
            is_active=True,
            village_id=None,
        )

        db.add_all([
            admin, unassigned_officer, officer1, officer2,
            citizen1, citizen2, unassigned_citizen
        ])
        db.commit()

        return {
            "v1_id": v1.id, "v1_name": v1.name, "v1_dist": v1.district, "v1_taluka": v1.taluka,
            "v2_id": v2.id, "v2_name": v2.name, "v2_dist": v2.district, "v2_taluka": v2.taluka,
            "v3_id": v3.id, "v3_name": v3.name, "v3_dist": v3.district, "v3_taluka": v3.taluka,
            "admin_id": admin.id,
            "unassigned_officer_id": unassigned_officer.id,
            "officer1_id": officer1.id,
            "officer2_id": officer2.id,
            "citizen1_id": citizen1.id,
            "citizen2_id": citizen2.id,
            "unassigned_citizen_id": unassigned_citizen.id,
        }


@pytest.fixture(scope="function")
def env():
    return setup_test_environment()


def test_1_unassigned_officer_cannot_access_dashboard_data(env):
    print("\n[TEST 1] Testing unassigned officer cannot access dashboard data...", flush=True)
    
    with SessionLocal() as db:
        unassigned_officer = db.get(User, env["unassigned_officer_id"])
  
        # 1. Selected village ids must reject unassigned officer with 403
        try:
            selected_village_ids(db, unassigned_officer, None, None, False, None)
            assert False, "Should have raised 403 Forbidden!"
        except HTTPException as e:
            assert e.status_code == 403
            assert "assigned" in e.detail.lower() and "village" in e.detail.lower()

        # 2. Document applications list must reject unassigned officer with 403
        try:
            list_officer_applications(officer=unassigned_officer, db=db)
            assert False, "Should have raised 403 Forbidden!"
        except HTTPException as e:
            assert e.status_code == 403
            assert "assigned" in e.detail.lower() and "village" in e.detail.lower()

    print(" -> PASSED: Unassigned officer strictly blocked with 403.", flush=True)

def test_2_officer_first_login_assignment_saves_correctly(env):
    print("\n[TEST 2] Testing officer first-login assignment saves district, taluka, village...", flush=True)
    with SessionLocal() as db:
        unassigned_officer = db.get(User, env["unassigned_officer_id"])
        
        payload = OfficerAssignVillageRequest(
            village_id=env["v3_id"],
            district=env["v3_dist"],
            taluka=env["v3_taluka"],
        )
        res = assign_officer_village(payload=payload, current_user=unassigned_officer, db=db)
        assert res["status"] == "success"
        assert res["user"]["village_id"] == env["v3_id"]
        assert res["user"]["village"]["name"] == env["v3_name"]

        # Verify DB persistence
        db.refresh(unassigned_officer)
        assert unassigned_officer.village_id == env["v3_id"]
        assert unassigned_officer.village.district == env["v3_dist"]
        assert unassigned_officer.village.taluka == env["v3_taluka"]

    print(" -> PASSED: First-login assignment successfully saved.", flush=True)


def test_3_officer_cannot_reassign_without_admin(env):
    print("\n[TEST 3] Testing assigned officer cannot reassign or change village without admin...", flush=True)
    with SessionLocal() as db:
        now_assigned_officer = db.get(User, env["unassigned_officer_id"])
        assignment = assign_officer_village(
            payload=OfficerAssignVillageRequest(
                village_id=env["v3_id"],
                district=env["v3_dist"],
                taluka=env["v3_taluka"],
            ),
            current_user=now_assigned_officer,
            db=db,
        )
        assert assignment["status"] == "success"
        assert now_assigned_officer.village_id == env["v3_id"]

        # Attempt to change to Village 1
        payload = OfficerAssignVillageRequest(
            village_id=env["v1_id"],
            district=env["v1_dist"],
            taluka=env["v1_taluka"],
        )
        try:
            assign_officer_village(payload=payload, current_user=now_assigned_officer, db=db)
            assert False, "Should have raised 409 Conflict!"
        except HTTPException as e:
            assert e.status_code == 409
            assert "administrator" in e.detail.lower()

    print(" -> PASSED: Officer prevented from unauthorized reassignment (409 Conflict).", flush=True)


def test_4_multiple_officers_assigned_to_different_villages(env):
    print("\n[TEST 4] Testing multiple officers are assigned to distinct villages...", flush=True)
    with SessionLocal() as db:
        off1 = db.get(User, env["officer1_id"])
        off2 = db.get(User, env["officer2_id"])
        off3 = db.get(User, env["unassigned_officer_id"])

        assignment = assign_officer_village(
            payload=OfficerAssignVillageRequest(
                village_id=env["v3_id"],
                district=env["v3_dist"],
                taluka=env["v3_taluka"],
            ),
            current_user=off3,
            db=db,
        )
        assert assignment["status"] == "success"
        assert off1.village_id == env["v1_id"]
        assert off2.village_id == env["v2_id"]
        assert off3.village_id == env["v3_id"]
        assert len({off1.village_id, off2.village_id, off3.village_id}) == 3

    print(" -> PASSED: 3 distinct officers correctly mapped to 3 distinct villages.", flush=True)


def test_5_villager_complaint_routing_to_correct_officer(env):
    print("\n[TEST 5] Testing villager complaint routing and strict cross-village access...", flush=True)
    with SessionLocal() as db:
        cit1 = db.get(User, env["citizen1_id"])
        off1 = db.get(User, env["officer1_id"])
        off2 = db.get(User, env["officer2_id"])

        # Citizen 1 submits a complaint (client tries to spoof another village ID or none)
        complaint_payload = ComplaintCreateRequest(
            complaint_text="Wagholi primary health center water supply pipeline leakage",
            language="marathi",
            area="Ward 2",
            affected_people=150,
            location_importance=3,
        )
        comp_res = submit_complaint(payload=complaint_payload, current_user=cit1, db=db)
        complaint_id = comp_res.complaint_id

        # Verify complaint was hard-bound to Citizen 1's authentic village
        comp_db = db.get(Complaint, complaint_id)
        assert comp_db.village_id == env["v1_id"]

        # Officer 1 (Village 1) retrieves complaints
        rows1 = complaint_rows(db, off1)
        comp_ids_1 = [c.id for c, _ in rows1]
        assert complaint_id in comp_ids_1

        # Officer 1 can inspect detail
        detail1 = get_complaint_in_scope(db, off1, complaint_id)
        assert detail1.id == complaint_id

        # Officer 2 (Village 2) lists complaints -> must NOT include complaint_id
        rows2 = complaint_rows(db, off2)
        comp_ids_2 = [c.id for c, _ in rows2]
        assert complaint_id not in comp_ids_2

        # Officer 2 tries direct access by ID -> must raise 403 Forbidden!
        try:
            get_complaint_in_scope(db, off2, complaint_id)
            assert False, "Officer 2 must be rejected with 403 Forbidden!"
        except HTTPException as e:
            assert e.status_code == 403
            assert "outside your assigned village" in e.detail.lower()

    print(" -> PASSED: Complaint routes to Officer 1; Officer 2 blocked with 403.", flush=True)


def test_6_document_application_routing_to_correct_officer(env):
    print("\n[TEST 6] Testing document application routing and cross-village lockdown...", flush=True)
    with SessionLocal() as db:
        cit1 = db.get(User, env["citizen1_id"])
        off1 = db.get(User, env["officer1_id"])
        off2 = db.get(User, env["officer2_id"])

        # Citizen 1 applies for a document
        doc_payload = ApplyDocumentRequest(
            document_type="birth_certificate",
            document_title="जन्म प्रमाणपत्र",
            applicant_name=cit1.full_name,
            phone_number=cit1.phone_number or "9844400000",
            details={"child_name": "Rohan", "dob": "2024-05-10"},
            attachments=[],
        )
        app_rec = apply_document(payload=doc_payload, current_user=cit1, db=db)
        app_id = app_rec.id

        # Verify hard-bound to Village 1
        assert app_rec.village_id == env["v1_id"]

        # Officer 1 sees it in their application list
        apps1 = list_officer_applications(officer=off1, db=db)
        assert any(a.id == app_id for a in apps1)

        # Officer 2 does NOT see it
        apps2 = list_officer_applications(officer=off2, db=db)
        assert not any(a.id == app_id for a in apps2)

        # Officer 2 tries to update status -> 403 Forbidden!
        try:
            update_application_status(
                application_id=app_id,
                payload=UpdateApplicationStatusRequest(status="Under Review"),
                officer=off2,
                db=db,
            )
            assert False, "Officer 2 must be rejected with 403!"
        except HTTPException as e:
            assert e.status_code == 403

        # Officer 2 tries to upload completed document -> 403 Forbidden!
        try:
            upload_completed_application_document(
                application_id=app_id,
                payload=OfficerDocumentUploadRequest(
                    file_name="doc.pdf",
                    content_base64="JVBERi0xLjQKMSAwIG9iago8PAovVHlwZSAvQ2F0YWxvZwovUGFnZXMgMiAwIFIKPj4KZW5kb2JqCg==",
                ),
                officer=off2,
                db=db,
            )
            assert False, "Officer 2 upload must be rejected with 403!"
        except HTTPException as e:
            assert e.status_code == 403

        # Officer 1 successfully updates status
        up_res = update_application_status(
            application_id=app_id,
            payload=UpdateApplicationStatusRequest(status="Under Review", officer_remarks="कागदपत्रे तपासणी सुरू"),
            officer=off1,
            db=db,
        )
        assert up_res.status == "Under Review"

    print(" -> PASSED: Document application routes to Officer 1; Officer 2 blocked with 403.", flush=True)


def test_7_unassigned_citizen_cannot_submit(env):
    print("\n[TEST 7] Testing unassigned citizen cannot submit complaint or document...", flush=True)
    with SessionLocal() as db:
        unassigned_cit = db.get(User, env["unassigned_citizen_id"])
        
        # Complaint rejected with 400
        try:
            submit_complaint(
                payload=ComplaintCreateRequest(complaint_text="No village complaint", language="english"),
                current_user=unassigned_cit,
                db=db,
            )
            assert False, "Should have raised 400 Bad Request!"
        except HTTPException as e:
            assert e.status_code == 400

        # Document application rejected with 400
        try:
            apply_document(
                payload=ApplyDocumentRequest(
                    document_type="birth_certificate",
                    document_title="Birth Cert",
                    applicant_name="Test",
                    phone_number="9800000000",
                ),
                current_user=unassigned_cit,
                db=db,
            )
            assert False, "Should have raised 400 Bad Request!"
        except HTTPException as e:
            assert e.status_code == 400

    print(" -> PASSED: Unassigned citizen rejected with 400 Bad Request.", flush=True)


def test_8_notifications_delivered_to_correct_officer_and_villager(env):
    print("\n[TEST 8] Testing notifications are delivered to assigned officer...", flush=True)
    with SessionLocal() as db:
        cit1 = db.get(User, env["citizen1_id"])
        submit_complaint(
            payload=ComplaintCreateRequest(
                complaint_text="Independent notification routing check",
                language="marathi",
                area="Ward 1",
            ),
            current_user=cit1,
            db=db,
        )
        apply_document(
            payload=ApplyDocumentRequest(
                document_type="birth_certificate",
                document_title="Birth Certificate",
                applicant_name=cit1.full_name,
                phone_number=cit1.phone_number,
            ),
            current_user=cit1,
            db=db,
        )

        # Check notifications for Officer 1 (assigned to Village 1)
        notifs_off1 = db.query(Notification).filter(Notification.user_id == env["officer1_id"]).all()
        assert len(notifs_off1) >= 1
        assert any("तक्रार" in n.message or "अर्ज" in n.message for n in notifs_off1)

        # Check notifications for Officer 2 (assigned to Village 2) -> should have ZERO notifications for Village 1
        notifs_off2 = db.query(Notification).filter(Notification.user_id == env["officer2_id"]).all()
        assert len(notifs_off2) == 0

    print(" -> PASSED: Notifications delivered exclusively to assigned Village 1 officer.", flush=True)


def test_9_admin_unrestricted_oversight(env):
    print("\n[TEST 9] Testing administrator oversight and cross-village governance...", flush=True)
    with SessionLocal() as db:
        admin = db.get(User, env["admin_id"])
        citizen = db.get(User, env["citizen1_id"])

        submit_complaint(
            payload=ComplaintCreateRequest(
                complaint_text="Independent administrator oversight complaint",
                language="english",
            ),
            current_user=citizen,
            db=db,
        )
        apply_document(
            payload=ApplyDocumentRequest(
                document_type="birth_certificate",
                document_title="Birth Certificate",
                applicant_name=citizen.full_name,
                phone_number=citizen.phone_number,
            ),
            current_user=citizen,
            db=db,
        )
        
        # Admin can view all complaints
        admin_rows = complaint_rows(db, admin, all_villages=True)
        assert len(admin_rows) >= 1

        # Admin can view all applications
        admin_apps = list_officer_applications(officer=admin, db=db)
        assert len(admin_apps) >= 1

    print(" -> PASSED: Admin maintains statewide oversight without restriction.", flush=True)


def test_10_officer_subsequent_login_loads_saved_assignment(env):
    print("\n[TEST 10] Testing officer subsequent login automatically loads assigned village...", flush=True)
    from app.api.routes.auth import login as auth_login
    from app.schemas.auth import LoginRequest
    with SessionLocal() as db:
        off1 = db.get(User, env["officer1_id"])
        login_res = auth_login(payload=LoginRequest(identifier=off1.email, password="securepassword123"), db=db)
        assert login_res.user.village_id == env["v1_id"]
        assert login_res.user.village is not None
        assert login_res.user.village.name == env["v1_name"]
        assert login_res.user.village.district == env["v1_dist"]
        assert login_res.user.village.taluka == env["v1_taluka"]
    print(" -> PASSED: Subsequent login immediately loads saved village without re-prompting.", flush=True)


def run_all_tests():
    print("==================================================================")
    print("      VILLAGER-TO-OFFICER ROUTING & VILLAGE ASSIGNMENT SUITE      ")
    print("==================================================================")
    env = setup_test_environment()
    test_1_unassigned_officer_cannot_access_dashboard_data(env)
    test_2_officer_first_login_assignment_saves_correctly(env)
    test_3_officer_cannot_reassign_without_admin(env)
    test_4_multiple_officers_assigned_to_different_villages(env)
    test_5_villager_complaint_routing_to_correct_officer(env)
    test_6_document_application_routing_to_correct_officer(env)
    test_7_unassigned_citizen_cannot_submit(env)
    test_8_notifications_delivered_to_correct_officer_and_villager(env)
    test_9_admin_unrestricted_oversight(env)
    test_10_officer_subsequent_login_loads_saved_assignment(env)
    print("\n==================================================================")
    print("      ALL 10 INTEGRATION TESTS PASSED WITH 100% SUCCESS!         ")
    print("==================================================================")


if __name__ == "__main__":
    run_all_tests()
