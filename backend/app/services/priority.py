import hashlib
import json
import logging
from datetime import UTC, datetime

from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from app.ai.priority import (
    PriorityResult,
    calculate_priority,
    priority_persistence_fields,
)
from app.core.config import get_settings
from app.db.session import SessionLocal
from app.models import AIAnalysis, Complaint, PriorityHistory, SeverityReview


logger = logging.getLogger(__name__)

ACTIVE_STATUSES = (
    "Pending",
    "Submitted",
    "Assigned",
    "In Progress",
    "Reopened",
    "Escalated",
)
ALLOWED_CHANGE_SOURCES = {
    "automatic_recalculation",
    "time_based_escalation",
    "manual_action",
}


def effective_severity(db: Session, analysis: AIAnalysis) -> str | None:
    reviewed = db.scalar(
        select(SeverityReview.corrected_severity)
        .where(SeverityReview.ai_analysis_id == analysis.id)
        .order_by(desc(SeverityReview.id))
        .limit(1)
    )
    return reviewed or analysis.severity


def _reported_population(complaint: Complaint, analysis: AIAnalysis) -> int | None:
    raw_missing = analysis.severity_missing_factors_json
    if raw_missing:
        try:
            missing: object = json.loads(raw_missing)
        except json.JSONDecodeError:
            missing = None
        if isinstance(missing, list) and "people_affected" in missing:
            return None
    return complaint.affected_people


def _factor_scores(analysis: AIAnalysis | None) -> dict[str, int] | None:
    if analysis is None:
        return None
    factors = {
        "complaint_severity": analysis.priority_severity_factor,
        "urgency": analysis.priority_urgency_factor,
        "waiting_time": analysis.priority_waiting_time_factor,
    }
    result: dict[str, int] = {}
    for key, score in factors.items():
        if isinstance(score, bool) or not isinstance(score, int):
            return None
        result[key] = score
    return result


def _previous_analysis(
    db: Session,
    complaint_id: int,
    analysis_id: int | None,
) -> AIAnalysis | None:
    query = select(AIAnalysis).where(AIAnalysis.complaint_id == complaint_id)
    if analysis_id is not None:
        query = query.where(AIAnalysis.id != analysis_id)
    return db.scalar(
        query.order_by(desc(AIAnalysis.analysis_timestamp), desc(AIAnalysis.id))
        .limit(1)
    )


def _latest_history(db: Session, complaint_id: int) -> PriorityHistory | None:
    return db.scalar(
        select(PriorityHistory)
        .where(PriorityHistory.complaint_id == complaint_id)
        .order_by(desc(PriorityHistory.id))
        .limit(1)
    )


def _insert_history_once(db: Session, history_values: dict[str, object]) -> None:
    dialect_name = db.get_bind().dialect.name
    if dialect_name == "sqlite":
        from sqlalchemy.dialects.sqlite import insert

        statement = insert(PriorityHistory).values(**history_values)
    elif dialect_name == "postgresql":
        from sqlalchemy.dialects.postgresql import insert

        statement = insert(PriorityHistory).values(**history_values)
    else:
        db.add(PriorityHistory(**history_values))
        return

    db.execute(
        statement.on_conflict_do_nothing(index_elements=["event_key"])
    )


