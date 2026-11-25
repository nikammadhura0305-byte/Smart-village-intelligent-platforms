import json
import math
from dataclasses import dataclass
from datetime import UTC, datetime
from typing import Any, cast

from app.core.config import Settings, get_settings


PRIORITY_ALGORITHM_VERSION = "priority-v1"
NEUTRAL_FACTOR_SCORE = 3
PRIORITY_FACTOR_NAMES = (
    "complaint_severity",
    "urgency",
    "waiting_time",
)

SEVERITY_FACTOR_SCORES = {
    "low": 1,
    "medium": 2,
    "high": 4,
    "critical": 5,
}


@dataclass(frozen=True)
class FactorScore:
    score: int
    explanation: str


@dataclass(frozen=True)
class PriorityResult:
    score: float
    level: str
    factor_scores: dict[str, int]
    factor_contributions: dict[str, float]
    factor_explanations: dict[str, str]
    missing_factors: list[str]
    complete: bool
    explanation: str
    algorithm_version: str


def score_severity(severity: str | None) -> FactorScore | None:
    if not isinstance(severity, str):
        return None
    score = SEVERITY_FACTOR_SCORES.get(severity.strip().casefold())
    if score is None:
        return None
    return FactorScore(
        score=score,
        explanation=f"effective severity is {severity.strip()}",
    )


def _valid_population(value: object) -> int | None:
    if (
        isinstance(value, bool)
        or not isinstance(value, int)
        or value < 1
    ):
        return None
    return value


def score_urgency(
    text: str | None,
    affected_people: object = None,
    config: Settings | None = None,
) -> FactorScore | None:
    effective_config = config or get_settings()
    normalized_text = text.strip().casefold() if isinstance(text, str) else ""
    population = _valid_population(affected_people)
    if not normalized_text and population is None:
        return None

    score = 1
    matched_term: str | None = None
    for level in ("5", "4", "3", "2"):
        matched_term = next(
            (
                term
                for term in effective_config.priority_urgency_rules[level]
                if term.strip().casefold() in normalized_text
            ),
            None,
        )
        if matched_term is not None:
            score = int(level)
            break

    explanation_parts: list[str] = []
    if matched_term is not None:
        explanation_parts.append(f"urgency indicator '{matched_term}'")
    elif normalized_text:
        explanation_parts.append("no configured urgency indicator was found")

    if population is not None:
        low, medium, high = effective_config.priority_urgency_population_thresholds
        population_score = 4 if population > high else 3 if population > medium else 2 if population > low else 1
        score = max(score, population_score)
        explanation_parts.append(f"{population} people affected")
    elif not normalized_text:
        return None
    else:
        explanation_parts.append("affected population was not reported")

    return FactorScore(
        score=score,
        explanation="; ".join(explanation_parts),
    )


def _utc_datetime(value: object) -> datetime | None:
    if not isinstance(value, datetime):
        return None
    try:
        if value.tzinfo is None or value.utcoffset() is None:
            return value.replace(tzinfo=UTC)
        return value.astimezone(UTC)
    except (OverflowError, ValueError):
        return None


def score_waiting_time(
    submitted_at: datetime | None,
    now: datetime | None = None,
    thresholds_hours: tuple[int, int, int, int] | None = None,
) -> FactorScore | None:
    effective_config = get_settings()
    boundaries = thresholds_hours or effective_config.priority_waiting_time_thresholds_hours
    submitted = _utc_datetime(submitted_at)
    current = _utc_datetime(now or datetime.now(UTC))
    if submitted is None or current is None or submitted > current:
        return None

    hours_waited = (current - submitted).total_seconds() / 3600
    score = next(
        (index + 1 for index, boundary in enumerate(boundaries) if hours_waited < boundary),
        5,
    )
    return FactorScore(
        score=score,
        explanation=f"complaint has waited {hours_waited:.2f} hours since submission",
    )


def priority_level_for_score(
    score: float,
    config: Settings | None = None,
) -> str:
    if not math.isfinite(score) or not 0 <= score <= 100:
        raise ValueError("Priority score must be a finite value between 0 and 100")
    effective_config = config or get_settings()
    if score <= effective_config.priority_threshold_low_max:
        return "Low"
    if score <= effective_config.priority_threshold_medium_max:
        return "Medium"
    if score <= effective_config.priority_threshold_high_max:
        return "High"
    return "Urgent"


