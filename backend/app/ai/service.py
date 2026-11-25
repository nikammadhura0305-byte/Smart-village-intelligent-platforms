from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
import math

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.ai.classifier import ComplaintClassifier
from app.ai.departments import recommend_department
from app.ai.duplicate import find_duplicate
from app.ai.evidence import EvidenceAnalysisService
from app.ai.priority import calculate_priority, priority_persistence_fields
from app.ai.severity import (
    detect_severity,
    severity_persistence_fields,
)
from app.models import AIAnalysis, Complaint
from app.services.priority import recalculate_priority


@dataclass(frozen=True)
class AnalysisOutcome:
    analysis: AIAnalysis
    model_status: str


def _submission_time_from_age(now: datetime, age_hours: object) -> datetime | None:
    if isinstance(age_hours, bool) or not isinstance(age_hours, (int, float)):
        return None
    try:
        normalized_age = float(age_hours)
    except OverflowError:
        return None
    if not math.isfinite(normalized_age) or normalized_age < 0:
        return None
    try:
        return now - timedelta(hours=normalized_age)
    except OverflowError:
        return None


class ComplaintAnalysisService:
    def __init__(self, classifier: ComplaintClassifier | None = None) -> None:
        self.classifier = classifier or ComplaintClassifier()
        self.evidence = EvidenceAnalysisService()

    def analyze(
        self,
        db: Session,
        text: str,
        language: str,
        complaint_id: int | None = None,
        affected_people: int | None = None,
        complaint_age_hours: float | None = None,
        evidence_media_type: str | None = None,
        evidence_size_bytes: int | None = None,
    ) -> AnalysisOutcome:
        category, confidence, model_status = self.classifier.predict(text, language)
        severity = detect_severity(text, affected_people, category)
        complaint = db.get(Complaint, complaint_id) if complaint_id is not None else None
        calculated_at = datetime.now(UTC)
        submitted_at = (
            complaint.created_at
            if complaint is not None
            else _submission_time_from_age(calculated_at, complaint_age_hours)
        )
        priority = calculate_priority(
            severity=severity.level,
            text=text,
            affected_people=affected_people,
            submitted_at=submitted_at,
            now=calculated_at,
        )

        existing_query = select(Complaint.id, Complaint.text)
        if complaint_id is not None:
            existing_query = existing_query.where(Complaint.id != complaint_id)
        existing = [(int(row.id), row.text) for row in db.execute(existing_query).all()]
        duplicate = find_duplicate(text, existing)
        evidence = self.evidence.analyze(evidence_media_type, evidence_size_bytes)

        analysis = AIAnalysis(
            complaint_id=complaint_id,
            category=category,
            confidence=confidence,
            severity=severity.level,
            severity_explanation=severity.explanation,
            **severity_persistence_fields(severity, category),
            priority_score=priority.score,
            priority_level=priority.level,
            priority_explanation=priority.explanation,
            **priority_persistence_fields(priority, calculated_at),
            possible_duplicate=duplicate.possible_duplicate,
            matching_complaint_id=duplicate.matching_complaint_id,
            similarity_score=duplicate.similarity_score,
            recommended_department=recommend_department(category),
            evidence_status=evidence.status,
            analysis_timestamp=datetime.now(UTC),
        )
        db.add(analysis)
        db.flush()
        if complaint is not None:
            recalculate_priority(
                db,
                complaint,
                analysis,
                source="automatic_recalculation",
                now=calculated_at,
                is_new_analysis=True,
                priority_result=priority,
            )
        db.commit()
        db.refresh(analysis)
        return AnalysisOutcome(analysis=analysis, model_status=model_status)
