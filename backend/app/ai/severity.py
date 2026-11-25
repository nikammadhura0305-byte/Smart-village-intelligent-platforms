import json
import math
from dataclasses import dataclass
from typing import Any, cast

from app.core.config import Settings, get_settings


SEVERITY_ALGORITHM_VERSION = "severity-v1"
NEUTRAL_FACTOR_SCORE = 3

FACTOR_NAMES = (
    "public_safety_risk",
    "people_affected",
    "problem_impact",
    "category_risk",
)

EMERGENCY_TERMS = {
    "urgent",
    "emergency",
    "danger",
    "critical",
    "death",
    "dying",
    "hospital",
    "ambulance",
    "fire",
    "sparking",
    "accident",
    "तातडीचे",
    "तातडीने",
    "धोका",
    "धोकादायक",
    "मृत्यू",
    "दवाखाना",
    "रुग्णवाहिका",
    "आग",
    "अपघात",
    "शॉक",
    "तुरंत",
    "आपातकालीन",
    "खतरा",
    "गंभीर",
    "मौत",
    "अस्पताल",
    "एम्बुलेंस",
    "दुर्घटना",
    "करंट",
}

SAFETY_RULES: tuple[tuple[int, tuple[str, ...]], ...] = (
    (
        5,
        (
            "exposed electrical wire",
            "exposed wire",
            "live wire",
            "sparking",
            "electric shock",
            "electrocution",
            "contaminated drinking water",
            "contaminated water",
            "building collapse",
            "structural collapse",
            "gas leak",
            "fire",
            "आग",
            "करंट",
            "विजेची तार तुटून",
            "ठिणग्या",
            "दूषित पाणी",
            "बिजली का करंट",
            "बिजली की तार टूट",
            "दूषित पानी",
        ),
    ),
    (
        4,
        (
            "dangerous road",
            "road cave-in",
            "damaged bridge",
            "bridge collapse",
            "open manhole",
            "fallen electric wire",
            "loose wire",
            "dangerous structural",
            "धोकादायक",
            "धोका आहे",
            "तार रस्त्यावर पडली",
            "रस्त्यावर पडली आहे",
            "खतरा",
            "खुला मैनहोल",
            "खतरनाक सड़क",
        ),
    ),
    (
        3,
        (
            "sewage overflow",
            "waterborne disease",
            "disease outbreak",
            "unsafe structure",
            "मलमूत्र",
            "रोग फैल",
            "बीमारी फैल",
        ),
    ),
    (
        2,
        (
            "minor leak",
            "small pothole",
            "छोटी समस्या",
            "किरकोळ गळती",
            "मामूली समस्या",
        ),
    ),
    (
        1,
        (
            "no safety risk",
            "cosmetic damage",
            "सुरक्षा का खतरा नहीं",
            "सुरक्षेचा धोका नाही",
        ),
    ),
)

IMPACT_RULES: tuple[tuple[int, tuple[str, ...]], ...] = (
    (
        5,
        (
            "entire village without",
            "whole village without",
            "village-wide outage",
            "all households without",
            "संपूर्ण गावात",
            "संपूर्ण गावाचा",
            "पूरे गांव में",
            "संपूर्ण गाँव में",
        ),
    ),
    (
        4,
        (
            "no water",
            "no drinking water",
            "no electricity",
            "power outage",
            "power cut",
            "water supply stopped",
            "main road blocked",
            "ambulance service is unavailable",
            "पाणीपुरवठा बंद",
            "पाणी आले नाही",
            "वीजपुरवठा बंद",
            "वीज नाही",
            "पानी नहीं आया",
            "बिजली गुल",
            "बिजली बंद",
            "मुख्य रस्ता बंद",
            "मुख्य सड़क बंद",
        ),
    ),
    (
        3,
        (
            "water pipeline is leaking",
            "water line leak",
            "road damage",
            "badly damaged road",
            "pothole",
            "streetlight",
            "garbage accumulation",
            "drain is blocked",
            "hand pump is dry",
            "पाईपलाईन फुटली",
            "रस्ता खराब",
            "खड्डे",
            "हातपंप कोरडा",
            "सड़क खराब",
            "गड्ढे",
            "हैंडपंप सूख",
            "नाली बंद",
        ),
    ),
    (
        2,
        (
            "temporary interruption",
            "limited to one",
            "minor inconvenience",
            "small leak",
            "तात्पुरती अडचण",
            "किरकोळ गैरसोय",
            "अस्थायी समस्या",
            "मामूली असुविधा",
        ),
    ),
    (
        1,
        (
            "cosmetic issue",
            "appearance only",
            "no service interruption",
            "फक्त दिसण्याची समस्या",
            "केवल दिखावट",
        ),
    ),
)