def recalculate_priority(
    db: Session,
    complaint: Complaint,
    analysis: AIAnalysis,
    *,
    source: str = "automatic_recalculation",
    actor_id: int | None = None,
    now: datetime | None = None,
    is_new_analysis: bool = False,
    priority_result: PriorityResult | None = None,
) -> tuple[PriorityResult, bool]:
    if source not in ALLOWED_CHANGE_SOURCES:
        raise ValueError(f"Unsupported priority change source: {source}")

    calculation_time = now or datetime.now(UTC)
    result = priority_result or calculate_priority(
        severity=effective_severity(db, analysis),
        text=complaint.text,
        affected_people=_reported_population(complaint, analysis),
        submitted_at=complaint.created_at,
        now=calculation_time,
    )

    if is_new_analysis:
        previous_analysis = _previous_analysis(db, complaint.id, analysis.id)
        previous_score = previous_analysis.priority_score if previous_analysis else None
        previous_level = previous_analysis.priority_level if previous_analysis else None
        previous_factors = _factor_scores(previous_analysis)
        previous_complete = (
            previous_analysis.priority_complete if previous_analysis else None
        )
        previous_history = _latest_history(db, complaint.id)
    else:
        previous_analysis = None
        previous_score = analysis.priority_score
        previous_level = analysis.priority_level
        previous_factors = _factor_scores(analysis)
        previous_complete = analysis.priority_complete
        previous_history = _latest_history(db, complaint.id)

    changed = (
        previous_score is None
        or previous_level is None
        or round(previous_score, 2) != result.score
        or previous_level != result.level
        or previous_factors != result.factor_scores
        or previous_complete != result.complete
    )

    analysis.priority_score = result.score
    analysis.priority_level = result.level
    analysis.priority_explanation = result.explanation
    for name, value in priority_persistence_fields(
        result,
        calculated_at=calculation_time,
    ).items():
        setattr(analysis, name, value)
    db.add(analysis)

    if not changed:
        return result, changed

    effective_source = source
    if (
        source == "time_based_escalation"
        and previous_factors is not None
        and result.factor_scores["waiting_time"]
        == previous_factors["waiting_time"]
    ):
        effective_source = "automatic_recalculation"

    previous_history_id = previous_history.id if previous_history else 0
    signature = "|".join(
        (
            str(complaint.id),
            str(previous_history_id),
            effective_source,
            str(previous_score),
            str(previous_level),
            f"{result.score:.2f}",
            result.level,
            json.dumps(result.factor_scores, sort_keys=True),
        )
    )
    event_key = hashlib.sha256(signature.encode("utf-8")).hexdigest()
    reason = (
        f"{effective_source.replace('_', ' ').capitalize()}: "
        f"{result.explanation}"
    )
    _insert_history_once(
        db,
        {
            "complaint_id": complaint.id,
            "ai_analysis_id": analysis.id,
            "previous_priority": previous_level,
            "new_priority": result.level,
            "previous_score": previous_score,
            "new_score": result.score,
            "reason": reason,
            "change_source": effective_source,
            "event_key": event_key,
            "actor_id": actor_id,
        },
    )
    return result, changed


def latest_analysis(db: Session, complaint_id: int) -> AIAnalysis | None:
    return db.scalar(
        select(AIAnalysis)
        .where(AIAnalysis.complaint_id == complaint_id)
        .order_by(desc(AIAnalysis.analysis_timestamp), desc(AIAnalysis.id))
        .limit(1)
    )


def run_priority_recalculation_cycle(now: datetime | None = None) -> int:
    with SessionLocal() as db:
        complaint_ids = db.scalars(
            select(Complaint.id).where(Complaint.status.in_(ACTIVE_STATUSES))
        ).all()

    changed_count = 0
    for complaint_id in complaint_ids:
        with SessionLocal() as db:
            try:
                complaint = db.get(Complaint, complaint_id)
                if complaint is None or complaint.status not in ACTIVE_STATUSES:
                    continue
                analysis = latest_analysis(db, complaint_id)
                if analysis is None:
                    continue
                _, changed = recalculate_priority(
                    db,
                    complaint,
                    analysis,
                    source="time_based_escalation",
                    now=now,
                )
                db.commit()
                changed_count += int(changed)
            except Exception:
                db.rollback()
                logger.exception(
                    "Priority recalculation failed for complaint %s",
                    complaint_id,
                )
    return changed_count


async def priority_recalculation_loop() -> None:
    import asyncio

    while True:
        await asyncio.sleep(
            get_settings().priority_recalculation_interval_seconds
        )
        cycle_task = asyncio.create_task(
            asyncio.to_thread(run_priority_recalculation_cycle)
        )
        try:
            await asyncio.shield(cycle_task)
        except asyncio.CancelledError:
            try:
                await cycle_task
            except Exception:
                logger.exception("Priority recalculation cycle failed during shutdown")
            raise
        except Exception:
            logger.exception("Priority recalculation cycle failed")
