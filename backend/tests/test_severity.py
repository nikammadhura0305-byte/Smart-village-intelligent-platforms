import pytest

from app.ai.severity import (
    FACTOR_NAMES,
    detect_severity,
    score_category_risk,
    score_people_affected,
    score_problem_impact,
    score_public_safety,
    severity_level_for_score,
    severity_response_fields,
)
from app.core.config import Settings


def test_each_factor_has_explainable_scores_from_one_to_five() -> None:
    safety_examples = {
        1: "No safety risk",
        2: "A minor leak is reported",
        3: "Unsafe structure requires inspection",
        4: "This is a dangerous road",
        5: "The transformer is sparking",
    }
    impact_examples = {
        1: "Cosmetic issue only",
        2: "This is a minor inconvenience",
        3: "A pothole is on the lane",
        4: "There is no water",
        5: "The entire village without water",
    }
    category_mapping = {f"risk-{score}": score for score in range(1, 6)}

    for score in range(1, 6):
        safety = score_public_safety(safety_examples[score])
        impact = score_problem_impact(impact_examples[score])
        category = score_category_risk(f"risk-{score}", category_mapping)

        assert safety is not None
        assert safety.score == score
        assert impact is not None
        assert impact.score == score
        assert category is not None
        assert category.score == score

    population_examples = {1: 1, 2: 2, 3: 11, 4: 51, 5: 201}
    assert {
        score_people_affected(count).score
        for count in population_examples.values()
        if score_people_affected(count) is not None
    } == set(range(1, 6))


def test_weighted_formula_uses_all_four_configured_factors() -> None:
    result = detect_severity(
        "Sparking transformer; entire village without water",
        affected_people=201,
        category="Medical",
    )

    assert result.factor_scores == {
        "public_safety_risk": 5,
        "people_affected": 5,
        "problem_impact": 5,
        "category_risk": 4,
    }
    assert result.factor_contributions == {
        "public_safety_risk": 40.0,
        "people_affected": 25.0,
        "problem_impact": 20.0,
        "category_risk": 12.0,
    }
    assert result.score == 97.0
    assert result.level == "Critical"
    assert result.complete is True
    assert result.missing_factors == []


def test_configured_weights_change_factor_contributions() -> None:
    config = Settings(
        severity_weights={
            "public_safety_risk": 100,
            "people_affected": 0,
            "problem_impact": 0,
            "category_risk": 0,
        },
    )

    result = detect_severity("The transformer is sparking", 1, "Water", config)

    assert result.score == 100.0
    assert result.factor_contributions["public_safety_risk"] == 100.0
    assert "public safety risk 100%" in result.explanation


def test_category_risk_alone_does_not_make_a_complaint_critical() -> None:
    result = detect_severity("Routine service report", 1, "Electricity")

    assert result.factor_scores["category_risk"] == 4
    assert result.level != "Critical"


def test_each_severity_level_is_reachable_with_configured_weighting() -> None:
    config = Settings(
        severity_weights={
            "public_safety_risk": 100,
            "people_affected": 0,
            "problem_impact": 0,
            "category_risk": 0,
        },
    )
    examples = {
        "No safety risk": "Low",
        "A minor leak is reported": "Medium",
        "Unsafe structure requires inspection": "High",
        "This is a dangerous road": "Critical",
    }

    for text, expected_level in examples.items():
        assert detect_severity(text, 1, "Other", config).level == expected_level


@pytest.mark.parametrize(
    ("score", "expected_level"),
    [
        (24, "Low"),
        (25, "Medium"),
        (49, "Medium"),
        (50, "High"),
        (74, "High"),
        (75, "Critical"),
    ],
)
def test_severity_level_threshold_boundaries(score: int, expected_level: str) -> None:
    assert severity_level_for_score(score, Settings()) == expected_level


def test_missing_factors_use_neutral_defaults_and_are_reported() -> None:
    result = detect_severity(text=None, affected_people=None, category=None)

    assert result.factor_scores == dict.fromkeys(FACTOR_NAMES, 3)
    assert result.score == 60.0
    assert result.level == "High"
    assert result.missing_factors == list(FACTOR_NAMES)
    assert result.complete is False
    assert "neutral defaults" in result.explanation
    assert "public safety risk" in result.explanation


@pytest.mark.parametrize("value", [None, 0, -1, "10", 1.5, True])
def test_invalid_affected_population_is_missing_not_zero(value: object) -> None:
    assert score_people_affected(value) is None
    result = detect_severity("Road maintenance needed", value, "Roads")
    assert result.factor_scores["people_affected"] == 3
    assert "people_affected" in result.missing_factors
    assert result.complete is False


def test_category_mapping_is_case_insensitive_and_unknown_is_missing() -> None:
    settings = Settings(
        severity_category_risk_mapping={"Roads": 5},
    )

    known = detect_severity("Local repair needed", 10, "roads", settings)
    unknown = detect_severity("Local repair needed", 10, "unknown", settings)

    assert known.factor_scores["category_risk"] == 5
    assert "category_risk" not in known.missing_factors
    assert unknown.factor_scores["category_risk"] == 3
    assert "category_risk" in unknown.missing_factors


def test_multilingual_safety_and_impact_evidence_is_explained() -> None:
    result = detect_severity(
        "विजेची तार तुटून रस्त्यावर पडली आहे धोका आहे; गावात वीज नाही",
        affected_people=30,
        category="Electricity",
    )

    assert result.factor_scores["public_safety_risk"] == 5
    assert result.factor_scores["problem_impact"] == 4
    assert "विजेची तार तुटून" in result.explanation
    assert "Electricity" in result.explanation


def test_explanation_includes_score_contribution_and_completeness() -> None:
    result = detect_severity("A pothole is on the lane", 20, "Roads")

    assert "Severity " in result.explanation
    assert "problem impact=3/5 (12.00/100" in result.explanation
    assert "Result is partly based on neutral defaults" in result.explanation
    assert "severity-v1" in result.explanation


def test_legacy_unclassified_text_remains_a_valid_result() -> None:
    result = detect_severity("Please inspect this local issue")

    assert result.level in {"Low", "Medium", "High", "Critical"}
    assert 0 <= result.score <= 100
    assert result.factor_scores["public_safety_risk"] == 3
    assert result.complete is False


def test_legacy_and_malformed_persisted_metadata_load_safely() -> None:
    legacy = severity_response_fields(None, None, None, None)
    malformed = severity_response_fields(
        60.0,
        "not-json",
        "not-json",
        "legacy-version",
    )

    assert legacy["severity_score"] is None
    assert legacy["severity_complete"] is None
    assert malformed["severity_factor_scores"] is None
    assert malformed["severity_missing_factors"] is None
    assert malformed["severity_complete"] is None