@dataclass(frozen=True)
class FactorScore:
    score: int
    explanation: str


@dataclass(frozen=True)
class SeverityResult:
    level: str
    score: float
    features: list[str]
    explanation: str
    factor_scores: dict[str, int]
    factor_contributions: dict[str, float]
    factor_explanations: dict[str, str]
    missing_factors: list[str]
    complete: bool
    algorithm_version: str


def _match_text_rules(text: str | None, rules: tuple[tuple[int, tuple[str, ...]], ...]) -> FactorScore | None:
    normalized = text.casefold() if isinstance(text, str) else ""
    for score, phrases in rules:
        matched = sorted(phrase for phrase in phrases if phrase.casefold() in normalized)
        if matched:
            return FactorScore(
                score=score,
                explanation=f"Matched evidence: {', '.join(matched)}.",
            )
    return None


def score_public_safety(text: str | None) -> FactorScore | None:
    return _match_text_rules(text, SAFETY_RULES)


def score_people_affected(value: object) -> FactorScore | None:
    if isinstance(value, bool) or not isinstance(value, int) or value <= 0:
        return None
    if value == 1:
        score, range_description = 1, "1 person"
    elif value <= 10:
        score, range_description = 2, "2-10 people"
    elif value <= 50:
        score, range_description = 3, "11-50 people"
    elif value <= 200:
        score, range_description = 4, "51-200 people"
    else:
        score, range_description = 5, "more than 200 people"
    return FactorScore(
        score=score,
        explanation=f"{value} people reported; range {range_description}.",
    )


def score_problem_impact(text: str | None) -> FactorScore | None:
    return _match_text_rules(text, IMPACT_RULES)


def score_category_risk(
    category: str | None,
    category_mapping: dict[str, int],
) -> FactorScore | None:
    if not isinstance(category, str) or not category.strip():
        return None
    normalized_mapping = {
        key.strip().casefold(): value
        for key, value in category_mapping.items()
    }
    score = normalized_mapping.get(category.strip().casefold())
    if score is None:
        return None
    return FactorScore(
        score=score,
        explanation=f"Configured risk for category '{category.strip()}': {score}/5.",
    )


def severity_level_for_score(score: float, config: Settings) -> str:
    if score <= config.severity_threshold_low_max:
        return "Low"
    if score <= config.severity_threshold_medium_max:
        return "Medium"
    if score <= config.severity_threshold_high_max:
        return "High"
    return "Critical"


def detect_severity(
    text: str | None,
    affected_people: object = None,
    category: str | None = None,
    config: Settings | None = None,
) -> SeverityResult:
    effective_config = config or get_settings()
    scored_factors = {
        "public_safety_risk": score_public_safety(text),
        "people_affected": score_people_affected(affected_people),
        "problem_impact": score_problem_impact(text),
        "category_risk": score_category_risk(
            category,
            effective_config.severity_category_risk_mapping,
        ),
    }

    factor_scores: dict[str, int] = {}
    factor_contributions: dict[str, float] = {}
    factor_explanations: dict[str, str] = {}
    missing_factors: list[str] = []

    for factor_name in FACTOR_NAMES:
        factor = scored_factors[factor_name]
        if factor is None:
            missing_factors.append(factor_name)
            factor_scores[factor_name] = NEUTRAL_FACTOR_SCORE
            factor_explanations[factor_name] = (
                f"No reliable {factor_name.replace('_', ' ')} information; "
                f"neutral default {NEUTRAL_FACTOR_SCORE}/5 used."
            )
        else:
            factor_scores[factor_name] = factor.score
            factor_explanations[factor_name] = factor.explanation
        factor_contributions[factor_name] = round(
            factor_scores[factor_name]
            * effective_config.severity_weights[factor_name]
            / 5,
            2,
        )

    score = round(sum(factor_contributions.values()), 2)
    level = severity_level_for_score(score, effective_config)
    features = [
        f"{factor_name.replace('_', ' ')}: {factor_scores[factor_name]}/5 "
        f"({factor_contributions[factor_name]:.2f} points); "
        f"{factor_explanations[factor_name]}"
        for factor_name in FACTOR_NAMES
    ]
    detail = "; ".join(
        f"{name.replace('_', ' ')}={factor_scores[name]}/5 "
        f"({factor_contributions[name]:.2f}/100; "
        f"{factor_explanations[name]})"
        for name in FACTOR_NAMES
    )
    completeness = (
        "complete"
        if not missing_factors
        else "partly based on neutral defaults for "
        + ", ".join(name.replace("_", " ") for name in missing_factors)
    )
    weight_description = ", ".join(
        f"{factor_name.replace('_', ' ')} "
        f"{effective_config.severity_weights[factor_name]}%"
        for factor_name in FACTOR_NAMES
    )
    explanation = (
        f"Severity {score:.2f}/100 ({level}) using weighted factors "
        f"({weight_description}): {detail}. Result is {completeness}. "
        f"Algorithm {SEVERITY_ALGORITHM_VERSION}."
    )
    return SeverityResult(
        level=level,
        score=score,
        features=features,
        explanation=explanation,
        factor_scores=factor_scores,
        factor_contributions=factor_contributions,
        factor_explanations=factor_explanations,
        missing_factors=missing_factors,
        complete=not missing_factors,
        algorithm_version=SEVERITY_ALGORITHM_VERSION,
    )


