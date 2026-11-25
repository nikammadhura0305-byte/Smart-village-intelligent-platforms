import json
from datetime import datetime
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from pydantic import BaseModel, Field
from sqlalchemy import desc, func, or_, select
from sqlalchemy.orm import Session, joinedload

from app.core.dependencies import get_current_user, require_admin, require_officer
from app.db.session import get_db
from app.models.administration import (
    AuditLog,
    DigitalHandover,
    GramSabhaMeeting,
    OfficerAssignment,
    OfficerTransfer,
)
from app.models.complaint import Complaint
from app.models.document_application import DocumentApplication
from app.models.phase5 import Announcement, VillageDevelopmentPlan
from app.models.user import User, Village

router = APIRouter(prefix="/admin", tags=["Super Admin"])


# ============================================================================
# AUDIT LOGGING HELPER
# ============================================================================

def log_audit_action(
    db: Session,
    actor: User,
    action: str,
    resource_type: str,
    resource_id: str | None = None,
    village_id: int | None = None,
    details: dict[str, Any] | None = None,
    before_state: dict[str, Any] | None = None,
    after_state: dict[str, Any] | None = None,
    ip_address: str | None = None,
) -> None:
    try:
        log = AuditLog(
            actor_id=actor.id,
            actor_name=actor.full_name,
            actor_role=actor.role,
            action=action,
            resource_type=resource_type,
            resource_id=str(resource_id) if resource_id is not None else None,
            village_id=village_id,
            details_json=json.dumps(details or {}, ensure_ascii=False),
            before_state_json=json.dumps(before_state, ensure_ascii=False) if before_state else None,
            after_state_json=json.dumps(after_state, ensure_ascii=False) if after_state else None,
            ip_address=ip_address,
        )
        db.add(log)
        db.commit()
    except Exception as e:
        db.rollback()


# ============================================================================
# SCHEMAS
# ============================================================================

class OfficerApprovalRequest(BaseModel):
    is_approved: bool
    rejection_reason: str | None = None
    assigned_village_id: int | None = None
    assignment_type: str = "PRIMARY"
    order_number: str | None = None


class OfficerAssignmentCreate(BaseModel):
    officer_id: int
    village_id: int
    assignment_type: str = Field(default="PRIMARY", description="PRIMARY or ADDITIONAL_CHARGE")
    order_number: str | None = None
    remarks: str | None = None


class OfficerTransferCreate(BaseModel):
    officer_id: int
    from_village_id: int
    to_village_id: int
    transfer_order_no: str
    effective_date: datetime | None = None
    reason: str | None = None


class HandoverCreate(BaseModel):
    village_id: int
    to_officer_id: int | None = None
    transfer_id: int | None = None
    administrative_notes: str = ""
    attachments_json: str = "[]"


# ============================================================================
# SUPER ADMIN APIS
# ============================================================================

