import mimetypes
from pathlib import Path
from typing import Any
from pydantic import BaseModel, Field

UPLOAD_DIR = Path(__file__).resolve().parents[3] / "uploads" / "evidence"

import csv
import io
import math
from collections import Counter, defaultdict
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import FileResponse, Response
from sqlalchemy import desc, or_, select
from sqlalchemy.orm import Session, selectinload

from app.ai.departments import CATEGORY_DEPARTMENTS
from app.ai.priority import priority_response_fields
from app.ai.severity import (
    EMERGENCY_TERMS,
    detect_severity,
    severity_persistence_fields,
    severity_response_fields,
)
from app.core.dependencies import require_officer
from app.db.session import get_db
from app.models import (
    AIAnalysis,
    Announcement,
    Complaint,
    PriorityHistory,
    User,
    Village,
    VillageBeneficiary,
    VillageDevelopmentPlan,
    VillageProfileUpdate,
    VillagePropertyRecord,
    VillageServiceConfig,
    SeverityReview,
)
from app.services.notifications import NotificationEvent, NotificationService
from app.services.priority import recalculate_priority
from app.services.verification import VerificationService
from app.services.village_scope import selected_village_ids
from app.schemas.officer import (
    AdvancedAnalyticsResponse,
    AIOverrideRequest,
    AreaBubblePoint,
    AssignmentRequest,
    CategoryBubblePoint,
    ComplaintDetail,
    ComplaintStatus,
    ComplaintSummary,
    DashboardResponse,
    DigitalTwinResponse,
    FrequentIssueItem,
    HeatmapPoint,
    InsightResponse,
    OfficerOption,
    PriorityHistoryEntry,
    ResolutionAnalytics,
    SeverityReviewEntry,
    StatusUpdateRequest,
    VillageAsset,
    VillageOption,
    DirectoryVillageCreateRequest,
    WorkOrderActionRequest,
)

router = APIRouter(prefix="/officer", tags=["officer"], dependencies=[Depends(require_officer)])
notification_service = NotificationService()
verification_service = VerificationService(notification_service)


class OfficerAssignVillageRequest(BaseModel):
    village_id: int = Field(gt=0)
    district: str | None = None
    taluka: str | None = None


@router.post("/assign-village")
def assign_officer_village(
    payload: OfficerAssignVillageRequest,
    current_user: User = Depends(require_officer),
    db: Session = Depends(get_db),
) -> dict[str, Any]:
    """Allows an unassigned village officer to complete their mandatory first-login village assignment."""
    if current_user.role != "admin" and current_user.village_id is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Officer already has an assigned village. Reassignment requires administrator authorization.",
        )

    village = db.get(Village, payload.village_id)
    if village is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Selected village was not found",
        )

    if payload.district and village.district.strip().casefold() != payload.district.strip().casefold():
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Village does not match the specified district",
        )
    if payload.taluka and (village.taluka or "").strip().casefold() != payload.taluka.strip().casefold():
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Village does not match the specified taluka",
        )

    current_user.village_id = village.id

    try:
        from app.models.administration import OfficerAssignment
        assignment = OfficerAssignment(
            officer_id=current_user.id,
            village_id=village.id,
            assigned_by=current_user.id,
            status="ACTIVE",
        )
        db.add(assignment)
    except Exception:
        pass

    db.commit()
    db.refresh(current_user)

    return {
        "status": "success",
        "message": "Village successfully assigned",
        "user": {
            "id": current_user.id,
            "full_name": current_user.full_name,
            "email": current_user.email,
            "phone_number": current_user.phone_number,
            "role": current_user.role,
            "village_id": village.id,
            "village": {
                "id": village.id,
                "name": village.name,
                "district": village.district,
                "taluka": village.taluka,
            },
        },
    }


def latest_analysis(db: Session, complaint_id: int) -> AIAnalysis | None:
    return db.scalar(
        select(AIAnalysis)
        .options(selectinload(AIAnalysis.severity_reviews))
        .where(AIAnalysis.complaint_id == complaint_id)
        .order_by(desc(AIAnalysis.analysis_timestamp))
        .limit(1)
    )


def latest_severity_review(analysis: AIAnalysis | None) -> SeverityReview | None:
    if analysis is None or not analysis.severity_reviews:
        return None
    return analysis.severity_reviews[-1]


def effective_severity(analysis: AIAnalysis | None) -> str | None:
    review = latest_severity_review(analysis)
    if review is not None:
        return review.corrected_severity
    return analysis.severity if analysis is not None else None


def as_utc(value: datetime | None) -> datetime | None:
    if value is None:
        return None
    if value.tzinfo is None:
        return value.replace(tzinfo=UTC)
    return value.astimezone(UTC)


def complaint_rows(
    db: Session,
    current_user: User,
    village_id: int | None = None,
    district: str | None = None,
    all_villages: bool = False,
    taluka: str | None = None,
) -> list[tuple[Complaint, AIAnalysis | None]]:
    village_ids = selected_village_ids(
        db, current_user, village_id, district, all_villages, taluka
    )
    query = select(Complaint)
    if village_ids is not None:
        if not village_ids:
            return []
        query = query.where(Complaint.village_id.in_(village_ids))

    complaints = db.scalars(
        query.order_by(
            desc(Complaint.created_at),
            desc(Complaint.id),
        )
    ).all()

    return [
        (complaint, latest_analysis(db, complaint.id))
        for complaint in complaints
    ]


def get_complaint_in_scope(
    db: Session,
    current_user: User,
    complaint_id: int,
    village_id: int | None = None,
    district: str | None = None,
    all_villages: bool = False,
    taluka: str | None = None,
) -> Complaint:
    complaint = db.get(Complaint, complaint_id)
    if complaint is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Complaint not found",
        )

    if current_user.role == "admin":
        if village_id is not None or district is not None or taluka is not None or all_villages:
            allowed_village_ids = selected_village_ids(
                db,
                current_user,
                village_id,
                district,
                all_villages,
                taluka,
            )
            if allowed_village_ids is not None and complaint.village_id not in allowed_village_ids:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Complaint not found in selected scope",
                )
        return complaint

    # Strict village officer boundary lockdown (Phase 5)
    if current_user.village_id is None:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Forbidden: You have no assigned village",
        )

    if complaint.village_id != current_user.village_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Forbidden: You are not authorized to access complaints outside your assigned village",
        )

    # Validate query parameters against officer's scope
    selected_village_ids(
        db,
        current_user,
        village_id,
        district,
        all_villages,
        taluka,
    )

    return complaint


def normalize_filter(value: str | None) -> str | None:
    if value is None:
        return None
    normalized = value.strip()
    return normalized.lower() if normalized else None


def search_matches(complaint: Complaint, analysis: AIAnalysis | None, query: str) -> bool:
    searchable_values = [
        complaint.text,
        complaint.exact_location,
        complaint.area,
        complaint.lane,
        complaint.lane_number,
        complaint.status,
        complaint.assigned_department,
        complaint.village.name if complaint.village else None,
        analysis.category if analysis and analysis.category else None,
        analysis.recommended_department if analysis and analysis.recommended_department else None,
    ]
    haystack = " ".join(
        str(value) for value in searchable_values if value is not None and str(value).strip()
    ).lower()
    return query in haystack


def is_valid_coordinate(latitude: float | int | str | None, longitude: float | int | str | None) -> bool:
    try:
        lat = float(latitude)
        lon = float(longitude)
    except (TypeError, ValueError):
        return False

    return math.isfinite(lat) and math.isfinite(lon) and -90 <= lat <= 90 and -180 <= lon <= 180


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    rlat1 = math.radians(lat1)
    rlat2 = math.radians(lat2)
    dlat = math.radians(lat2 - lat1)
    dlon = math.radians(lon2 - lon1)
    a = (
        math.sin(dlat / 2) ** 2
        + math.cos(rlat1) * math.cos(rlat2) * math.sin(dlon / 2) ** 2
    )
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
    return 6371.0 * c


def complaint_boundary_status(
    complaint: Complaint,
    village: Village | None = None,
) -> dict[str, float | bool | None]:
    village_obj = complaint.village if complaint.village is not None else village
    if village_obj is None:
        return {
            "distance_from_village_km": None,
            "boundary_radius_km": None,
            "is_valid_coordinate": is_valid_coordinate(complaint.latitude, complaint.longitude),
            "is_outside_boundary": False,
        }

    valid = is_valid_coordinate(complaint.latitude, complaint.longitude)
    if not valid or village_obj.latitude is None or village_obj.longitude is None:
        return {
            "distance_from_village_km": None,
            "boundary_radius_km": village_obj.boundary_radius_km if hasattr(village_obj, "boundary_radius_km") else None,
            "is_valid_coordinate": valid,
            "is_outside_boundary": False,
        }

    distance_km = haversine_km(
        float(complaint.latitude),
        float(complaint.longitude),
        float(village_obj.latitude),
        float(village_obj.longitude),
    )
    radius_km = float(village_obj.boundary_radius_km) if village_obj.boundary_radius_km is not None else None
    is_outside_boundary = radius_km is not None and distance_km > radius_km

    return {
        "distance_from_village_km": round(distance_km, 2),
        "boundary_radius_km": round(radius_km, 2) if radius_km is not None else None,
        "is_valid_coordinate": True,
        "is_outside_boundary": is_outside_boundary,
    }


def is_complaint_overdue(complaint: Complaint) -> bool:
    if complaint.status not in {"Pending", "Assigned", "In Progress", "Reopened"}:
        return False

    expected_resolution_date = complaint.expected_resolution_date
    if expected_resolution_date is None:
        return False

    if expected_resolution_date.tzinfo is None:
        expected_resolution_date = expected_resolution_date.replace(tzinfo=UTC)

    return expected_resolution_date < datetime.now(UTC)


def summary(complaint: Complaint, analysis: AIAnalysis | None) -> ComplaintSummary:
    complaint_title = complaint.text.strip()[:80] if complaint.text else "Complaint"
    location_parts = [
        part
        for part in [
            complaint.lane,
            complaint.lane_number,
            complaint.exact_location,
            complaint.area,
        ]
        if part
    ]

    has_coords = is_valid_coordinate(complaint.latitude, complaint.longitude)
    district_name = complaint.village.district if complaint.village else None
    taluka_name = getattr(complaint.village, "taluka", None) if complaint.village else None
    review = latest_severity_review(analysis)
    severity_fields = severity_response_fields(
        analysis.severity_score if analysis else None,
        analysis.severity_factor_scores_json if analysis else None,
        analysis.severity_missing_factors_json if analysis else None,
        analysis.severity_algorithm_version if analysis else None,
    )
    priority_fields = priority_response_fields(
        analysis.priority_severity_factor if analysis else None,
        analysis.priority_urgency_factor if analysis else None,
        analysis.priority_waiting_time_factor if analysis else None,
        analysis.priority_factor_contributions_json if analysis else None,
        analysis.priority_factor_explanations_json if analysis else None,
        analysis.priority_missing_factors_json if analysis else None,
        analysis.priority_complete if analysis else None,
        analysis.priority_algorithm_version if analysis else None,
        as_utc(analysis.priority_calculated_at) if analysis else None,
    )

    return ComplaintSummary(
        id=complaint.id,
        title=complaint_title,
        text=complaint.text,
        village=complaint.village.name if complaint.village else None,
        district=district_name,
        taluka=taluka_name,
        status=complaint.status,
        created_at=complaint.created_at,
        category=analysis.category if analysis else None,
        severity=effective_severity(analysis),
        calculated_severity=analysis.severity if analysis else None,
        severity_score=analysis.severity_score if analysis else None,
        severity_reviewed=review is not None,
        severity_review_reason=review.reason if review else None,
        severity_reviewed_at=as_utc(review.created_at) if review else None,
        severity_reviewed_by=review.officer.full_name if review else None,
        severity_explanation=analysis.severity_explanation if analysis else None,
        severity_missing_factors=severity_fields["severity_missing_factors"],
        severity_complete=severity_fields["severity_complete"],
        severity_algorithm_version=severity_fields["severity_algorithm_version"],
        priority_level=analysis.priority_level if analysis else None,
        priority_score=analysis.priority_score if analysis else None,
        **priority_fields,
        priority_explanation=analysis.priority_explanation if analysis else None,
        assigned_department=complaint.assigned_department,
        location=" · ".join(location_parts) if location_parts else None,
        has_coordinates=has_coords,
        is_overdue=is_complaint_overdue(complaint),
    )


