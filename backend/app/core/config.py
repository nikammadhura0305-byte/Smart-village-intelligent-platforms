from functools import lru_cache

from pydantic import Field, StrictInt, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "Smart Village Intelligence API"
    environment: str = "development"
    secret_key: str = "development-only-change-this-secret"
    access_token_expire_minutes: int = 60
    database_url: str = "sqlite:///./smart_village.db"
    cors_origins: str = (
        "http://localhost:3000,http://127.0.0.1:3000,"
        "http://localhost:8080,http://127.0.0.1:8080,"
        "http://localhost:8081,http://127.0.0.1:8081"
    )
    smtp_host: str = "smtp.gmail.com"
    smtp_port: int = 587
    smtp_username: str = ""
    smtp_password: str = ""
    smtp_from_email: str = ""
    smtp_from_name: str = "GramSaksham"
    sms_provider: str = "fast2sms"
    sms_api_key: str = ""
    sms_sender_id: str = "GRMSAK"
    sms_template_id: str = ""
    escalation_after_hours: int = 72
    minimum_prediction_samples: int = 100
    severity_weights: dict[str, StrictInt] = Field(
        default_factory=lambda: {
            "public_safety_risk": 40,
            "people_affected": 25,
            "problem_impact": 20,
            "category_risk": 15,
        }
    )
    severity_threshold_low_max: int = 24
    severity_threshold_medium_max: int = 49
    severity_threshold_high_max: int = 74
    severity_category_risk_mapping: dict[str, StrictInt] = Field(
        default_factory=lambda: {
            "Water": 4,
            "Electricity": 4,
            "Roads": 3,
            "Medical": 4,
            "Health": 4,
            "Sanitation": 3,
            "Drainage": 3,
            "Waste": 2,
            "Agriculture": 2,
            "Documents": 1,
            "Other": 3,
        }
    )
    priority_weights: dict[str, StrictInt] = Field(
        default_factory=lambda: {
            "complaint_severity": 50,
            "urgency": 25,
            "waiting_time": 25,
        }
    )
    priority_threshold_low_max: int = 24
    priority_threshold_medium_max: int = 49
    priority_threshold_high_max: int = 74
    priority_urgency_rules: dict[str, list[str]] = Field(
        default_factory=lambda: {
            "5": [
                "life-threatening",
                "sparking",
                "exposed live wire",
                "electric shock",
                "contaminated drinking water",
                "building collapse",
                "gas leak",
                "fire",
                "मृत्यूचा धोका",
                "जीवघेणा",
                "बिजली का करंट",
                "दूषित पेयजल",
            ],
            "4": [
                "urgent",
                "emergency",
                "danger",
                "critical",
                "accident",
                "hospital",
                "ambulance",
                "no drinking water",
                "no electricity",
                "village-wide outage",
                "main road blocked",
                "ambulance unavailable",
                "disease outbreak",
                "worsening rapidly",
                "पाणीपुरवठा बंद",
                "वीजपुरवठा बंद",
                "मुख्य रस्ता बंद",
                "बिजली गुल",
                "पानी की आपूर्ति बंद",
                "तातडीने",
                "धोका",
                "तुरंत",
                "आपातकालीन",
                "खतरा",
                "अस्पताल",
                "दुर्घटना",
                "रुग्णवाहिका",
                "एम्बुलेंस",
            ],
            "3": [
                "water supply interrupted",
                "road damage",
                "sewage overflow",
                "streetlight outage",
                "unsafe structure",
                "रस्ता खराब",
                "नाली तुंबली",
                "सड़क क्षतिग्रस्त",
            ],
            "2": [
                "minor inconvenience",
                "small leak",
                "temporary interruption",
                "किरकोळ गैरसोय",
                "छोटी समस्या",
                "मामूली असुविधा",
            ],
        }
    )
    priority_urgency_population_thresholds: tuple[
        StrictInt, StrictInt, StrictInt
    ] = (10, 50, 200)
    priority_waiting_time_thresholds_hours: tuple[
        StrictInt, StrictInt, StrictInt, StrictInt
    ] = (24, 72, 168, 336)
    priority_recalculation_enabled: bool = True
    priority_recalculation_interval_seconds: StrictInt = 3600

    model_config = SettingsConfigDict(env_file=".env", case_sensitive=False, extra="ignore")

    @model_validator(mode="after")
    def validate_runtime_settings(self) -> "Settings":
        if self.access_token_expire_minutes <= 0:
            raise ValueError("ACCESS_TOKEN_EXPIRE_MINUTES must be greater than zero")
        if self.escalation_after_hours <= 0:
            raise ValueError("ESCALATION_AFTER_HOURS must be greater than zero")
        if self.minimum_prediction_samples < 1:
            raise ValueError("MINIMUM_PREDICTION_SAMPLES must be greater than zero")

        expected_severity_factors = {
            "public_safety_risk",
            "people_affected",
            "problem_impact",
            "category_risk",
        }
        if set(self.severity_weights) != expected_severity_factors:
            raise ValueError(
                "SEVERITY_WEIGHTS must define exactly the four severity factors"
            )
        if any(weight < 0 for weight in self.severity_weights.values()):
            raise ValueError("SEVERITY_WEIGHTS values must be non-negative")
        if sum(self.severity_weights.values()) != 100:
            raise ValueError("SEVERITY_WEIGHTS must total 100")

        thresholds = (
            self.severity_threshold_low_max,
            self.severity_threshold_medium_max,
            self.severity_threshold_high_max,
        )
        if not (0 <= thresholds[0] < thresholds[1] < thresholds[2] < 100):
            raise ValueError(
                "SEVERITY thresholds must be ordered within 0..99"
            )

        normalized_categories = [
            category.strip().casefold()
            for category in self.severity_category_risk_mapping
        ]
        if any(not category for category in normalized_categories):
            raise ValueError("SEVERITY_CATEGORY_RISK_MAPPING keys must not be empty")
        if len(normalized_categories) != len(set(normalized_categories)):
            raise ValueError("SEVERITY_CATEGORY_RISK_MAPPING keys must be unique")
        if any(
            not 1 <= risk_score <= 5
            for risk_score in self.severity_category_risk_mapping.values()
        ):
            raise ValueError(
                "SEVERITY_CATEGORY_RISK_MAPPING values must be between 1 and 5"
            )

        expected_priority_factors = {
            "complaint_severity",
            "urgency",
            "waiting_time",
        }
        if set(self.priority_weights) != expected_priority_factors:
            raise ValueError(
                "PRIORITY_WEIGHTS must define exactly the three priority factors"
            )
        if any(weight < 0 for weight in self.priority_weights.values()):
            raise ValueError("PRIORITY_WEIGHTS values must be non-negative")
        if sum(self.priority_weights.values()) != 100:
            raise ValueError("PRIORITY_WEIGHTS must total 100")

        priority_thresholds = (
            self.priority_threshold_low_max,
            self.priority_threshold_medium_max,
            self.priority_threshold_high_max,
        )
        if not (
            0
            <= priority_thresholds[0]
            < priority_thresholds[1]
            < priority_thresholds[2]
            < 100
        ):
            raise ValueError(
                "PRIORITY thresholds must be ordered within 0..99"
            )

        if set(self.priority_urgency_rules) != {"2", "3", "4", "5"}:
            raise ValueError(
                "PRIORITY_URGENCY_RULES must define scores 2, 3, 4 and 5"
            )
        normalized_urgency_terms: list[str] = []
        for terms in self.priority_urgency_rules.values():
            if not terms:
                raise ValueError(
                    "PRIORITY_URGENCY_RULES must provide terms for every configured score"
                )
            normalized_urgency_terms.extend(
                term.strip().casefold() for term in terms
            )
        if any(not term for term in normalized_urgency_terms):
            raise ValueError("PRIORITY_URGENCY_RULES terms must not be empty")
        if len(normalized_urgency_terms) != len(set(normalized_urgency_terms)):
            raise ValueError("PRIORITY_URGENCY_RULES terms must be unique")

        population_thresholds = self.priority_urgency_population_thresholds
        if not (
            0 < population_thresholds[0]
            < population_thresholds[1]
            < population_thresholds[2]
        ):
            raise ValueError(
                "PRIORITY_URGENCY_POPULATION_THRESHOLDS must be positive and ordered"
            )
        waiting_thresholds = self.priority_waiting_time_thresholds_hours
        if not (
            0
            < waiting_thresholds[0]
            < waiting_thresholds[1]
            < waiting_thresholds[2]
            < waiting_thresholds[3]
        ):
            raise ValueError(
                "PRIORITY_WAITING_TIME_THRESHOLDS_HOURS must be positive and ordered"
            )
        if self.priority_recalculation_interval_seconds <= 0:
            raise ValueError(
                "PRIORITY_RECALCULATION_INTERVAL_SECONDS must be greater than zero"
            )

        if self.environment.strip().lower() in {"production", "prod"}:
            if len(self.secret_key) < 32 or self.secret_key.strip().lower().startswith(
                ("development", "replace-with")
            ):
                raise ValueError(
                    "Production SECRET_KEY must be a unique value of at least 32 characters"
                )
            if not self.database_url.lower().startswith(("postgresql://", "postgresql+")):
                raise ValueError("Production DATABASE_URL must use PostgreSQL")
            if "*" in self.cors_origin_list:
                raise ValueError("Wildcard CORS_ORIGINS are not allowed in production")
        return self

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    @property
    def officer_approval_required(self) -> bool:
        return self.environment.strip().lower() not in {"development", "dev"}


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
