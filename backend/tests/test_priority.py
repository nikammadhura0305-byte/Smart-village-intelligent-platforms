from datetime import UTC, datetime, timedelta

import pytest

from app.ai.priority import (
    calculate_priority,
    priority_level_for_score,
    score_severity,
    score_urgency,
    score_waiting_time,
)
from app.core.config import Settings


FIXED_NOW = datetime(2026, 11, 25, 4, 0, tzinfo=UTC)


@pytest.mark.parametrize(
    ("severity", "expected"),
    [("Low", 1), ("Medium", 2), ("High", 4), ("Critical", 5)],
)
def test_severity_factor_mapping(severity: str, expected: int) -> None:
    factor = score_severity(severity)
    assert factor is not None
    assert factor.score == expected


def test_weighted_priority_minimum_and_maximum() -> None:
    minimum = calculate_priority(
        "Low",
        "Routine local issue",
        1,
        FIXED_NOW - timedelta(hours=1),
        now=FIXED_NOW,
    )
    maximum = calculate_priority(
        "Critical",
        "Sparking exposed live wire",
        500,
        FIXED_NOW - timedelta(days=20),
        now=FIXED_NOW,
    )

    assert minimum.score == 20
    assert minimum.level == "Low"
    assert minimum.complete is True
    assert maximum.score == 100
    assert maximum.level == "Urgent"
    assert maximum.complete is True
    assert maximum.factor_contributions == {
        "complaint_severity": 50,
        "urgency": 25,
        "waiting_time": 25,
    }
    assert "complaint_severity 50%" in maximum.explanation
    assert "waiting_time=5/5" in maximum.explanation


@pytest.mark.parametrize(
    ("score", "expected"),
    [
        (24, "Low"),
        (25, "Medium"),
        (49, "Medium"),
        (50, "High"),
        (74, "High"),
        (75, "Urgent"),
        (100, "Urgent"),
    ],
)
def test_priority_level_threshold_boundaries(score: int, expected: str) -> None:
    assert priority_level_for_score(score, Settings()) == expected


@pytest.mark.parametrize(
    ("text", "people", "expected"),
    [
        ("Routine service request", 1, 1),
        ("Minor inconvenience", 1, 2),
        ("Road damage reported", 1, 3),
        ("Main road blocked", 1, 4),
        ("Urgent attention is required", 1, 4),
        ("Sparking exposed live wire", 1, 5),
        ("Routine service request", 201, 4),
    ],
)
def test_urgency_rules_cover_scores_one_to_five(
    text: str,
    people: int,
    expected: int,
) -> None:
    factor = score_urgency(text, people)
    assert factor is not None
    assert factor.score == expected


def test_category_alone_does_not_make_priority_urgent() -> None:
    result = calculate_priority(
        "Low",
        "Routine Water category repair request",
        1,
        FIXED_NOW - timedelta(hours=1),
        now=FIXED_NOW,
    )
    assert result.factor_scores["urgency"] == 1
    assert result.level != "Urgent"


@pytest.mark.parametrize(
    ("hours", "expected"),
    [
        (23.99, 1),
        (24, 2),
        (71.99, 2),
        (72, 3),
        (167.99, 3),
        (168, 4),
        (335.99, 4),
        (336, 5),
    ],
)
def test_waiting_time_thresholds(hours: float, expected: int) -> None:
    factor = score_waiting_time(
        FIXED_NOW - timedelta(hours=hours),
        now=FIXED_NOW,
    )
    assert factor is not None
    assert factor.score == expected


def test_waiting_time_handles_naive_future_and_missing_timestamps() -> None:
    naive_submitted = (FIXED_NOW - timedelta(hours=2)).replace(tzinfo=None)
    assert score_waiting_time(naive_submitted, now=FIXED_NOW).score == 1
    assert score_waiting_time(FIXED_NOW + timedelta(hours=1), now=FIXED_NOW) is None
    assert score_waiting_time(None, now=FIXED_NOW) is None


def test_missing_priority_inputs_use_neutral_defaults_and_are_explained() -> None:
    result = calculate_priority(
        severity=None,
        text=None,
        affected_people=None,
        submitted_at=None,
        now=FIXED_NOW,
    )

    assert result.factor_scores == {
        "complaint_severity": 3,
        "urgency": 3,
        "waiting_time": 3,
    }
    assert result.score == 60
    assert result.level == "High"
    assert result.complete is False
    assert set(result.missing_factors) == {
        "complaint_severity",
        "urgency",
        "waiting_time",
    }
    assert "neutral defaults" in result.explanation


@pytest.mark.parametrize("value", [None, 0, -1, "10", 1.5, True])
def test_invalid_population_is_not_used_for_urgency(value: object) -> None:
    factor = score_urgency(None, value)
    assert factor is None