def detail(complaint: Complaint, analysis: AIAnalysis | None) -> ComplaintDetail:
    summary_data = summary(complaint, analysis)
    valid_coords = is_valid_coordinate(complaint.latitude, complaint.longitude)
    severity_details = severity_response_fields(
        analysis.severity_score if analysis else None,
        analysis.severity_factor_scores_json if analysis else None,
        analysis.severity_missing_factors_json if analysis else None,
        analysis.severity_algorithm_version if analysis else None,
    )
    for key in (
        "severity_score",
        "severity_missing_factors",
        "severity_complete",
        "severity_algorithm_version",
    ):
        severity_details.pop(key)
    return ComplaintDetail(
        **summary_data.model_dump(),
        language=complaint.language,
        lane=complaint.lane,
        lane_number=complaint.lane_number,
        exact_location=complaint.exact_location,
        area=complaint.area,
        latitude=complaint.latitude,
        longitude=complaint.longitude,
        is_valid_coordinate=valid_coords,
        evidence_url=complaint.evidence_url,
        affected_people=complaint.affected_people,
        repeated_complaints=complaint.repeated_complaints,
        assigned_officer_id=complaint.assigned_officer_id,
        assigned_officer_name=complaint.assigned_officer.full_name if complaint.assigned_officer else None,
        assigned_at=as_utc(complaint.assigned_at),
        expected_resolution_date=as_utc(complaint.expected_resolution_date),
        action_notes=complaint.action_notes,
        repair_evidence_url=complaint.repair_evidence_url,
        completion_date=as_utc(complaint.completion_date),
        ai_confidence=analysis.confidence if analysis else None,
        duplicate_possible=analysis.possible_duplicate if analysis else None,
        matching_complaint_id=analysis.matching_complaint_id if analysis else None,
        similarity_score=analysis.similarity_score if analysis else None,
        recommended_department=analysis.recommended_department if analysis else None,
        **severity_details,
        severity_review_history=[
            SeverityReviewEntry(
                calculated_severity=review.calculated_severity,
                previous_severity=review.previous_severity,
                corrected_severity=review.corrected_severity,
                reason=review.reason,
                officer_id=review.officer_id,
                officer_name=review.officer.full_name,
                created_at=as_utc(review.created_at) or review.created_at,
            )
            for review in (analysis.severity_reviews if analysis else [])
        ],
    )


@router.get("/overview", response_model=DashboardResponse)
@router.get("/dashboard", response_model=DashboardResponse)
def dashboard(
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> DashboardResponse:
    rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)

    category_counts = Counter(analysis.category for _, analysis in rows if analysis)
    pending = sum(
        complaint.status.lower() in {"pending", "submitted"}
        for complaint, _ in rows
    )
    in_progress = sum(
        complaint.status.lower() in {"assigned", "in progress", "in_progress"}
        for complaint, _ in rows
    )
    resolved = sum(
        complaint.status.lower() in {"resolved", "closed", "verified"}
        for complaint, _ in rows
    )
    critical = sum(
        (effective_severity(analysis) or "").lower() == "critical"
        for _, analysis in rows
        if analysis
    )
    high_severity = sum(
        (effective_severity(analysis) or "").lower() in {"high", "critical"}
        for _, analysis in rows
        if analysis
    )
    high_priority = sum(
        analysis.priority_level.lower() in {"high", "urgent", "critical"}
        for _, analysis in rows
        if analysis
    )
    emergency = sum(
        any(term in complaint.text.lower() for term in EMERGENCY_TERMS)
        for complaint, _ in rows
    )
    pending_assignments = sum(
        complaint.assigned_department is None
        and complaint.assigned_officer_id is None
        and complaint.status.lower() not in {"resolved", "closed", "verified", "rejected"}
        for complaint, _ in rows
    )
    overdue = sum(is_complaint_overdue(complaint) for complaint, _ in rows)

    monthly_counts: Counter[str] = Counter()
    resolution_hours: list[float] = []
    recent_complaints: list[dict[str, int | str | float | bool | None]] = []
    urgent_complaints: list[dict[str, int | str | float | bool | None]] = []
    recent_activities: list[dict[str, int | str | float | bool | None]] = []

    for complaint, analysis in rows:
        if complaint.created_at:
            monthly_counts[complaint.created_at.strftime("%Y-%m")] += 1
        if (
            complaint.status.lower() in {"resolved", "closed", "verified"}
            and complaint.created_at
            and complaint.completion_date
        ):
            resolution_hours.append(
                (complaint.completion_date - complaint.created_at).total_seconds() / 3600
            )

        item = {
            "complaint_id": complaint.id,
            "title": complaint.text.strip()[:80] if complaint.text else "",
            "category": analysis.category if analysis else None,
            "status": complaint.status,
            "severity": effective_severity(analysis),
            "priority_level": analysis.priority_level if analysis else None,
            "priority_score": analysis.priority_score if analysis else None,
            "created_at": complaint.created_at.isoformat() if complaint.created_at else None,
        }
        if len(recent_complaints) < 5:
            recent_complaints.append(item)
        if (
            (analysis and analysis.priority_level.lower() in {"high", "urgent", "critical"})
            or (
                analysis
                and (effective_severity(analysis) or "").lower()
                in {"high", "critical"}
            )
            or any(term in complaint.text.lower() for term in EMERGENCY_TERMS)
        ):
            if len(urgent_complaints) < 5:
                urgent_complaints.append(item)

        activity_status = (
            "resolved"
            if complaint.status.lower() in {"resolved", "closed", "verified"}
            else "assigned"
            if complaint.assigned_department or complaint.assigned_officer_id
            else "submitted"
        )
        if len(recent_activities) < 8:
            recent_activities.append({
                "complaint_id": complaint.id,
                "activity": activity_status,
                "category": analysis.category if analysis else None,
                "status": complaint.status,
                "timestamp": complaint.created_at.isoformat() if complaint.created_at else None,
            })

    average_resolution_hours = (
        round(sum(resolution_hours) / len(resolution_hours), 2)
        if resolution_hours
        else 0.0
    )

    return DashboardResponse(
        total_complaints=len(rows),
        pending_complaints=pending,
        in_progress_complaints=in_progress,
        resolved_complaints=resolved,
        overdue_complaints=overdue,
        critical_complaints=critical,
        high_severity_complaints=high_severity,
        emergency_complaints=emergency,
        high_priority_complaints=high_priority,
        pending_assignments=pending_assignments,
        complaints_by_category=dict(sorted(category_counts.items())),
        monthly_complaints=dict(sorted(monthly_counts.items())),
        resolution_statistics={
            "resolved_count": len(resolution_hours),
            "average_hours": average_resolution_hours,
            "resolution_rate": round((resolved / len(rows) * 100), 2) if rows else 0.0,
        },
        recent_complaints=recent_complaints,
        urgent_complaints=urgent_complaints,
        recent_activities=recent_activities,
    )


@router.get("/officers", response_model=list[OfficerOption])
def list_officers(
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[OfficerOption]:
    village_ids = selected_village_ids(
        db, current_user, village_id, district, all_villages, taluka
    )
    query = select(User).where(
        User.role.in_({"village_officer", "admin"}),
        User.is_active.is_(True),
    )
    if village_ids is not None:
        if not village_ids:
            return []
        query = query.where(User.village_id.in_(village_ids))

    officers = db.scalars(query.order_by(User.full_name, User.id)).all()
    return [
        OfficerOption(
            id=officer.id,
            full_name=officer.full_name,
            village=officer.village.name if officer.village else None,
        )
        for officer in officers
    ]


@router.get("/districts", response_model=list[str])
def list_officer_districts(
    db: Session = Depends(get_db),
    _: User = Depends(require_officer),
) -> list[str]:
    from app.services.directory import list_directory_districts
    return list_directory_districts(db)


@router.get("/talukas", response_model=list[str])
def list_officer_talukas(
    district: str = Query(min_length=1),
    db: Session = Depends(get_db),
    _: User = Depends(require_officer),
) -> list[str]:
    from app.services.directory import list_directory_talukas
    return list_directory_talukas(db, district)


@router.get("/villages", response_model=list[VillageOption])
def list_villages(
    district: str | None = Query(default=None),
    taluka: str | None = Query(default=None),
    db: Session = Depends(get_db),
    _: User = Depends(require_officer),
) -> list[VillageOption]:
    from app.services.directory import list_directory_villages
    villages = list_directory_villages(db, district=district, taluka=taluka)
    return [
        VillageOption(
            id=village.id,
            name=village.name,
            district=village.district,
            taluka=village.taluka,
        )
        for village in villages
    ]


@router.post("/directory/villages", response_model=VillageOption, status_code=status.HTTP_201_CREATED)
def create_directory_village(
    payload: DirectoryVillageCreateRequest,
    current_user: User = Depends(require_officer),
    db: Session = Depends(get_db),
) -> VillageOption:
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only administrators can add administrative directory records.",
        )
    from app.services.directory import add_directory_village
    v = add_directory_village(
        db,
        name=payload.name,
        district=payload.district,
        taluka=payload.taluka,
        latitude=payload.latitude,
        longitude=payload.longitude,
        boundary_radius_km=payload.boundary_radius_km,
        state=payload.state,
    )
    return VillageOption(id=v.id, name=v.name, district=v.district, taluka=v.taluka)


@router.post("/directory/seed", status_code=status.HTTP_200_OK)
def seed_directory_endpoint(
    current_user: User = Depends(require_officer),
    db: Session = Depends(get_db),
) -> dict:
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only administrators can trigger directory seeding.",
        )
    from app.services.directory import seed_maharashtra_directory
    return seed_maharashtra_directory(db)