def calculate_priority(
    severity: str | None,
    text: str | None,
    affected_people: object,
    submitted_at: datetime | None,
    *,
    now: datetime | None = None,
    config: Settings | None = None,
) -> PriorityResult:
    effective_config = config or get_settings()
    scored_factors = {
        "complaint_severity": score_severity(severity),
        "urgency": score_urgency(text, affected_people, effective_config),
        "waiting_time": score_waiting_time(
            submitted_at,
            now,
            effective_config.priority_waiting_time_thresholds_hours,
        ),
    }

    factor_scores: dict[str, int] = {}
    factor_contributions: dict[str, float] = {}
    factor_explanations: dict[str, str] = {}
    missing_factors: list[str] = []
    for factor_name in PRIORITY_FACTOR_NAMES:
        factor = scored_factors[factor_name]
        if factor is None:
            missing_factors.append(factor_name)
            factor_scores[factor_name] = NEUTRAL_FACTOR_SCORE
            factor_explanations[factor_name] = (
                "input was missing or invalid; neutral score 3 was used"
            )
        else:
            factor_scores[factor_name] = factor.score
            factor_explanations[factor_name] = factor.explanation
        factor_contributions[factor_name] = round(
            factor_scores[factor_name]
            * effective_config.priority_weights[factor_name]
            / 5,
            2,
        )

    score = round(sum(factor_contributions.values()), 2)
    level = priority_level_for_score(score, effective_config)
    weights = ", ".join(
        f"{factor} {effective_config.priority_weights[factor]}%"
        for factor in PRIORITY_FACTOR_NAMES
    )
    details = "; ".join(
        f"{factor}={factor_scores[factor]}/5 "
        f"({factor_contributions[factor]:.2f} points; "
        f"{factor_explanations[factor]})"
        for factor in PRIORITY_FACTOR_NAMES
    )
    completeness = (
        "complete"
        if not missing_factors
        else "incomplete; neutral defaults used for "
        + ", ".join(missing_factors)
    )
    explanation = (
        f"Priority {score:.2f}/100 ({level}) using weights {weights}: "
        f"{details}. Result is {completeness}. "
        f"Algorithm {PRIORITY_ALGORITHM_VERSION}."
    )
    return PriorityResult(
        score=score,
        level=level,
        factor_scores=factor_scores,
        factor_contributions=factor_contributions,
        factor_explanations=factor_explanations,
        missing_factors=missing_factors,
        complete=not missing_factors,
        explanation=explanation,
        algorithm_version=PRIORITY_ALGORITHM_VERSION,
    )


def priority_persistence_fields(
    result: PriorityResult,
    calculated_at: datetime | None = None,
) -> dict[str, Any]:
    return {
        "priority_severity_factor": result.factor_scores["complaint_severity"],
        "priority_urgency_factor": result.factor_scores["urgency"],
        "priority_waiting_time_factor": result.factor_scores["waiting_time"],
        "priority_factor_contributions_json": json.dumps(
            result.factor_contributions,
            ensure_ascii=False,
            sort_keys=True,
        ),
        "priority_factor_explanations_json": json.dumps(
            result.factor_explanations,
            ensure_ascii=False,
            sort_keys=True,
        ),
        "priority_missing_factors_json": json.dumps(
            result.missing_factors,
            ensure_ascii=False,
        ),
        "priority_complete": result.complete,
        "priority_algorithm_version": result.algorithm_version,
        "priority_calculated_at": calculated_at or datetime.now(UTC),
    }


def priority_response_fields(
    severity_factor: int | None,
    urgency_factor: int | None,
    waiting_time_factor: int | None,
    contributions_json: str | None,
    explanations_json: str | None,
    missing_factors_json: str | None,
    complete: bool | None,
    algorithm_version: str | None,
    calculated_at: datetime | None,
) -> dict[str, Any]:
    scores = {
        "complaint_severity": severity_factor,
        "urgency": urgency_factor,
        "waiting_time": waiting_time_factor,
    }
    typed_scores = (
        cast(dict[str, int], scores)
        if all(isinstance(value, int) and not isinstance(value, bool) for value in scores.values())
        else None
    )
    contributions = _parse_json_dict(contributions_json, float)
    explanations = _parse_json_dict(explanations_json, str)
    missing_factors: list[str] | None = None
    if missing_factors_json is not None:
        try:
            parsed_missing: object = json.loads(missing_factors_json)
        except json.JSONDecodeError:
            parsed_missing = None
        if isinstance(parsed_missing, list):
            valid_missing: list[str] = []
            is_valid_missing = True
            for value in cast(list[object], parsed_missing):
                if not isinstance(value, str) or value not in PRIORITY_FACTOR_NAMES:
                    is_valid_missing = False
                    break
                valid_missing.append(value)
            if is_valid_missing:
                missing_factors = valid_missing
    return {
        "priority_factor_scores": typed_scores,
        "priority_factor_contributions": contributions,
        "priority_factor_explanations": explanations,
        "priority_missing_factors": missing_factors,
        "priority_complete": complete,
        "priority_algorithm_version": algorithm_version,
        "priority_calculated_at": calculated_at,
    }


def _parse_json_dict(
    raw: str | None,
    value_type: type[float] | type[str],
) -> dict[str, float] | dict[str, str] | None:
    if raw is None:
        return None
    try:
        parsed: object = json.loads(raw)
    except json.JSONDecodeError:
        return None
    if not isinstance(parsed, dict):
        return None

    if value_type is float:
        numeric_result: dict[str, float] = {}
        for key, value in cast(dict[str, object], parsed).items():
            if (
                isinstance(value, bool)
                or not isinstance(value, (int, float))
            ):
                return None
            numeric_value = float(value)
            if not math.isfinite(numeric_value):
                return None
            numeric_result[key] = numeric_value
        return (
            numeric_result
            if set(numeric_result) == set(PRIORITY_FACTOR_NAMES)
            else None
        )

    text_result: dict[str, str] = {}
    for key, value in cast(dict[str, object], parsed).items():
        if not isinstance(value, str):
            return None
        text_result[key] = value
    return text_result if set(text_result) == set(PRIORITY_FACTOR_NAMES) else None
