import pytest
from pydantic import ValidationError

from app.core.config import Settings


def make_settings(**overrides: object) -> Settings:
    values: dict[str, object] = {
        "environment": "development",
        "secret_key": "development-only-change-this-secret",
        "database_url": "sqlite:///./smart_village.db",
        "cors_origins": "http://localhost:3000",
    }
    values.update(overrides)
    return Settings(_env_file=None, **values)


def test_development_settings_allow_sqlite_and_default_secret() -> None:
    settings = make_settings()

    assert settings.database_url == "sqlite:///./smart_village.db"


@pytest.mark.parametrize(
    ("overrides", "message"),
    [
        (
            {
                "environment": "production",
                "secret_key": "replace-with-a-long-random-secret",
                "database_url": "postgresql://db.example/smart_village",
            },
            "SECRET_KEY",
        ),
        (
            {
                "environment": "production",
                "secret_key": "a" * 40,
                "database_url": "sqlite:///./smart_village.db",
            },
            "DATABASE_URL",
        ),
        (
            {
                "environment": "production",
                "secret_key": "a" * 40,
                "database_url": "postgresql://db.example/smart_village",
                "cors_origins": "*",
            },
            "CORS_ORIGINS",
        ),
    ],
)
def test_production_settings_reject_insecure_values(
    overrides: dict[str, str],
    message: str,
) -> None:
    with pytest.raises(ValidationError, match=message):
        make_settings(**overrides)


def test_production_settings_accept_postgresql_and_explicit_origins() -> None:
    settings = make_settings(
        environment="production",
        secret_key="a-unique-production-secret-key-value",
        database_url="postgresql+psycopg://db.example/smart_village",
        cors_origins="https://officer.example.gov",
    )

    assert settings.cors_origin_list == ["https://officer.example.gov"]


@pytest.mark.parametrize("value", ["0", "-1"])
def test_access_token_expiry_must_be_positive(value: str) -> None:
    with pytest.raises(ValidationError, match="ACCESS_TOKEN_EXPIRE_MINUTES"):
        make_settings(access_token_expire_minutes=value)


@pytest.mark.parametrize(
    ("overrides", "message"),
    [
        (
            {"severity_weights": {
                "public_safety_risk": 40,
                "people_affected": 25,
                "problem_impact": 20,
                "category_risk": 14,
            }},
            "SEVERITY_WEIGHTS must total 100",
        ),
        (
            {"severity_weights": {
                "public_safety_risk": -1,
                "people_affected": 41,
                "problem_impact": 20,
                "category_risk": 40,
            }},
            "SEVERITY_WEIGHTS values must be non-negative",
        ),
        (
            {"severity_threshold_low_max": 50},
            "SEVERITY thresholds must be ordered",
        ),
        (
            {"severity_category_risk_mapping": {"Water": 6}},
            "SEVERITY_CATEGORY_RISK_MAPPING values must be between 1 and 5",
        ),
    ],
)
def test_invalid_severity_configuration_is_rejected(
    overrides: dict[str, object],
    message: str,
) -> None:
    with pytest.raises(ValidationError, match=message):
        make_settings(**overrides)


@pytest.mark.parametrize(
    ("overrides", "message"),
    [
        (
            {
                "priority_weights": {
                    "complaint_severity": 50,
                    "urgency": 25,
                    "waiting_time": 24,
                }
            },
            "PRIORITY_WEIGHTS must total 100",
        ),
        (
            {
                "priority_weights": {
                    "complaint_severity": -1,
                    "urgency": 51,
                    "waiting_time": 50,
                }
            },
            "PRIORITY_WEIGHTS values must be non-negative",
        ),
        (
            {"priority_threshold_low_max": 50},
            "PRIORITY thresholds must be ordered",
        ),
        (
            {"priority_waiting_time_thresholds_hours": (24, 72, 72, 336)},
            "PRIORITY_WAITING_TIME_THRESHOLDS_HOURS must be positive and ordered",
        ),
        (
            {"priority_urgency_population_thresholds": (10, 10, 200)},
            "PRIORITY_URGENCY_POPULATION_THRESHOLDS must be positive and ordered",
        ),
        (
            {"priority_recalculation_interval_seconds": 0},
            "PRIORITY_RECALCULATION_INTERVAL_SECONDS must be greater than zero",
        ),
    ],
)
def test_invalid_priority_configuration_is_rejected(
    overrides: dict[str, object],
    message: str,
) -> None:
    with pytest.raises(ValidationError, match=message):
        make_settings(**overrides)


def test_default_priority_configuration_is_valid() -> None:
    settings = make_settings()
    assert settings.priority_weights == {
        "complaint_severity": 50,
        "urgency": 25,
        "waiting_time": 25,
    }
    assert settings.priority_waiting_time_thresholds_hours == (24, 72, 168, 336)