def severity_persistence_fields(
    result: SeverityResult,
    category: str | None,
) -> dict[str, Any]:
    return {
        "severity_score": result.score,
        "severity_factor_scores_json": json.dumps(
            {
                "scores": result.factor_scores,
                "contributions": result.factor_contributions,
                "explanations": result.factor_explanations,
                "input_category": category,
                "complete": result.complete,
            },
            ensure_ascii=False,
            sort_keys=True,
        ),
        "severity_missing_factors_json": json.dumps(
            result.missing_factors,
            ensure_ascii=False,
        ),
        "severity_algorithm_version": result.algorithm_version,
    }


def severity_response_fields(
    score: float | None,
    factor_scores_json: str | None,
    missing_factors_json: str | None,
    algorithm_version: str | None,
) -> dict[str, Any]:
    stored_factors: dict[str, object] | None = None
    missing_factors: list[str] | None = None
    if factor_scores_json is not None:
        try:
            parsed_factors: object = json.loads(factor_scores_json)
        except json.JSONDecodeError:
            parsed_factors = None
        if isinstance(parsed_factors, dict):
            stored_factors = cast(dict[str, object], parsed_factors)

    if missing_factors_json is not None:
        try:
            parsed_missing: object = json.loads(missing_factors_json)
        except json.JSONDecodeError:
            parsed_missing = None
        if isinstance(parsed_missing, list):
            validated_missing: list[str] | None = []
            for item in cast(list[object], parsed_missing):
                if not isinstance(item, str):
                    validated_missing = None
                    break
                validated_missing.append(item)
            if validated_missing is not None:
                missing_factors = validated_missing

    scores = stored_factors.get("scores") if stored_factors else None
    contributions = stored_factors.get("contributions") if stored_factors else None
    explanations = stored_factors.get("explanations") if stored_factors else None
    if isinstance(scores, dict):
        typed_scores: dict[str, int] = {}
        for key, value in cast(dict[str, object], scores).items():
            if (
                not isinstance(value, int)
                or isinstance(value, bool)
                or not 1 <= value <= 5
            ):
                typed_scores = {}
                break
            typed_scores[key] = value
        scores = (
            typed_scores
            if set(typed_scores) == set(FACTOR_NAMES)
            else None
        )
    if isinstance(contributions, dict):
        typed_contributions: dict[str, float] = {}
        for key, value in cast(dict[str, object], contributions).items():
            if (
                isinstance(value, bool)
                or not isinstance(value, (int, float))
                or not math.isfinite(value)
                or not 0 <= value <= 100
            ):
                typed_contributions = {}
                break
            typed_contributions[key] = float(value)
        contributions = (
            typed_contributions
            if set(typed_contributions) == set(FACTOR_NAMES)
            else None
        )
    if isinstance(explanations, dict):
        typed_explanations: dict[str, str] = {}
        for key, value in cast(dict[str, object], explanations).items():
            if not isinstance(value, str):
                typed_explanations = {}
                break
            typed_explanations[key] = value
        explanations = (
            typed_explanations
            if set(typed_explanations) == set(FACTOR_NAMES)
            else None
        )
    return {
        "severity_score": score,
        "severity_factor_scores": scores,
        "severity_factor_contributions": contributions,
        "severity_factor_explanations": explanations,
        "severity_missing_factors": missing_factors,
        "severity_complete": (
            None
            if missing_factors is None or scores is None
            else not missing_factors
        ),
        "severity_algorithm_version": algorithm_version,
    }