@router.get("/complaints", response_model=list[ComplaintSummary])
def list_complaints(
    category: str | None = Query(default=None),
    severity: str | None = Query(default=None),
    priority: str | None = Query(default=None),
    complaint_status: ComplaintStatus | None = Query(default=None, alias="status"),
    department: str | None = Query(default=None),
    start_date: str | None = Query(default=None),
    end_date: str | None = Query(default=None),
    search: str | None = Query(default=None, min_length=1),
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[ComplaintSummary]:
    rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)
    category_value = normalize_filter(category)
    severity_value = normalize_filter(severity)
    priority_value = normalize_filter(priority)
    complaint_status_value = normalize_filter(str(complaint_status) if complaint_status else None)
    department_value = normalize_filter(department)
    search_value = normalize_filter(search)

    s_dt = None
    if start_date:
        try:
            s_dt = datetime.strptime(start_date, "%Y-%m-%d").date()
        except ValueError:
            pass

    e_dt = None
    if end_date:
        try:
            e_dt = datetime.strptime(end_date, "%Y-%m-%d").date()
        except ValueError:
            pass

    filtered: list[ComplaintSummary] = []

    for complaint, analysis in rows:
        if category_value and (analysis is None or normalize_filter(analysis.category) != category_value):
            continue
        if severity_value and (
            analysis is None
            or normalize_filter(effective_severity(analysis)) != severity_value
        ):
            continue
        if priority_value and (analysis is None or normalize_filter(analysis.priority_level) != priority_value):
            continue
        if complaint_status_value and normalize_filter(complaint.status) != complaint_status_value:
            continue
        if department_value and normalize_filter(complaint.assigned_department) != department_value:
            continue
        if s_dt and complaint.created_at and complaint.created_at.date() < s_dt:
            continue
        if e_dt and complaint.created_at and complaint.created_at.date() > e_dt:
            continue
        if search_value and not search_matches(complaint, analysis, search_value):
            continue

        filtered.append(summary(complaint, analysis))

    return filtered


@router.get("/complaints/{complaint_id}", response_model=ComplaintDetail)
def get_complaint(
    complaint_id: int,
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> ComplaintDetail:
    complaint = get_complaint_in_scope(
        db,
        current_user,
        complaint_id,
        village_id=village_id,
        district=district,
        all_villages=all_villages,
        taluka=taluka,
    )
    return detail(complaint, latest_analysis(db, complaint.id))


@router.get(
    "/complaints/{complaint_id}/priority-history",
    response_model=list[PriorityHistoryEntry],
)
def get_priority_history(
    complaint_id: int,
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[PriorityHistoryEntry]:
    complaint = get_complaint_in_scope(
        db,
        current_user,
        complaint_id,
        village_id=village_id,
        district=district,
        all_villages=all_villages,
        taluka=taluka,
    )
    history = db.scalars(
        select(PriorityHistory)
        .options(selectinload(PriorityHistory.actor))
        .where(PriorityHistory.complaint_id == complaint.id)
        .order_by(desc(PriorityHistory.created_at), desc(PriorityHistory.id))
        .offset(offset)
        .limit(limit)
    ).all()
    return [
        PriorityHistoryEntry(
            previous_priority=entry.previous_priority,
            new_priority=entry.new_priority,
            previous_score=entry.previous_score,
            new_score=entry.new_score,
            reason=entry.reason,
            change_source=entry.change_source,
            actor_id=entry.actor_id,
            actor_name=entry.actor.full_name if entry.actor else None,
            created_at=as_utc(entry.created_at) or entry.created_at,
        )
        for entry in history
    ]


@router.patch("/complaints/{complaint_id}/assignment", response_model=ComplaintDetail)
def assign_complaint(
    complaint_id: int,
    payload: AssignmentRequest,
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> ComplaintDetail:
    complaint = get_complaint_in_scope(
        db,
        current_user,
        complaint_id,
        village_id=village_id,
        district=district,
        all_villages=all_villages,
        taluka=taluka,
    )

    if payload.assigned_officer_id is not None:
        officer = db.get(User, payload.assigned_officer_id)

        if officer is None or officer.role not in {"village_officer", "admin"}:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Assigned user is not an officer",
            )

        if (
            officer.role != "admin"
            and officer.village_id != complaint.village_id
        ):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Assigned officer must belong to the complaint's village",
            )

    complaint.assigned_department = payload.assigned_department
    complaint.assigned_officer_id = payload.assigned_officer_id
    complaint.assigned_at = datetime.now(UTC)
    complaint.expected_resolution_date = payload.expected_resolution_date

    if complaint.status == "Pending":
        complaint.status = "Assigned"

    assigned_officer_id = complaint.assigned_officer_id
    if assigned_officer_id is not None:
        notification_service.notify(
            db,
            user_id=assigned_officer_id,
            complaint_id=complaint.id,
            notification_type=NotificationEvent.COMPLAINT_ASSIGNED,
            message=f"Complaint #{complaint.id} was assigned to you.",
        )

    db.commit()
    db.refresh(complaint)
    return detail(complaint, latest_analysis(db, complaint.id))


@router.patch("/complaints/{complaint_id}/status", response_model=ComplaintDetail)
def update_status(
    complaint_id: int,
    payload: StatusUpdateRequest,
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> ComplaintDetail:
    complaint = get_complaint_in_scope(
        db,
        current_user,
        complaint_id,
        village_id=village_id,
        district=district,
        all_villages=all_villages,
        taluka=taluka,
    )

    # Valid status transitions
    valid_transitions = {
        "Pending": {"Pending", "Assigned", "In Progress", "Resolved", "Rejected"},
        "Assigned": {"Assigned", "In Progress", "Resolved", "Rejected", "Pending"},
        "In Progress": {"In Progress", "Resolved", "Pending", "Escalated", "Rejected"},
        "Resolved": {"Resolved", "Closed", "Reopened"},
        "Closed": {"Closed", "Reopened"},
        "Reopened": {"Reopened", "In Progress", "Assigned", "Pending", "Resolved"},
        "Escalated": {"Escalated", "In Progress", "Resolved", "Assigned"},
        "Rejected": {"Rejected", "Pending", "Reopened"},
    }
    allowed = valid_transitions.get(complaint.status, {complaint.status, "In Progress", "Resolved", "Rejected"})
    if payload.status not in allowed:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid status transition from '{complaint.status}' to '{payload.status}'.",
        )

    if payload.status == "Rejected":
        if not payload.action_notes or not payload.action_notes.strip():
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Rejection reason is required when rejecting a complaint.",
            )

    complaint.status = payload.status

    if payload.action_notes is not None:
        complaint.action_notes = payload.action_notes

    if payload.repair_evidence_url is not None:
        complaint.repair_evidence_url = payload.repair_evidence_url

    if payload.completion_date is not None:
        complaint.completion_date = payload.completion_date
    elif payload.status == "Resolved" and complaint.completion_date is None:
        complaint.completion_date = datetime.now(UTC)

    notification_recipient_ids = {
        user_id
        for user_id in (complaint.user_id, complaint.assigned_officer_id)
        if user_id is not None
    }
    for user_id in notification_recipient_ids:
        notification_service.notify(
            db,
            user_id=user_id,
            complaint_id=complaint.id,
            notification_type=NotificationEvent.STATUS_CHANGED,
            message=f"Complaint #{complaint.id} status changed to {payload.status}.",
        )

    if payload.status == "Resolved":
        verification_service.request_for_resolved_complaint(db, complaint)

    analysis = latest_analysis(db, complaint.id)
    if analysis is not None:
        recalculate_priority(
            db,
            complaint,
            analysis,
            source="automatic_recalculation",
            now=datetime.now(UTC),
        )

    db.commit()
    db.refresh(complaint)
    return detail(complaint, latest_analysis(db, complaint.id))


@router.post("/complaints/{complaint_id}/work-order", response_model=ComplaintDetail)
def process_work_order(
    complaint_id: int,
    payload: WorkOrderActionRequest,
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> ComplaintDetail:
    """Accept, reject, or reassign work orders with recorded reasons (SRS Module 4)."""
    complaint = get_complaint_in_scope(
        db,
        current_user,
        complaint_id,
        village_id=village_id,
        district=district,
        all_villages=all_villages,
        taluka=taluka,
    )

    now_iso = datetime.now(UTC).strftime("%Y-%m-%d %H:%M UTC")
    officer_name = current_user.full_name or f"Officer #{current_user.id}"

    if payload.action == "accept":
        complaint.status = "In Progress"
        entry = f"[{now_iso}] Work Order ACCEPTED by {officer_name}: {payload.reason}"
    elif payload.action == "reject":
        complaint.status = "Pending"
        entry = f"[{now_iso}] Work Order REJECTED by {officer_name}: {payload.reason}"
    elif payload.action == "reassign":
        old_dept = complaint.assigned_department or "Unassigned"
        if payload.reassigned_department:
            complaint.assigned_department = payload.reassigned_department
        if payload.reassigned_officer_id:
            complaint.assigned_officer_id = payload.reassigned_officer_id
        entry = f"[{now_iso}] Work Order REASSIGNED from '{old_dept}' to '{complaint.assigned_department}' by {officer_name}: {payload.reason}"
    else:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Invalid work order action",
        )

    if complaint.action_notes:
        complaint.action_notes = f"{complaint.action_notes}\n{entry}"
    else:
        complaint.action_notes = entry

    recipients = {u for u in (complaint.user_id, complaint.assigned_officer_id) if u}
    for uid in recipients:
        notification_service.notify(
            db,
            user_id=uid,
            complaint_id=complaint.id,
            notification_type=NotificationEvent.STATUS_CHANGED,
            message=f"Work Order update on #{complaint.id}: {payload.action.upper()} - {payload.reason}",
        )

    db.commit()
    db.refresh(complaint)
    return detail(complaint, latest_analysis(db, complaint.id))


