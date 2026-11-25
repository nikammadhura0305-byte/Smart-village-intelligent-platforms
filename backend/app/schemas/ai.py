from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field, model_validator


class AnalyzeComplaintRequest(BaseModel):
    complaint_id: int | None = Field(default=None, gt=0)
    complaint_text: str | None = Field(default=None, min_length=5, max_length=5000)
    language: str = Field(default="english", min_length=2, max_length=30)
    affected_people: int | None = Field(default=None, ge=1, le=1_000_000)
    complaint_age_hours: float | None = Field(default=None, ge=0, le=8760)
    repeated_complaints: int = Field(default=0, ge=0, le=1_000_000)
    location_importance: int = Field(default=0, ge=0, le=10)
    evidence_media_type: str | None = None
    evidence_size_bytes: int | None = Field(default=None, ge=1)

    @model_validator(mode="after")
    def require_text_or_id(self) -> "AnalyzeComplaintRequest":
        if self.complaint_id is None and not self.complaint_text:
            raise ValueError("Provide complaint_id or complaint_text")
        self.language = self.language.strip().lower()
        return self


class DuplicateResponse(BaseModel):
    possible_duplicate: bool
    matching_complaint_id: int | None
    similarity_score: float | None


class EvidenceResponse(BaseModel):
    status: str


class AIAnalysisResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    complaint_id: int | None
    model_status: str = "development_baseline"
    category: str
    confidence: float
    severity: str
    severity_explanation: str
    severity_score: float | None = None
    severity_factor_scores: dict[str, int] | None = None
    severity_factor_contributions: dict[str, float] | None = None
    severity_factor_explanations: dict[str, str] | None = None
    severity_missing_factors: list[str] | None = None
    severity_complete: bool | None = None
    severity_algorithm_version: str | None = None
    priority_score: float
    priority_level: str
    priority_explanation: str
    priority_factor_scores: dict[str, int] | None = None
    priority_factor_contributions: dict[str, float] | None = None
    priority_factor_explanations: dict[str, str] | None = None
    priority_missing_factors: list[str] | None = None
    priority_complete: bool | None = None
    priority_algorithm_version: str | None = None
    priority_calculated_at: datetime | None = None
    possible_duplicate: bool
    matching_complaint_id: int | None
    similarity_score: float | None
    recommended_department: str
    evidence_status: str
    analysis_timestamp: datetime


class AIChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=2000)
    language: str = Field(default="marathi")
    complaint_id: int | None = None


class AIChatResponse(BaseModel):
    reply: str
    language: str
    category: str | None = None
    suggested_action: str | None = None
    complaint_status: str | None = None