@router.get("/overview")
def get_admin_overview(
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> dict[str, Any]:
    """Summary overview of villages, officers, complaints, and system metrics."""
    total_villages = db.scalar(select(func.count(Village.id))) or 0
    total_officers = db.scalar(
        select(func.count(User.id)).where(User.role.in_(["village_officer", "officer"]))
    ) or 0
    pending_officers = db.scalar(
        select(func.count(User.id)).where(
            User.role.in_(["village_officer", "officer"]),
            User.is_active.is_(False),
        )
    ) or 0
    total_complaints = db.scalar(select(func.count(Complaint.id))) or 0
    pending_complaints = db.scalar(
        select(func.count(Complaint.id)).where(Complaint.status.ilike("%pending%"))
    ) or 0
    total_applications = db.scalar(select(func.count(DocumentApplication.id))) or 0
    pending_transfers = db.scalar(
        select(func.count(OfficerTransfer.id)).where(OfficerTransfer.handover_status != "COMPLETED")
    ) or 0

    return {
        "status": "success",
        "data": {
            "total_villages": total_villages,
            "total_officers": total_officers,
            "pending_officers_approval": pending_officers,
            "total_complaints": total_complaints,
            "pending_complaints": pending_complaints,
            "total_document_applications": total_applications,
            "pending_transfers": pending_transfers,
            "system_health": "Optimal (FastAPI + SQLite + SQLite WAL)",
            "timestamp": datetime.utcnow().isoformat(),
        },
    }


@router.get("/officers")
def list_officers(
    status_filter: str | None = Query(None, description="all, pending, active"),
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> list[dict[str, Any]]:
    """List officers with active village assignments and status."""
    stmt = (
        select(User)
        .options(joinedload(User.village))
        .where(User.role.in_(["village_officer", "officer"]))
        .order_by(desc(User.created_at))
    )

    if status_filter == "pending":
        stmt = stmt.where(User.is_active.is_(False))
    elif status_filter == "active":
        stmt = stmt.where(User.is_active.is_(True))

    users = db.scalars(stmt).unique().all()
    results = []

    for u in users:
        # Check active assignments
        assignments = db.scalars(
            select(OfficerAssignment)
            .options(joinedload(OfficerAssignment.village))
            .where(OfficerAssignment.officer_id == u.id, OfficerAssignment.status == "ACTIVE")
        ).all()

        results.append({
            "id": u.id,
            "full_name": u.full_name,
            "email": u.email,
            "phone_number": u.phone_number,
            "is_active": u.is_active,
            "primary_village": {
                "id": u.village.id if u.village else None,
                "name": u.village.name if u.village else None,
                "taluka": u.village.taluka if u.village else None,
                "district": u.village.district if u.village else None,
            } if u.village else None,
            "active_assignments": [
                {
                    "assignment_id": a.id,
                    "village_id": a.village_id,
                    "village_name": a.village.name if a.village else "",
                    "assignment_type": a.assignment_type,
                    "order_number": a.order_number,
                    "start_date": a.start_date.isoformat() if a.start_date else None,
                }
                for a in assignments
            ],
            "created_at": u.created_at.isoformat() if u.created_at else None,
        })

    return results


@router.post("/officers/{officer_id}/approval")
def review_officer_registration(
    officer_id: int,
    payload: OfficerApprovalRequest,
    request: Request,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> dict[str, Any]:
    """Approve or reject a pending village officer registration."""
    user = db.scalar(select(User).where(User.id == officer_id))
    if not user:
        raise HTTPException(status_code=404, detail="Officer user not found")

    before_state = {"is_active": user.is_active, "role": user.role, "village_id": user.village_id}

    if payload.is_approved:
        user.is_active = True
        user.role = "village_officer"
        if payload.assigned_village_id:
            user.village_id = payload.assigned_village_id

            # Create an active primary assignment
            assignment = OfficerAssignment(
                officer_id=user.id,
                village_id=payload.assigned_village_id,
                assignment_type=payload.assignment_type,
                status="ACTIVE",
                order_number=payload.order_number or f"GOV-MAH-GP-{user.id}-{int(datetime.utcnow().timestamp())}",
                assigned_by_admin_id=admin.id,
                remarks="Approved by Super Admin",
            )
            db.add(assignment)

        db.commit()

        log_audit_action(
            db=db,
            actor=admin,
            action="OFFICER_APPROVED",
            resource_type="USER",
            resource_id=str(user.id),
            village_id=user.village_id,
            details={"approved": True, "order_number": payload.order_number},
            before_state=before_state,
            after_state={"is_active": user.is_active, "village_id": user.village_id},
            ip_address=request.client.host if request.client else None,
        )

        return {"status": "success", "message": f"Officer {user.full_name} approved successfully."}
    else:
        user.is_active = False
        db.commit()

        log_audit_action(
            db=db,
            actor=admin,
            action="OFFICER_REJECTED",
            resource_type="USER",
            resource_id=str(user.id),
            details={"reason": payload.rejection_reason},
            before_state=before_state,
            after_state={"is_active": False},
            ip_address=request.client.host if request.client else None,
        )

        return {"status": "success", "message": f"Officer registration rejected: {payload.rejection_reason}"}


# ============================================================================
# ASSIGNMENTS & TRANSFERS
# ============================================================================

@router.post("/assignments")
def create_village_assignment(
    payload: OfficerAssignmentCreate,
    request: Request,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> dict[str, Any]:
    """Assign an officer to a primary or additional village charge."""
    officer = db.scalar(select(User).where(User.id == payload.officer_id))
    if not officer:
        raise HTTPException(status_code=404, detail="Officer not found")

    village = db.scalar(select(Village).where(Village.id == payload.village_id))
    if not village:
        raise HTTPException(status_code=404, detail="Village not found")

    assignment = OfficerAssignment(
        officer_id=officer.id,
        village_id=village.id,
        assignment_type=payload.assignment_type,
        status="ACTIVE",
        order_number=payload.order_number or f"ORD-GP-{officer.id}-{village.id}",
        assigned_by_admin_id=admin.id,
        remarks=payload.remarks,
    )
    db.add(assignment)

    if payload.assignment_type == "PRIMARY":
        officer.village_id = village.id

    db.commit()
    db.refresh(assignment)

    log_audit_action(
        db=db,
        actor=admin,
        action="VILLAGE_ASSIGNMENT_CREATED",
        resource_type="OFFICER_ASSIGNMENT",
        resource_id=str(assignment.id),
        village_id=village.id,
        details={"officer_id": officer.id, "type": payload.assignment_type, "order": assignment.order_number},
        ip_address=request.client.host if request.client else None,
    )

    return {
        "status": "success",
        "message": f"Officer {officer.full_name} assigned to {village.name} ({payload.assignment_type}).",
        "assignment_id": assignment.id,
    }


@router.post("/assignments/{assignment_id}/revoke")
def revoke_village_assignment(
    assignment_id: int,
    request: Request,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> dict[str, Any]:
    """Instantly revoke an officer's access to a village on the server side."""
    assignment = db.scalar(select(OfficerAssignment).where(OfficerAssignment.id == assignment_id))
    if not assignment:
        raise HTTPException(status_code=404, detail="Assignment not found")

    assignment.status = "REVOKED"
    assignment.end_date = datetime.utcnow()

    # If it was the primary village, clear user.village_id
    officer = db.scalar(select(User).where(User.id == assignment.officer_id))
    if officer and officer.village_id == assignment.village_id:
        officer.village_id = None

    db.commit()

    log_audit_action(
        db=db,
        actor=admin,
        action="VILLAGE_ASSIGNMENT_REVOKED",
        resource_type="OFFICER_ASSIGNMENT",
        resource_id=str(assignment.id),
        village_id=assignment.village_id,
        details={"officer_id": assignment.officer_id},
        ip_address=request.client.host if request.client else None,
    )

    return {"status": "success", "message": "Assignment revoked successfully."}


@router.post("/transfers")
def create_officer_transfer(
    payload: OfficerTransferCreate,
    request: Request,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> dict[str, Any]:
    """Execute an official Gramsevak transfer order with digital handover initiation."""
    officer = db.scalar(select(User).where(User.id == payload.officer_id))
    if not officer:
        raise HTTPException(status_code=404, detail="Officer not found")

    from_v = db.scalar(select(Village).where(Village.id == payload.from_village_id))
    to_v = db.scalar(select(Village).where(Village.id == payload.to_village_id))
    if not from_v or not to_v:
        raise HTTPException(status_code=404, detail="Source or destination village not found")

    # 1. Create transfer record
    transfer = OfficerTransfer(
        transfer_order_no=payload.transfer_order_no,
        officer_id=officer.id,
        from_village_id=from_v.id,
        to_village_id=to_v.id,
        effective_date=payload.effective_date or datetime.utcnow(),
        handover_status="PENDING",
        reason=payload.reason,
        approved_by_admin_id=admin.id,
    )
    db.add(transfer)
    db.flush()

    # 2. Revoke old village assignments
    old_assignments = db.scalars(
        select(OfficerAssignment).where(
            OfficerAssignment.officer_id == officer.id,
            OfficerAssignment.village_id == from_v.id,
            OfficerAssignment.status == "ACTIVE",
        )
    ).all()
    for a in old_assignments:
        a.status = "TRANSFERRED"
        a.end_date = datetime.utcnow()

    # 3. Create new village assignment
    new_assignment = OfficerAssignment(
        officer_id=officer.id,
        village_id=to_v.id,
        assignment_type="PRIMARY",
        status="ACTIVE",
        order_number=payload.transfer_order_no,
        assigned_by_admin_id=admin.id,
        remarks=f"Transferred from {from_v.name}",
    )
    db.add(new_assignment)
    officer.village_id = to_v.id

    # 4. Count pending tasks for digital handover initialization
    pending_complaints = db.scalar(
        select(func.count(Complaint.id)).where(
            Complaint.village_id == from_v.id,
            Complaint.status.ilike("%pending%"),
        )
    ) or 0
    pending_apps = db.scalar(
        select(func.count(DocumentApplication.id)).where(
            DocumentApplication.village_id == from_v.id,
            DocumentApplication.status.ilike("%submitted%"),
        )
    ) or 0

    handover = DigitalHandover(
        transfer_id=transfer.id,
        village_id=from_v.id,
        from_officer_id=officer.id,
        pending_complaints_count=pending_complaints,
        pending_applications_count=pending_apps,
        status="SUBMITTED",
        administrative_notes=f"Automatic handover generated upon transfer order {payload.transfer_order_no}.",
    )
    db.add(handover)

    db.commit()

    log_audit_action(
        db=db,
        actor=admin,
        action="OFFICER_TRANSFERRED",
        resource_type="OFFICER_TRANSFER",
        resource_id=str(transfer.id),
        village_id=to_v.id,
        details={
            "from_village": from_v.name,
            "to_village": to_v.name,
            "order": payload.transfer_order_no,
        },
        ip_address=request.client.host if request.client else None,
    )

    return {
        "status": "success",
        "message": f"Officer {officer.full_name} transferred from {from_v.name} to {to_v.name}.",
        "transfer_id": transfer.id,
        "handover_id": handover.id,
    }


# ============================================================================
# AUDIT LOGS & HANDOVERS
# ============================================================================

@router.get("/audit-logs")
def get_audit_logs(
    limit: int = Query(50, le=200),
    action: str | None = None,
    village_id: int | None = None,
    db: Session = Depends(get_db),
    admin: User = Depends(require_admin),
) -> list[dict[str, Any]]:
    """Retrieve system-wide immutable activity history and audit logs."""
    stmt = select(AuditLog).order_by(desc(AuditLog.created_at)).limit(limit)
    if action:
        stmt = stmt.where(AuditLog.action == action)
    if village_id:
        stmt = stmt.where(AuditLog.village_id == village_id)

    logs = db.scalars(stmt).all()
    return [
        {
            "id": l.id,
            "actor_id": l.actor_id,
            "actor_name": l.actor_name,
            "actor_role": l.actor_role,
            "action": l.action,
            "resource_type": l.resource_type,
            "resource_id": l.resource_id,
            "village_id": l.village_id,
            "details": json.loads(l.details_json or "{}"),
            "ip_address": l.ip_address,
            "created_at": l.created_at.isoformat() if l.created_at else None,
        }
        for l in logs
    ]


@router.get("/handovers")
def list_handovers(
    village_id: int | None = None,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """List digital handovers for administrative continuity."""
    stmt = select(DigitalHandover).options(
        joinedload(DigitalHandover.village),
        joinedload(DigitalHandover.from_officer),
        joinedload(DigitalHandover.to_officer),
    ).order_by(desc(DigitalHandover.created_at))

    if current_user.role != "admin":
        stmt = stmt.where(
            or_(
                DigitalHandover.from_officer_id == current_user.id,
                DigitalHandover.to_officer_id == current_user.id,
                DigitalHandover.village_id == current_user.village_id,
            )
        )
    elif village_id:
        stmt = stmt.where(DigitalHandover.village_id == village_id)

    handovers = db.scalars(stmt).unique().all()
    return [
        {
            "id": h.id,
            "transfer_id": h.transfer_id,
            "village_id": h.village_id,
            "village_name": h.village.name if h.village else "",
            "from_officer_name": h.from_officer.full_name if h.from_officer else "",
            "to_officer_name": h.to_officer.full_name if h.to_officer else "Pending Assignment",
            "pending_complaints_count": h.pending_complaints_count,
            "pending_applications_count": h.pending_applications_count,
            "ongoing_projects_summary": h.ongoing_projects_summary,
            "unresolved_issues_summary": h.unresolved_issues_summary,
            "administrative_notes": h.administrative_notes,
            "outgoing_officer_ack": h.outgoing_officer_ack,
            "incoming_officer_ack": h.incoming_officer_ack,
            "status": h.status,
            "created_at": h.created_at.isoformat() if h.created_at else None,
            "acknowledged_at": h.acknowledged_at.isoformat() if h.acknowledged_at else None,
        }
        for h in handovers
    ]


@router.post("/handovers/{handover_id}/acknowledge")
def acknowledge_handover(
    handover_id: int,
    request: Request,
    db: Session = Depends(get_db),
    officer: User = Depends(require_officer),
) -> dict[str, Any]:
    """Acknowledge receipt of a digital village handover by outgoing or incoming officer."""
    h = db.scalar(select(DigitalHandover).where(DigitalHandover.id == handover_id))
    if not h:
        raise HTTPException(status_code=404, detail="Handover record not found")

    if officer.id == h.from_officer_id:
        h.outgoing_officer_ack = True
    elif officer.id == h.to_officer_id or officer.role == "admin":
        h.incoming_officer_ack = True
        h.status = "ACKNOWLEDGED"
        h.acknowledged_at = datetime.utcnow()
    else:
        raise HTTPException(status_code=403, detail="Not authorized to acknowledge this handover")

    db.commit()

    log_audit_action(
        db=db,
        actor=officer,
        action="HANDOVER_ACKNOWLEDGED",
        resource_type="DIGITAL_HANDOVER",
        resource_id=str(h.id),
        village_id=h.village_id,
        details={"officer_id": officer.id, "status": h.status},
        ip_address=request.client.host if request.client else None,
    )

    return {"status": "success", "message": "Digital handover acknowledged successfully."}