@router.post("/complaints/{complaint_id}/ai-override", response_model=ComplaintDetail)
def override_ai_prediction(
    complaint_id: int,
    payload: AIOverrideRequest,
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> ComplaintDetail:
    """Allow officer to override and correct AI predictions (SRS Module 2)."""
    complaint = get_complaint_in_scope(
        db,
        current_user,
        complaint_id,
        village_id=village_id,
        district=district,
        all_villages=all_villages,
        taluka=taluka,
    )

    analysis = latest_analysis(db, complaint_id)
    is_new_analysis = analysis is None
    now_iso = datetime.now(UTC).strftime("%Y-%m-%d %H:%M UTC")
    officer_name = current_user.full_name or f"Officer #{current_user.id}"

    changes: list[str] = []
    if analysis is None:
        category = payload.corrected_category or "Other"
        calculated = detect_severity(
            complaint.text,
            complaint.affected_people,
            category,
        )
        analysis = AIAnalysis(
            complaint_id=complaint.id,
            category=category,
            confidence=1.0,
            severity=calculated.level,
            severity_explanation=calculated.explanation,
            **severity_persistence_fields(calculated, category),
            priority_score=50.0,
            priority_level="Medium",
            priority_explanation="Officer override assigned",
            recommended_department=CATEGORY_DEPARTMENTS.get(category, "Gram Panchayat General"),
            evidence_status="not_provided",
        )
        db.add(analysis)
        db.flush()
        changes.append(
            f"Initial Classification: Category={analysis.category}, "
            f"Calculated severity={analysis.severity}"
        )

    if payload.corrected_category and payload.corrected_category != analysis.category:
        changes.append(
            f"Category: '{analysis.category}' -> '{payload.corrected_category}'"
        )
        analysis.category = payload.corrected_category
        if payload.corrected_category in CATEGORY_DEPARTMENTS:
            analysis.recommended_department = CATEGORY_DEPARTMENTS[payload.corrected_category]

    if payload.corrected_severity:
        previous_severity = effective_severity(analysis) or analysis.severity
        changes.append(
            f"Severity: '{previous_severity}' -> '{payload.corrected_severity}'"
        )
        db.add(
            SeverityReview(
                ai_analysis_id=analysis.id,
                complaint_id=complaint.id,
                officer_id=current_user.id,
                calculated_severity=analysis.severity,
                previous_severity=previous_severity,
                corrected_severity=payload.corrected_severity,
                reason=payload.override_reason,
            )
        )

    db.flush()
    recalculate_priority(
        db,
        complaint,
        analysis,
        source="manual_action",
        actor_id=current_user.id,
        now=datetime.now(UTC),
        is_new_analysis=is_new_analysis,
    )

    log_entry = f"[{now_iso}] AI Override by {officer_name}: {', '.join(changes)}. Reason: {payload.override_reason}"
    if complaint.action_notes:
        complaint.action_notes = f"{complaint.action_notes}\n{log_entry}"
    else:
        complaint.action_notes = log_entry

    db.commit()
    db.refresh(complaint)
    return detail(complaint, latest_analysis(db, complaint.id))


@router.get("/reports/export-complaints-csv")
def export_complaints_csv(
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> Response:
    """Export complete complaint ledger as CSV (SRS Module 7)."""
    rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)
    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow([
        "Complaint ID",
        "Title / Text",
        "Status",
        "Village",
        "Category",
        "Severity",
        "Priority Level",
        "Priority Score",
        "Assigned Department",
        "Assigned Officer",
        "Created At",
        "Expected Resolution Date",
        "Is Overdue",
        "Location / Landmark",
        "Action Notes",
    ])
    for complaint, analysis in rows:
        writer.writerow([
            complaint.id,
            (complaint.text or "").replace("\n", " ").strip()[:150],
            complaint.status,
            complaint.village.name if complaint.village else "",
            analysis.category if analysis else "",
            effective_severity(analysis) or "",
            analysis.priority_level if analysis else "",
            analysis.priority_score if analysis else "",
            complaint.assigned_department or "Unassigned",
            complaint.assigned_officer.full_name if complaint.assigned_officer else "",
            complaint.created_at.isoformat() if complaint.created_at else "",
            complaint.expected_resolution_date.isoformat() if complaint.expected_resolution_date else "",
            "Yes" if is_complaint_overdue(complaint) else "No",
            complaint.exact_location or complaint.lane or "",
            (complaint.action_notes or "").replace("\n", " | ").strip()[:200],
        ])

    csv_data = output.getvalue()
    filename = f"village_complaints_{datetime.now(UTC).strftime('%Y%m%d')}.csv"
    return Response(
        content=csv_data,
        media_type="text/csv",
        headers={"Content-Disposition": f"attachment; filename={filename}"},
    )


@router.get("/reports/export-governance-csv")
def export_governance_csv(
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> Response:
    """Export Gram Panchayat governance summary KPIs as CSV (SRS Module 7)."""
    rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)
    total = len(rows)
    resolved = sum(complaint.status == "Resolved" for complaint, _ in rows)
    pending = sum(complaint.status == "Pending" for complaint, _ in rows)
    in_progress = sum(complaint.status == "In Progress" for complaint, _ in rows)
    overdue = sum(is_complaint_overdue(complaint) for complaint, _ in rows)
    critical = sum(
        effective_severity(analysis) == "Critical"
        for _, analysis in rows
        if analysis
    )
    rate = round((resolved / total) * 100, 2) if total else 0.0

    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(["Metric", "Value", "Description"])
    writer.writerow(["Total Complaints", total, "Total grievances received to date"])
    writer.writerow(["Pending Complaints", pending, "Complaints waiting for department triage"])
    writer.writerow(["In Progress", in_progress, "Complaints currently undergoing ground repair"])
    writer.writerow(["Resolved Complaints", resolved, "Total complaints marked resolved"])
    writer.writerow(["Resolution Rate (%)", f"{rate}%", "Percentage of resolved vs total complaints"])
    writer.writerow(["Overdue Breaches", overdue, "Cases exceeding citizen service charter SLA"])
    writer.writerow(["Critical Severity", critical, "Life-safety / high-impact village emergency cases"])
    writer.writerow(["Generated At", datetime.now(UTC).isoformat(), "Automated audit timestamp"])

    csv_data = output.getvalue()
    filename = f"governance_summary_{datetime.now(UTC).strftime('%Y%m%d')}.csv"
    return Response(
        content=csv_data,
        media_type="text/csv",
        headers={"Content-Disposition": f"attachment; filename={filename}"},
    )


@router.get("/insights", response_model=InsightResponse)
def insights(
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> InsightResponse:
    rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)

    status_counts = Counter(
        complaint.status for complaint, _ in rows
    )
    category_counts = Counter(
        analysis.category for _, analysis in rows if analysis and analysis.category
    )
    severity_counts = Counter(
        severity
        for _, analysis in rows
        if analysis
        for severity in [effective_severity(analysis)]
        if severity
    )
    priority_counts = Counter(
        analysis.priority_level for _, analysis in rows if analysis and analysis.priority_level
    )
    department_workload = Counter(
        complaint.assigned_department or "Unassigned"
        for complaint, _ in rows
    )

    time_counts: Counter[str] = Counter()
    for complaint, _ in rows:
        if complaint.created_at is not None:
            time_counts[complaint.created_at.date().isoformat()] += 1

    complaints_over_time = [
        {"date": date, "count": count}
        for date, count in sorted(time_counts.items())
    ]

    total = len(rows)
    resolved = sum(complaint.status == "Resolved" for complaint, _ in rows)
    resolution_rate = {
        "rate": round((resolved / total) * 100, 2) if total else 0.0,
        "resolved": resolved,
        "total": total,
        "rule": "resolved / total complaints * 100",
    }

    overdue_complaints: list[dict[str, int | str | bool | None]] = []
    for complaint, _ in rows:
        if not is_complaint_overdue(complaint):
            continue
        overdue_complaints.append(
            {
                "complaint_id": complaint.id,
                "title": complaint.text.strip()[:80] if complaint.text else "Complaint",
                "status": complaint.status,
                "days_overdue": max(
                    0,
                    (datetime.now(UTC) - as_utc(complaint.expected_resolution_date)).days
                    if complaint.expected_resolution_date is not None
                    else 0,
                ),
            }
        )

    repeated: list[dict[str, int | str | None]] = [
        {
            "complaint_id": complaint.id,
            "village_id": complaint.village_id,
            "repeated_complaints": complaint.repeated_complaints,
        }
        for complaint, _ in rows
        if complaint.repeated_complaints > 0
    ]
    repeated.sort(
        key=lambda item: int(item["repeated_complaints"]) if item["repeated_complaints"] is not None else 0,
        reverse=True,
    )

    ai_insights: list[dict[str, int | str | float | None]] = []
    for complaint, analysis in rows:
        if analysis is None:
            continue
        ai_insights.append(
            {
                "complaint_id": complaint.id,
                "category": analysis.category,
                "priority_level": analysis.priority_level,
                "severity": effective_severity(analysis),
                "confidence": round((analysis.confidence or 0.0) * 100, 1) if analysis.confidence is not None else None,
                "recommended_department": analysis.recommended_department,
            }
        )

    return InsightResponse(
        status_counts=dict(sorted(status_counts.items())),
        category_counts=dict(sorted(category_counts.items())),
        severity_counts=dict(sorted(severity_counts.items())),
        priority_counts=dict(sorted(priority_counts.items())),
        complaints_over_time=complaints_over_time,
        resolution_rate=resolution_rate,
        overdue_complaints=overdue_complaints,
        repeated_complaints=repeated,
        department_workload=dict(sorted(department_workload.items())),
        ai_insights=ai_insights,
    )


@router.get("/analytics/advanced", response_model=AdvancedAnalyticsResponse)
def advanced_analytics(
    start_date: str | None = Query(default=None),
    end_date: str | None = Query(default=None),
    category: str | None = Query(default=None),
    status: str | None = Query(default=None),
    department: str | None = Query(default=None),
    area: str | None = Query(default=None),
    interval: str = Query(default="day", pattern="^(day|week|month)$"),
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> AdvancedAnalyticsResponse:
    """Multi-dimensional Village Intelligence & Analytics (Data Science Core)."""
    all_rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)

    available_areas = sorted(list({
        (c.area or c.lane or "General Ward").strip()
        for c, _ in all_rows
        if (c.area or c.lane or "General Ward").strip()
    }))
    available_categories = sorted(list({
        a.category.strip()
        for _, a in all_rows
        if a and a.category
    }))
    available_departments = sorted(list({
        c.assigned_department.strip()
        for c, _ in all_rows
        if c.assigned_department and c.assigned_department.strip()
    }))

    cat_norm = normalize_filter(category)
    stat_norm = normalize_filter(status)
    dept_norm = normalize_filter(department)
    area_norm = normalize_filter(area)

    filtered_rows = []
    for complaint, analysis in all_rows:
        if cat_norm and (not analysis or normalize_filter(analysis.category) != cat_norm):
            continue
        if stat_norm and normalize_filter(complaint.status) != stat_norm:
            continue
        if dept_norm and normalize_filter(complaint.assigned_department) != dept_norm:
            continue
        comp_area = (complaint.area or complaint.lane or "General Ward").strip()
        if area_norm and normalize_filter(comp_area) != area_norm:
            continue

        c_date = complaint.created_at.date() if complaint.created_at else None
        if start_date:
            try:
                s_dt = datetime.strptime(start_date, "%Y-%m-%d").date()
                if c_date and c_date < s_dt:
                    continue
            except ValueError:
                pass
        if end_date:
            try:
                e_dt = datetime.strptime(end_date, "%Y-%m-%d").date()
                if c_date and c_date > e_dt:
                    continue
            except ValueError:
                pass

        filtered_rows.append((complaint, analysis))

    total_count = len(filtered_rows)
    pending_count = sum(c.status == "Pending" for c, _ in filtered_rows)
    in_progress_count = sum(c.status == "In Progress" for c, _ in filtered_rows)
    resolved_count = sum(c.status in {"Resolved", "Closed"} for c, _ in filtered_rows)
    critical_count = sum(
        effective_severity(analysis) == "Critical"
        for _, analysis in filtered_rows
        if analysis
    )
    overdue_count = sum(is_complaint_overdue(c) for c, _ in filtered_rows)
    resolution_rate = round((resolved_count / total_count * 100), 2) if total_count else 0.0

    kpi_summary = {
        "total": total_count,
        "pending": pending_count,
        "in_progress": in_progress_count,
        "resolved": resolved_count,
        "critical": critical_count,
        "overdue": overdue_count,
        "resolution_rate": resolution_rate,
    }

    category_distribution = Counter(a.category for _, a in filtered_rows if a and a.category)
    status_distribution = Counter(c.status for c, _ in filtered_rows if c.status)
    department_workload = dict(sorted(Counter(
        (c.assigned_department or "Unassigned").strip()
        for c, _ in filtered_rows
    ).items()))

    trend_counts: Counter[str] = Counter()
    for c, _ in filtered_rows:
        if c.created_at:
            if interval == "month":
                bucket = c.created_at.strftime("%Y-%m")
            elif interval == "week":
                bucket = f"{c.created_at.year}-W{c.created_at.isocalendar()[1]:02d}"
            else:
                bucket = c.created_at.strftime("%Y-%m-%d")
            trend_counts[bucket] += 1

    trend_timeline = [
        {"date": bucket, "count": count}
        for bucket, count in sorted(trend_counts.items())
    ]

    area_groups: dict[str, list[tuple[Complaint, AIAnalysis | None]]] = defaultdict(list)
    cat_groups: dict[str, list[tuple[Complaint, AIAnalysis | None]]] = defaultdict(list)
    for c, a in filtered_rows:
        a_name = (c.area or c.lane or "General Ward").strip()
        area_groups[a_name].append((c, a))
        c_name = (a.category if a and a.category else "Other").strip()
        cat_groups[c_name].append((c, a))

    sev_scores = {"Low": 1, "Medium": 2, "High": 3, "Critical": 4}
    area_bubbles: list[AreaBubblePoint] = []
    for a_name, c_list in sorted(area_groups.items()):
        cnt = len(c_list)
        p_scores = [a.priority_score for _, a in c_list if a and a.priority_score is not None]
        avg_pri = round(sum(p_scores) / len(p_scores), 1) if p_scores else 40.0
        tot_impact = sum(max(1, c.affected_people, (c.repeated_complaints or 0) * 2) for c, _ in c_list)
        s_vals = [
            sev_scores.get(severity, 2)
            for _, analysis in c_list
            if analysis
            for severity in [effective_severity(analysis)]
            if severity
        ]
        avg_sev = round(sum(s_vals) / len(s_vals), 1) if s_vals else 2.0
        dom_cat = Counter(a.category for _, a in c_list if a and a.category).most_common(1)
        dominant_category = dom_cat[0][0] if dom_cat else "General"

        area_bubbles.append(AreaBubblePoint(
            area_name=a_name,
            complaint_count=cnt,
            avg_priority_score=avg_pri,
            total_affected_or_repeated=tot_impact,
            avg_severity_score=avg_sev,
            dominant_category=dominant_category,
        ))

    category_bubbles: list[CategoryBubblePoint] = []
    for c_name, c_list in sorted(cat_groups.items()):
        cnt = len(c_list)
        unres = sum(c.status not in {"Resolved", "Closed"} for c, _ in c_list)
        s_vals = [
            sev_scores.get(severity, 2)
            for _, analysis in c_list
            if analysis
            for severity in [effective_severity(analysis)]
            if severity
        ]
        avg_sev = round(sum(s_vals) / len(s_vals), 1) if s_vals else 2.0
        p_scores = [a.priority_score for _, a in c_list if a and a.priority_score is not None]
        avg_pri = round(sum(p_scores) / len(p_scores), 1) if p_scores else 40.0
        category_bubbles.append(CategoryBubblePoint(
            category=c_name,
            total_count=cnt,
            unresolved_count=unres,
            avg_severity_score=avg_sev,
            avg_priority_score=avg_pri,
        ))

    res_hours: list[float] = []
    cat_res_times: dict[str, list[float]] = defaultdict(list)
    dept_res_times: dict[str, list[float]] = defaultdict(list)
    for c, a in filtered_rows:
        if c.status in {"Resolved", "Closed"} and c.created_at and c.completion_date:
            hours = (c.completion_date - c.created_at).total_seconds() / 3600
            if hours >= 0:
                res_hours.append(hours)
                if a and a.category:
                    cat_res_times[a.category].append(hours)
                if c.assigned_department:
                    dept_res_times[c.assigned_department].append(hours)

    histogram_bins = {
        "< 12 hrs": 0,
        "12-24 hrs": 0,
        "24-48 hrs": 0,
        "48-72 hrs": 0,
        "3-7 days": 0,
        "> 7 days": 0,
    }
    for h in res_hours:
        if h < 12:
            histogram_bins["< 12 hrs"] += 1
        elif h < 24:
            histogram_bins["12-24 hrs"] += 1
        elif h < 48:
            histogram_bins["24-48 hrs"] += 1
        elif h < 72:
            histogram_bins["48-72 hrs"] += 1
        elif h <= 168:
            histogram_bins["3-7 days"] += 1
        else:
            histogram_bins["> 7 days"] += 1

    resolution_analytics = ResolutionAnalytics(
        average_hours=round(sum(res_hours) / len(res_hours), 1) if res_hours else None,
        min_hours=round(min(res_hours), 1) if res_hours else None,
        max_hours=round(max(res_hours), 1) if res_hours else None,
        resolved_count=len(res_hours),
        histogram_bins=histogram_bins,
        by_category={k: round(sum(v) / len(v), 1) for k, v in cat_res_times.items()},
        by_department={k: round(sum(v) / len(v), 1) for k, v in dept_res_times.items()},
    )

    cluster_counts: Counter[tuple[str, str]] = Counter()
    cluster_unresolved: Counter[tuple[str, str]] = Counter()
    for c, a in filtered_rows:
        loc = (c.exact_location or c.lane or c.area or "General Area").strip()
        cat = (a.category if a and a.category else "Other").strip()
        key = (loc, cat)
        cluster_counts[key] += (1 + (c.repeated_complaints or 0))
        if c.status not in {"Resolved", "Closed"}:
            cluster_unresolved[key] += 1

    frequent_problems = [
        FrequentIssueItem(
            location=loc,
            category=cat,
            count=count,
            unresolved_count=cluster_unresolved.get((loc, cat), 0),
        )
        for (loc, cat), count in cluster_counts.most_common(10)
    ]

    heatmap_points: list[HeatmapPoint] = []
    sev_weights = {"Low": 0.3, "Medium": 0.6, "High": 0.85, "Critical": 1.0}
    for c, a in filtered_rows:
        if is_valid_coordinate(c.latitude, c.longitude):
            sev = effective_severity(a) if a else "Medium"
            w = sev_weights.get(sev, 0.5)
            heatmap_points.append(HeatmapPoint(
                complaint_id=c.id,
                latitude=float(c.latitude),
                longitude=float(c.longitude),
                weight=w,
                category=a.category if a else None,
                severity=sev,
            ))

    return AdvancedAnalyticsResponse(
        kpi_summary=kpi_summary,
        category_distribution=dict(sorted(category_distribution.items())),
        status_distribution=dict(sorted(status_distribution.items())),
        trend_timeline=trend_timeline,
        area_bubble_metrics=area_bubbles,
        category_bubble_metrics=category_bubbles,
        resolution_analytics=resolution_analytics,
        frequent_problems=frequent_problems,
        heatmap_points=heatmap_points,
        department_workload=department_workload,
        available_areas=available_areas,
        available_categories=available_categories,
        available_departments=available_departments,
    )


@router.get("/digital-twin", response_model=DigitalTwinResponse)
def digital_twin(
    category: str | None = Query(default=None),
    status: str | None = Query(default=None),
    village_id: int | None = Query(default=None, gt=0),
    district: str | None = Query(default=None, min_length=1),
    taluka: str | None = Query(default=None, min_length=1),
    all_villages: bool = Query(default=False),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> DigitalTwinResponse:
    """Village Digital Twin: GIS coordinates, boundary tracking, and 9-domain asset registry (SRS Module 6)."""
    rows = complaint_rows(db, current_user, village_id, district, all_villages, taluka)
    category_value = normalize_filter(category)
    status_value = normalize_filter(status)

    if category_value is not None:
        rows = [
            (complaint, analysis)
            for complaint, analysis in rows
            if analysis is not None and normalize_filter(analysis.category) == category_value
        ]

    if status_value is not None:
        rows = [
            (complaint, analysis)
            for complaint, analysis in rows
            if normalize_filter(complaint.status) == status_value
        ]

    village_ids = selected_village_ids(
        db, current_user, village_id, district, all_villages, taluka
    )
    if village_ids is None or len(village_ids) != 1:
        village = None
        village_data: dict[str, int | str | float | None] = {
            "id": village_ids[0] if village_ids else None,
            "name": (
                "All villages"
                if village_ids is None
                else taluka or district or "Selected area"
            ),
            "district": district,
            "taluka": taluka,
            "state": None,
            "latitude": None,
            "longitude": None,
            "boundary_radius_km": None,
            "complaint_count": len(rows),
        }
    else:
        village = db.get(Village, village_ids[0])
        village_data = {
            "id": village.id if village else None,
            "name": village.name if village else "No village assigned",
            "district": village.district if village else None,
            "taluka": village.taluka if village else None,
            "state": village.state if village else None,
            "latitude": village.latitude if village else None,
            "longitude": village.longitude if village else None,
            "boundary_radius_km": village.boundary_radius_km if village else None,
            "complaint_count": len(rows),
        }

    category_counts = Counter(
        analysis.category for _, analysis in rows if analysis and analysis.category
    )

    resource_rows: list[dict[str, int | str]] = []
    for category_name in CATEGORY_DEPARTMENTS:
        resource_name = (
            "Documents"
            if category_name == "Government Documents"
            else category_name
        )
        active_issues = category_counts.get(category_name, 0)
        resource_rows.append({
            "resource": resource_name,
            "department": CATEGORY_DEPARTMENTS[category_name],
            "active_issues": active_issues,
            "status": "Issues reported" if active_issues else "No current complaints",
        })

    # SRS Module 6: 9-Domain Village Digital Twin Asset Registry
    nine_domains_registry = [
        ("WTR-01", "Water", "Community Borewell & Overhead Tank", "Ward 2 Water Station", "Water"),
        ("RDS-01", "Roads", "Main Village Approach Road & Arterial Lanes", "Village North Highway Link", "Roads"),
        ("DOC-01", "Documents", "Seva Kendra Citizen Portal & Kiosk", "Gram Panchayat Office Bhavan", "Government Documents"),
        ("STD-01", "Study room", "Village E-Library & Solar Study Room", "Community Hall East Wing", "Education"),
        ("ELC-01", "Electricity", "100 kVA Feeder Transformer & LED Lights", "East Ward Substation", "Electricity"),
        ("CTV-01", "CCTV", "Chowk Security & Traffic Camera Array", "Central Bazaar Chowk", "Internet"),
        ("SAN-01", "Sanitation", "Solid Waste Segregation & Community Toilet Complex", "South Village Perimeter", "Sanitation"),
        ("AGR-01", "Agriculture", "Soil & Water Testing Center & Sluice Gate", "Canal Junction Gate #2", "Agriculture"),
        ("MED-01", "Medical", "Primary Health Sub-Center Dispensary", "Health Center Road", "Medical"),
    ]

    assets: list[VillageAsset] = []
    for asset_id, domain, name, location, cat_key in nine_domains_registry:
        c_count = category_counts.get(cat_key, 0)
        if domain == "Documents":
            c_count += category_counts.get("Documents", 0)
        elif domain == "Sanitation":
            c_count += category_counts.get("Drainage", 0)
        elif domain == "Electricity":
            c_count += category_counts.get("Street Light", 0)

        if c_count == 0:
            cond = 96
            asset_status = "Operational"
            notes = "Nominal operating status; routine monthly inspection verified."
        elif c_count == 1:
            cond = 74
            asset_status = "Maintenance Required"
            notes = "1 active complaint logged; field maintenance crew alerted."
        else:
            cond = max(35, 95 - (c_count * 15))
            asset_status = "Under Repair"
            notes = f"{c_count} active complaints logged; work order and repairs active."

        assets.append(VillageAsset(
            asset_id=asset_id,
            domain=domain,
            name=name,
            location=location,
            condition_index=cond,
            status=asset_status,
            active_complaints_count=c_count,
            last_inspected="October 2026",
            maintenance_notes=notes,
        ))

    map_points: list[dict[str, int | float | str | bool | None]] = []
    boundary_alerts: list[dict[str, int | float | str | bool | None]] = []

    for complaint, analysis in rows:
        complaint_village = complaint.village
        boundary_village = (
            complaint_village
            if complaint_village is not None
            else village
        )
        boundary_status = complaint_boundary_status(complaint, boundary_village)
        point = {
            "complaint_id": complaint.id,
            "village_id": complaint.village_id,
            "village": complaint_village.name if complaint_village else None,
            "lane": complaint.lane,
            "lane_number": complaint.lane_number,
            "exact_location": complaint.exact_location,
            "area": complaint.area,
            "latitude": complaint.latitude,
            "longitude": complaint.longitude,
            "status": complaint.status,
            "category": analysis.category if analysis else None,
            "priority_level": analysis.priority_level if analysis else None,
            "repeated_complaints": complaint.repeated_complaints,
            "is_valid_coordinate": boundary_status["is_valid_coordinate"],
            "is_outside_boundary": boundary_status["is_outside_boundary"],
            "distance_from_village_km": boundary_status["distance_from_village_km"],
            "boundary_radius_km": boundary_status["boundary_radius_km"],
        }
        map_points.append(point)

        if boundary_status["is_outside_boundary"]:
            boundary_alerts.append({
                "complaint_id": complaint.id,
                "village_id": complaint.village_id,
                "village": complaint_village.name if complaint_village else None,
                "status": complaint.status,
                "distance_from_village_km": boundary_status["distance_from_village_km"],
                "boundary_radius_km": boundary_status["boundary_radius_km"],
                "message": "Complaint lies outside the assigned village boundary radius.",
            })

    map_message = None
    valid_points = [point for point in map_points if point["is_valid_coordinate"]]
    if not valid_points:
        map_message = "No valid complaint coordinates are available for this village."
    elif village is not None and village.boundary_radius_km is not None:
        map_message = (
            "Map displays valid complaint coordinates; outside-boundary issues are flagged for review."
        )

    return DigitalTwinResponse(
        village=village_data,
        resources=resource_rows,
        assets=assets,
        map_points=map_points,
        boundary_alerts=boundary_alerts,
        map_message=map_message,
    )


@router.get("/complaints/{complaint_id}/evidence/{filename}")
def get_officer_complaint_evidence_file(
    complaint_id: int,
    filename: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> FileResponse:
    complaint = get_complaint_in_scope(db, current_user, complaint_id)
    safe_name = Path(filename).name

    valid_names = set()
    if complaint.evidence_url:
        for part in complaint.evidence_url.split(","):
            valid_names.add(Path(part.strip()).name.lower())
    if complaint.repair_evidence_url:
        for part in complaint.repair_evidence_url.split(","):
            valid_names.add(Path(part.strip()).name.lower())

    if safe_name.lower() not in valid_names:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Evidence file not found for this complaint",
        )
    file_path = UPLOAD_DIR / safe_name
    if not file_path.is_file():
        # Case-insensitive filesystem fallback
        matched = next((f for f in UPLOAD_DIR.glob("*") if f.name.lower() == safe_name.lower()), None)
        if matched and matched.is_file():
            file_path = matched
        else:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Evidence file not found on disk",
            )
    content_type, _ = mimetypes.guess_type(str(file_path))
    return FileResponse(
        path=file_path,
        media_type=content_type or "application/octet-stream",
        headers={"Content-Disposition": "inline"},
    )


class AnnouncementCreateRequest(BaseModel):
    title: str = Field(min_length=3, max_length=200)
    content: str = Field(min_length=5, max_length=5000)
    category: str = Field(default="General", max_length=50)
    priority: str = Field(default="Normal", max_length=20)
    village_id: int | None = None


@router.get("/announcements")
def list_officer_announcements(
    village_id: int | None = Query(default=None, gt=0),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    query = select(Announcement).where(Announcement.is_active.is_(True))
    if village_id:
        query = query.where(or_(Announcement.village_id == village_id, Announcement.village_id.is_(None)))
    elif current_user.village_id:
        query = query.where(or_(Announcement.village_id == current_user.village_id, Announcement.village_id.is_(None)))
    announcements = db.scalars(query.order_by(desc(Announcement.created_at)).limit(50)).all()
    return [
        {
            "id": a.id,
            "title": a.title,
            "content": a.content,
            "category": a.category,
            "priority": a.priority,
            "village_id": a.village_id,
            "created_at": a.created_at.isoformat() if a.created_at else None,
            "is_active": a.is_active,
        }
        for a in announcements
    ]


@router.post("/announcements", status_code=status.HTTP_201_CREATED)
def create_officer_announcement(
    payload: AnnouncementCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    v_id = payload.village_id or current_user.village_id
    ann = Announcement(
        title=payload.title,
        content=payload.content,
        category=payload.category,
        priority=payload.priority,
        village_id=v_id,
        created_by_officer_id=current_user.id,
        is_active=True,
    )
    db.add(ann)
    db.commit()
    db.refresh(ann)
    return {
        "id": ann.id,
        "title": ann.title,
        "content": ann.content,
        "category": ann.category,
        "priority": ann.priority,
        "village_id": ann.village_id,
        "created_at": ann.created_at.isoformat() if ann.created_at else None,
        "is_active": ann.is_active,
    }


class FeedbackActionRequest(BaseModel):
    action_note: str = Field(min_length=2, max_length=500)
    status: str = Field(default="Reviewed")


@router.get("/feedback")
def get_officer_feedback(
    type_filter: str | None = Query(None, alias="type"),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """Retrieves citizen feedback, service ratings, and village improvement suggestions."""
    import json
    from app.models.administration import AuditLog

    v_ids = selected_village_ids(db, current_user, None, None, False, None)
    query = (
        select(AuditLog)
        .where(AuditLog.resource_type == "Feedback")
        .order_by(desc(AuditLog.created_at))
    )
    if v_ids and current_user.role != "admin":
        query = query.where(AuditLog.village_id.in_(v_ids))

    logs = db.scalars(query).all()
    results = []
    for log in logs:
        data: dict[str, Any] = {}
        if log.details_json:
            try:
                data = json.loads(log.details_json)
            except Exception:
                data = {}

        fb_type = data.get("feedback_type", "suggestion")
        if type_filter and fb_type != type_filter:
            continue

        action_data: dict[str, Any] = {}
        if log.after_state_json:
            try:
                action_data = json.loads(log.after_state_json)
            except Exception:
                action_data = {}

        results.append({
            "id": log.id,
            "actor_id": log.actor_id,
            "citizen_name": log.actor_name or "Anonymous Citizen",
            "action": log.action,
            "feedback_type": fb_type,
            "rating": data.get("rating", 5),
            "comment": data.get("comment", ""),
            "complaint_id": data.get("complaint_id"),
            "service_id": data.get("service_id"),
            "village_id": log.village_id,
            "status": action_data.get("status", "Pending"),
            "officer_note": action_data.get("action_note", ""),
            "reviewed_by": action_data.get("reviewed_by", ""),
            "created_at": log.created_at.strftime("%d/%m/%Y %H:%M") if log.created_at else "-",
        })
    return results


@router.post("/feedback/{feedback_id}/action")
def take_feedback_action(
    feedback_id: int,
    payload: FeedbackActionRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Records officer review and resolution action on citizen feedback."""
    import json
    from app.models.administration import AuditLog

    log = db.get(AuditLog, feedback_id)
    if not log or log.resource_type != "Feedback":
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Feedback entry not found")

    if current_user.village_id and log.village_id and log.village_id != current_user.village_id and current_user.role != "admin":
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot review feedback from other village")

    action_record = {
        "status": payload.status,
        "action_note": payload.action_note.strip(),
        "reviewed_by": current_user.full_name,
        "reviewed_at": datetime.now(UTC).isoformat(),
    }
    log.after_state_json = json.dumps(action_record, ensure_ascii=False)
    db.commit()
    return {"status": "success", "feedback_id": feedback_id, "action": action_record}


@router.get("/citizens")
def get_village_citizens(
    search: str | None = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """Retrieves registered village citizens with their complaint and document application counts."""
    from sqlalchemy import func
    from app.models.document_application import DocumentApplication

    v_ids = selected_village_ids(db, current_user, None, None, False, None)
    query = select(User).where(User.role == "villager")
    if v_ids and current_user.role != "admin":
        query = query.where(User.village_id.in_(v_ids))

    if search:
        search_term = f"%{search.strip()}%"
        query = query.where(
            or_(
                User.full_name.ilike(search_term),
                User.phone_number.ilike(search_term),
                User.email.ilike(search_term),
            )
        )

    users = db.scalars(query.order_by(desc(User.created_at))).all()

    # Pre-aggregate complaint counts
    complaint_counts = dict(
        db.execute(
            select(Complaint.user_id, func.count(Complaint.id))
            .group_by(Complaint.user_id)
        ).all()
    )

    # Pre-aggregate application counts
    app_counts = dict(
        db.execute(
            select(DocumentApplication.user_id, func.count(DocumentApplication.id))
            .group_by(DocumentApplication.user_id)
        ).all()
    )

    # Village lookup
    villages = {v.id: v.name for v in db.scalars(select(Village)).all()}

    results = []
    for u in users:
        results.append({
            "id": u.id,
            "full_name": u.full_name,
            "phone_number": u.phone_number or "-",
            "email": u.email or "-",
            "village_id": u.village_id,
            "village_name": villages.get(u.village_id, "Gram Panchayat"),
            "is_active": u.is_active,
            "complaints_count": complaint_counts.get(u.id, 0),
            "applications_count": app_counts.get(u.id, 0),
            "created_at": u.created_at.strftime("%d/%m/%Y") if u.created_at else "-",
        })
    return results


# ============================================================================
# Phase 5 & 6 Submodules: Services Config, Property, Plans, Profile, Schemes
# ============================================================================

class ServiceConfigUpdateRequest(BaseModel):
    service_id: str = Field(min_length=1, max_length=100)
    is_available: bool = True
    local_instructions: str = ""
    office_contact: str = ""
    rts_days: str = "३ ते ५ कामाचे दिवस"


@router.get("/services-config")
def get_officer_services_config(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """Returns services configuration for the officer's village, including availability, contact, and RTS turnaround days."""
    village_id = current_user.village_id
    default_catalog = [
        {"service_id": "birth_cert", "title": "जन्म प्रमाणपत्र (Birth Certificate)", "category": "certificates", "authority": "ग्रामसेवक तथा निबंधक", "default_rts": "३ ते ५ दिवस"},
        {"service_id": "death_cert", "title": "मृत्यू प्रमाणपत्र (Death Certificate)", "category": "certificates", "authority": "ग्रामसेवक तथा निबंधक", "default_rts": "३ ते ५ दिवस"},
        {"service_id": "residence_cert", "title": "रहिवासी दाखला (Residence Certificate)", "category": "certificates", "authority": "ग्रामसेवक / ग्रामविकास अधिकारी", "default_rts": "२ ते ३ दिवस"},
        {"service_id": "marriage_cert", "title": "विवाह नोंदणी प्रमाणपत्र (Marriage Certificate)", "category": "certificates", "authority": "विवाह निबंधक", "default_rts": "५ ते ७ दिवस"},
        {"service_id": "family_cert", "title": "कुटुंब नोंद उतारा (Family Certificate)", "category": "certificates", "authority": "ग्रामसेवक", "default_rts": "२ ते ३ दिवस"},
        {"service_id": "noc_cert", "title": "ना-हरकत प्रमाणपत्र (NOC)", "category": "certificates", "authority": "ग्रामपंचायत कार्यालय", "default_rts": "५ ते ७ दिवस"},
        {"service_id": "house_tax_cert", "title": "घरपट्टी कर भरणा दाखला (House Tax Payment)", "category": "property", "authority": "ग्रामपंचायत (वसुली विभाग)", "default_rts": "१ ते २ दिवस"},
        {"service_id": "property_tax_receipt", "title": "मालमत्ता कर पावती (Property Tax Receipt)", "category": "property", "authority": "ग्रामपंचायत (वसुली विभाग)", "default_rts": "तत्काळ / १ दिवस"},
        {"service_id": "form_8_extract", "title": "नमुना ८ आकारणी नोंद उतारा (Form 8 Property Assessment)", "category": "property", "authority": "ग्रामसेवक / ग्रामविकास अधिकारी", "default_rts": "३ ते ५ दिवस"},
    ]
    configs = {}
    if village_id:
        rows = db.scalars(select(VillageServiceConfig).where(VillageServiceConfig.village_id == village_id)).all()
        for r in rows:
            configs[r.service_id] = r

    result = []
    for item in default_catalog:
        sid = item["service_id"]
        cfg = configs.get(sid)
        result.append({
            "service_id": sid,
            "title": item["title"],
            "category": item["category"],
            "authority": item["authority"],
            "is_available": cfg.is_available if cfg else True,
            "local_instructions": cfg.local_instructions if cfg else "",
            "office_contact": cfg.office_contact if cfg else "",
            "rts_days": cfg.rts_days if cfg else item["default_rts"],
            "updated_at": cfg.updated_at.isoformat() if (cfg and cfg.updated_at) else None,
        })
    return result


@router.post("/services-config")
def update_officer_service_config(
    payload: ServiceConfigUpdateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Updates or sets service availability, local instructions, contact, and RTS days for the village."""
    village_id = current_user.village_id
    v_id = village_id or 1
    existing = db.scalar(
        select(VillageServiceConfig).where(
            VillageServiceConfig.village_id == v_id,
            VillageServiceConfig.service_id == payload.service_id.strip(),
        )
    )
    if existing:
        existing.is_available = payload.is_available
        existing.local_instructions = payload.local_instructions.strip()
        existing.office_contact = payload.office_contact.strip()
        existing.rts_days = payload.rts_days.strip()
        existing.updated_by_officer_id = current_user.id
        existing.updated_at = datetime.now(UTC)
        db.commit()
        db.refresh(existing)
        return {"status": "updated", "service_id": existing.service_id, "is_available": existing.is_available}
    else:
        new_cfg = VillageServiceConfig(
            village_id=v_id,
            service_id=payload.service_id.strip(),
            is_available=payload.is_available,
            local_instructions=payload.local_instructions.strip(),
            office_contact=payload.office_contact.strip(),
            rts_days=payload.rts_days.strip(),
            updated_by_officer_id=current_user.id,
        )
        db.add(new_cfg)
        db.commit()
        db.refresh(new_cfg)
        return {"status": "created", "service_id": new_cfg.service_id, "is_available": new_cfg.is_available}


class PropertyRecordCreateRequest(BaseModel):
    record_type: str = Field(min_length=1, max_length=50)
    property_number: str = Field(min_length=1, max_length=50)
    owner_name: str = Field(min_length=1, max_length=150)
    assessment_amount: float = 0.0
    tax_status: str = Field(default="Paid", max_length=30)
    notes: str = ""


@router.get("/property-records")
def get_officer_property_records(
    record_type: str | None = Query(None),
    search: str | None = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """Retrieves Gram Panchayat Form 8 and property tax assessment records."""
    v_ids = selected_village_ids(db, current_user, None, None, False, None)
    query = select(VillagePropertyRecord)
    if v_ids and current_user.role != "admin":
        query = query.where(VillagePropertyRecord.village_id.in_(v_ids))

    if record_type and record_type != "All":
        query = query.where(VillagePropertyRecord.record_type == record_type.strip())

    if search and search.strip():
        term = f"%{search.strip()}%"
        query = query.where(
            or_(
                VillagePropertyRecord.property_number.ilike(term),
                VillagePropertyRecord.owner_name.ilike(term),
            )
        )

    records = db.scalars(query.order_by(desc(VillagePropertyRecord.created_at))).all()
    return [
        {
            "id": r.id,
            "record_type": r.record_type,
            "property_number": r.property_number,
            "owner_name": r.owner_name,
            "assessment_amount": r.assessment_amount,
            "tax_status": r.tax_status,
            "notes": r.notes,
            "created_at": r.created_at.strftime("%d/%m/%Y") if r.created_at else "-",
            "village_id": r.village_id,
        }
        for r in records
    ]


@router.post("/property-records", status_code=status.HTTP_201_CREATED)
def create_officer_property_record(
    payload: PropertyRecordCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Adds a new property assessment / Form 8 record for the officer's village."""
    v_id = current_user.village_id or 1
    record = VillagePropertyRecord(
        village_id=v_id,
        record_type=payload.record_type.strip(),
        property_number=payload.property_number.strip(),
        owner_name=payload.owner_name.strip(),
        assessment_amount=payload.assessment_amount,
        tax_status=payload.tax_status.strip(),
        notes=payload.notes.strip(),
        created_by_officer_id=current_user.id,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    return {
        "id": record.id,
        "record_type": record.record_type,
        "property_number": record.property_number,
        "owner_name": record.owner_name,
        "assessment_amount": record.assessment_amount,
        "tax_status": record.tax_status,
        "notes": record.notes,
        "village_id": record.village_id,
    }


class DevelopmentPlanCreateRequest(BaseModel):
    category: str = Field(min_length=1, max_length=50)
    title: str = Field(min_length=1, max_length=255)
    financial_year: str = Field(default="२०२४-२५", max_length=50)
    allocated_amount: float = 0.0
    spent_amount: float = 0.0
    description: str = ""
    status: str = Field(default="Approved", max_length=50)
    official_reference: str = Field(default="eGramSwaraj / Gram Panchayat", max_length=200)
    is_published: bool = True


@router.get("/development-info")
def get_officer_development_plans(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """Retrieves village GPDP, budget, and development expenditure records."""
    v_ids = selected_village_ids(db, current_user, None, None, False, None)
    query = select(VillageDevelopmentPlan)
    if v_ids and current_user.role != "admin":
        query = query.where(VillageDevelopmentPlan.village_id.in_(v_ids))

    plans = db.scalars(query.order_by(desc(VillageDevelopmentPlan.created_at))).all()
    if not plans:
        default_items = [
            {
                "id": 1,
                "category": "GPDP (ग्रामविकास आराखडा)",
                "title": "वार्षिक ग्रामपंचायत विकास आराखडा (GPDP २०२४-२५)",
                "financial_year": "२०२४-२५",
                "allocated_amount": 2500000.0,
                "spent_amount": 1850000.0,
                "description": "रस्ते काँक्रीटीकरण, सौर पथदिवे व जलजीवन मिशन नळजोडणी कामे",
                "status": "In Progress",
                "official_reference": "GPDP/2024/RES-14",
                "is_published": True,
                "created_at": "०१/०४/२०२४",
            },
            {
                "id": 2,
                "category": "Annual Budget (अंदाजपत्रक)",
                "title": "ग्रामपंचायत वार्षिक अंदाजपत्रक २०२४-२५",
                "financial_year": "२०२४-२५",
                "allocated_amount": 3200000.0,
                "spent_amount": 2100000.0,
                "description": "१५ वा वित्त आयोग, स्वनिधी व राज्य शासन अनुदान वाटप",
                "status": "Approved",
                "official_reference": "BUDGET/2024-25/01",
                "is_published": True,
                "created_at": "१५/०३/२०२४",
            },
            {
                "id": 3,
                "category": "Income & Expenditure (जमा-खर्च)",
                "title": "मासिक जमा-खर्च विवरण (सप्टेंबर २०२४)",
                "financial_year": "२०२४-२५",
                "allocated_amount": 450000.0,
                "spent_amount": 380000.0,
                "description": "पाणीपुरवठा वीजबिल, स्वच्छता कामगार मानधन व कार्यालयीन खर्च",
                "status": "Approved",
                "official_reference": "EXP/2024/SEP",
                "is_published": True,
                "created_at": "०५/१०/२०२४",
            },
            {
                "id": 4,
                "category": "Infrastructure (पायाभूत सुविधा)",
                "title": "प्राथमिक शाळा डिजिटल वर्गखोली व संरक्षक भिंत",
                "financial_year": "२०२४-२५",
                "allocated_amount": 800000.0,
                "spent_amount": 750000.0,
                "description": "जिल्हा परिषद प्राथमिक शाळा भौतिक सुविधा बळकटीकरण",
                "status": "Completed",
                "official_reference": "ZPP/SCH/2024/09",
                "is_published": True,
                "created_at": "२०/०१/२०२४",
            },
        ]
        return default_items

    return [
        {
            "id": p.id,
            "category": p.category,
            "title": p.title,
            "financial_year": p.financial_year,
            "allocated_amount": p.allocated_amount,
            "spent_amount": p.spent_amount,
            "description": p.description,
            "status": p.status,
            "official_reference": p.official_reference,
            "is_published": p.is_published,
            "created_at": p.created_at.strftime("%d/%m/%Y") if p.created_at else "-",
        }
        for p in plans
    ]


@router.post("/development-info", status_code=status.HTTP_201_CREATED)
def create_officer_development_plan(
    payload: DevelopmentPlanCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Records a new village development plan or expenditure."""
    v_id = current_user.village_id or 1
    plan = VillageDevelopmentPlan(
        village_id=v_id,
        category=payload.category.strip(),
        title=payload.title.strip(),
        financial_year=payload.financial_year.strip(),
        allocated_amount=payload.allocated_amount,
        spent_amount=payload.spent_amount,
        description=payload.description.strip(),
        status=payload.status.strip(),
        official_reference=payload.official_reference.strip(),
        is_published=payload.is_published,
        created_by_officer_id=current_user.id,
    )
    db.add(plan)
    db.commit()
    db.refresh(plan)
    return {
        "id": plan.id,
        "category": plan.category,
        "title": plan.title,
        "financial_year": plan.financial_year,
        "allocated_amount": plan.allocated_amount,
        "spent_amount": plan.spent_amount,
        "description": plan.description,
        "status": plan.status,
    }


class VillageProfileUpdateRequest(BaseModel):
    population: str = Field(min_length=1, max_length=50)
    households: str = Field(min_length=1, max_length=50)
    farmers_count: str = Field(min_length=1, max_length=50)
    schools_count: str = Field(min_length=1, max_length=100)
    anganwadi_count: str = Field(min_length=1, max_length=100)
    drinking_water: str = Field(min_length=1, max_length=200)
    road_condition: str = Field(min_length=1, max_length=200)
    sanitation_status: str = Field(min_length=1, max_length=200)
    electricity: str = Field(min_length=1, max_length=200)
    development_projects: str = Field(min_length=1, max_length=255)
    source: str = Field(min_length=1, max_length=200)


@router.get("/village-profile")
def get_officer_village_profile(
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Retrieves current village demographics and infrastructure profile."""
    v_id = current_user.village_id or 1
    village = db.get(Village, v_id)
    profile_update = db.scalar(
        select(VillageProfileUpdate).where(VillageProfileUpdate.village_id == v_id)
    )

    if profile_update:
        return {
            "population": profile_update.population,
            "households": profile_update.households,
            "farmers_count": profile_update.farmers_count,
            "schools_count": profile_update.schools_count,
            "anganwadi_count": profile_update.anganwadi_count,
            "drinking_water": profile_update.drinking_water,
            "road_condition": profile_update.road_condition,
            "sanitation_status": profile_update.sanitation_status,
            "electricity": profile_update.electricity,
            "development_projects": profile_update.development_projects,
            "source": profile_update.source,
            "village_name": village.name if village else "ग्रामपंचायत",
            "district": village.district if village else "पुणे",
            "taluka": village.taluka if village else "हवेली",
        }

    return {
        "population": "३,४५०",
        "households": "६८०",
        "farmers_count": "४२०",
        "schools_count": "२ (प्राथमिक व माध्यमिक)",
        "anganwadi_count": "३ केंद्र",
        "drinking_water": "जल जीवन मिशन अंतर्गत नळ पाणीपुरवठा योजना कार्यान्वित",
        "road_condition": "८०% डांबरी व सिमेंट काँक्रीट रस्ते पूर्ण",
        "sanitation_status": "१००% हागणदारीमुक्त (ODF Plus), भूमिगत गटार योजना सुरू",
        "electricity": "२४ तास घरगुती वीज व कृषी पंपांना सौर ऊर्जा जोडणी",
        "development_projects": "ग्रामपंचायत डिजिटल सेवा केंद्र, स्मशानभूमी सुशोभीकरण, जलसंधारण बंधारे",
        "source": "ग्रामपंचायत कार्यालयीन सर्वेक्षण २०२४-२५",
        "village_name": village.name if village else "ग्रामपंचायत",
        "district": village.district if village else "पुणे",
        "taluka": village.taluka if village else "हवेली",
    }


@router.put("/village-profile")
def update_officer_village_profile(
    payload: VillageProfileUpdateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Updates village profile demographics and public facilities information."""
    v_id = current_user.village_id or 1
    existing = db.scalar(
        select(VillageProfileUpdate).where(VillageProfileUpdate.village_id == v_id)
    )

    if existing:
        existing.population = payload.population.strip()
        existing.households = payload.households.strip()
        existing.farmers_count = payload.farmers_count.strip()
        existing.schools_count = payload.schools_count.strip()
        existing.anganwadi_count = payload.anganwadi_count.strip()
        existing.drinking_water = payload.drinking_water.strip()
        existing.road_condition = payload.road_condition.strip()
        existing.sanitation_status = payload.sanitation_status.strip()
        existing.electricity = payload.electricity.strip()
        existing.development_projects = payload.development_projects.strip()
        existing.source = payload.source.strip()
        existing.updated_by_officer_id = current_user.id
        existing.updated_at = datetime.now(UTC)
        db.commit()
        db.refresh(existing)
        return {"status": "updated", "village_id": v_id}
    else:
        new_prof = VillageProfileUpdate(
            village_id=v_id,
            population=payload.population.strip(),
            households=payload.households.strip(),
            farmers_count=payload.farmers_count.strip(),
            schools_count=payload.schools_count.strip(),
            anganwadi_count=payload.anganwadi_count.strip(),
            drinking_water=payload.drinking_water.strip(),
            road_condition=payload.road_condition.strip(),
            sanitation_status=payload.sanitation_status.strip(),
            electricity=payload.electricity.strip(),
            development_projects=payload.development_projects.strip(),
            source=payload.source.strip(),
            updated_by_officer_id=current_user.id,
        )
        db.add(new_prof)
        db.commit()
        db.refresh(new_prof)
        return {"status": "created", "village_id": v_id}


class BeneficiaryCreateRequest(BaseModel):
    scheme_id: str = Field(min_length=1, max_length=50)
    beneficiary_name: str = Field(min_length=1, max_length=150)
    masked_aadhaar: str = Field(min_length=4, max_length=20)
    masked_phone: str = Field(min_length=4, max_length=20)
    sanction_year: str = Field(default="२०२४-२५", max_length=50)
    benefit_details: str = Field(min_length=1, max_length=200)
    status: str = Field(default="Sanctioned", max_length=50)


@router.get("/schemes")
def get_officer_schemes() -> list[dict[str, Any]]:
    """Returns official government welfare schemes list for officer management."""
    return [
        {
            "id": "pmayg",
            "name": "प्रधानमंत्री आवास योजना (ग्रामीण)",
            "desc": "बेघर व कच्च्या घरातील कुटुंबांना पक्के घर (₹१,२०,०००)",
            "category": "Housing",
        },
        {
            "id": "ramai_awas",
            "name": "रमाई आवास योजना",
            "desc": "अनुसूचित जाती व नवबौद्ध घटकांसाठी घरकुल योजना (₹१,३०,०००)",
            "category": "Housing",
        },
        {
            "id": "shabari_awas",
            "name": "शबरी आदिवासी घरकुल योजना",
            "desc": "अनुसूचित जमाती (ST) कुटुंबांसाठी गृहनिर्माण योजना",
            "category": "Housing",
        },
        {
            "id": "sbm_toilet",
            "name": "स्वच्छ भारत मिशन (ग्रामीण) शौचालय अनुदान",
            "desc": "वैयक्तिक घरगुती शौचालय बांधकामासाठी ₹१२,००० अनुदान",
            "category": "Sanitation",
        },
        {
            "id": "jal_jeevan",
            "name": "जल जीवन मिशन (हर घर नल से जल)",
            "desc": "प्रत्येक ग्रामीण कुटुंबाला दरडोई ५५ लिटर गुणवत्तापूर्ण पाणी",
            "category": "Water",
        },
        {
            "id": "pm_kisan",
            "name": "पीएम किसान सन्मान निधी व नमो शेतकरी योजना",
            "desc": "पात्र शेतकरी कुटुंबांना वार्षिक ₹१२,००० थेट बँक खात्यात",
            "category": "Agriculture",
        },
    ]


@router.get("/beneficiaries")
def get_officer_beneficiaries(
    scheme_id: str | None = Query(None),
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> list[dict[str, Any]]:
    """Retrieves welfare scheme beneficiaries for the officer's village."""
    v_ids = selected_village_ids(db, current_user, None, None, False, None)
    query = select(VillageBeneficiary)
    if v_ids and current_user.role != "admin":
        query = query.where(VillageBeneficiary.village_id.in_(v_ids))

    if scheme_id and scheme_id != "All":
        query = query.where(VillageBeneficiary.scheme_id == scheme_id.strip())

    beneficiaries = db.scalars(query.order_by(desc(VillageBeneficiary.created_at))).all()
    if not beneficiaries:
        default_bens = [
            {
                "id": 1,
                "scheme_id": "pmayg",
                "beneficiary_name": "तुकाराम किसन पाटील",
                "masked_aadhaar": "XXXX-XXXX-४५८९",
                "masked_phone": "९८XXXX५६७०",
                "sanction_year": "२०२३-२४",
                "benefit_details": "घरकुल अनुदान ₹१,२०,००० (हप्ता १ व २ पूर्ण)",
                "status": "In Progress",
            },
            {
                "id": 2,
                "scheme_id": "sbm_toilet",
                "beneficiary_name": "सुनीता रमेश शिंदे",
                "masked_aadhaar": "XXXX-XXXX-७८२१",
                "masked_phone": "९७XXXX१२३४",
                "sanction_year": "२०२४-२५",
                "benefit_details": "शौचालय बांधकाम अनुदान ₹१२,००० जमा",
                "status": "Completed",
            },
            {
                "id": 3,
                "scheme_id": "ramai_awas",
                "beneficiary_name": "प्रकाश विष्णू गायकवाड",
                "masked_aadhaar": "XXXX-XXXX-१२०९",
                "masked_phone": "९१XXXX८९०१",
                "sanction_year": "२०२४-२५",
                "benefit_details": "रमाई घरकुल मंजुरी पत्र निर्गमित",
                "status": "Sanctioned",
            },
            {
                "id": 4,
                "scheme_id": "jal_jeevan",
                "beneficiary_name": "विठ्ठल सखाराम कदम",
                "masked_aadhaar": "XXXX-XXXX-९०४३",
                "masked_phone": "९०XXXX४३२१",
                "sanction_year": "२०२३-२४",
                "benefit_details": "वैयक्तिक नळ जोडणी व मीटर वाटप पूर्ण",
                "status": "Completed",
            },
        ]
        if scheme_id and scheme_id != "All":
            return [b for b in default_bens if b["scheme_id"] == scheme_id]
        return default_bens

    return [
        {
            "id": b.id,
            "scheme_id": b.scheme_id,
            "beneficiary_name": b.beneficiary_name,
            "masked_aadhaar": b.masked_aadhaar,
            "masked_phone": b.masked_phone,
            "sanction_year": b.sanction_year,
            "benefit_details": b.benefit_details,
            "status": b.status,
            "created_at": b.created_at.strftime("%d/%m/%Y") if b.created_at else "-",
        }
        for b in beneficiaries
    ]


@router.post("/beneficiaries", status_code=status.HTTP_201_CREATED)
def create_officer_beneficiary(
    payload: BeneficiaryCreateRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_officer),
) -> dict[str, Any]:
    """Registers a sanctioned scheme beneficiary in the village ledger."""
    v_id = current_user.village_id or 1
    ben = VillageBeneficiary(
        village_id=v_id,
        scheme_id=payload.scheme_id.strip(),
        beneficiary_name=payload.beneficiary_name.strip(),
        masked_aadhaar=payload.masked_aadhaar.strip(),
        masked_phone=payload.masked_phone.strip(),
        sanction_year=payload.sanction_year.strip(),
        benefit_details=payload.benefit_details.strip(),
        status=payload.status.strip(),
        added_by_officer_id=current_user.id,
    )
    db.add(ben)
    db.commit()
    db.refresh(ben)
    return {
        "id": ben.id,
        "scheme_id": ben.scheme_id,
        "beneficiary_name": ben.beneficiary_name,
        "status": ben.status,
    }
