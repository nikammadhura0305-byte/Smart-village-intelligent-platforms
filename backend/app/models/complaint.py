from datetime import datetime

from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, String, Text, UniqueConstraint, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.session import Base
from app.models.user import User, Village


class Complaint(Base):
    __tablename__ = "complaints"

    id: Mapped[int] = mapped_column(primary_key=True)
    text: Mapped[str] = mapped_column(Text)
    language: Mapped[str] = mapped_column(Text, default="english", index=True)
    user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    village_id: Mapped[int | None] = mapped_column(ForeignKey("villages.id"), nullable=True, index=True)
    affected_people: Mapped[int] = mapped_column(Integer, default=1)
    repeated_complaints: Mapped[int] = mapped_column(Integer, default=0)
    location_importance: Mapped[int] = mapped_column(Integer, default=0)
    lane: Mapped[str | None] = mapped_column(Text, nullable=True)
    lane_number: Mapped[str | None] = mapped_column(Text, nullable=True)
    exact_location: Mapped[str | None] = mapped_column(Text, nullable=True)
    area: Mapped[str | None] = mapped_column(Text, nullable=True)
    latitude: Mapped[float | None] = mapped_column(Float, nullable=True)
    longitude: Mapped[float | None] = mapped_column(Float, nullable=True)
    evidence_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(30), default="Pending", index=True)
    assigned_department: Mapped[str | None] = mapped_column(String(150), nullable=True)
    assigned_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    assigned_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    expected_resolution_date: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    action_notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    repair_evidence_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    completion_date: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)

    ai_analyses: Mapped[list["AIAnalysis"]] = relationship(
        back_populates="complaint",
        foreign_keys="AIAnalysis.complaint_id",
    )
    village: Mapped[Village | None] = relationship(foreign_keys=[village_id])
    assigned_officer: Mapped[User | None] = relationship(foreign_keys=[assigned_officer_id])
    verifications: Mapped[list["Verification"]] = relationship(
        back_populates="complaint",
        foreign_keys="Verification.complaint_id",
    )


class AIAnalysis(Base):
    __tablename__ = "ai_analyses"

    id: Mapped[int] = mapped_column(primary_key=True)
    complaint_id: Mapped[int | None] = mapped_column(ForeignKey("complaints.id"), nullable=True, index=True)
    category: Mapped[str] = mapped_column(Text)
    confidence: Mapped[float] = mapped_column(Float)
    severity: Mapped[str] = mapped_column(Text)
    severity_explanation: Mapped[str] = mapped_column(Text)
    severity_score: Mapped[float | None] = mapped_column(Float, nullable=True)
    severity_factor_scores_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    severity_missing_factors_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    severity_algorithm_version: Mapped[str | None] = mapped_column(String(50), nullable=True)
    priority_score: Mapped[float] = mapped_column(Float)
    priority_level: Mapped[str] = mapped_column(Text)
    priority_explanation: Mapped[str] = mapped_column(Text)
    possible_duplicate: Mapped[bool] = mapped_column(Boolean, default=False)
    matching_complaint_id: Mapped[int | None] = mapped_column(ForeignKey("complaints.id"), nullable=True)
    similarity_score: Mapped[float | None] = mapped_column(Float, nullable=True)
    recommended_department: Mapped[str] = mapped_column(Text)
    evidence_status: Mapped[str] = mapped_column(Text, default="not_provided")
    analysis_timestamp: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)

    complaint: Mapped[Complaint | None] = relationship(
        back_populates="ai_analyses",
        foreign_keys=[complaint_id],
    )
    severity_reviews: Mapped[list["SeverityReview"]] = relationship(
        back_populates="analysis",
        order_by="SeverityReview.id",
    )
    priority_severity_factor: Mapped[int | None] = mapped_column(Integer, nullable=True)
    priority_urgency_factor: Mapped[int | None] = mapped_column(Integer, nullable=True)
    priority_waiting_time_factor: Mapped[int | None] = mapped_column(Integer, nullable=True)
    priority_factor_contributions_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    priority_factor_explanations_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    priority_missing_factors_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    priority_complete: Mapped[bool | None] = mapped_column(Boolean, nullable=True)
    priority_algorithm_version: Mapped[str | None] = mapped_column(String(50), nullable=True)
    priority_calculated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class SeverityReview(Base):
    __tablename__ = "severity_reviews"

    id: Mapped[int] = mapped_column(primary_key=True)
    ai_analysis_id: Mapped[int] = mapped_column(ForeignKey("ai_analyses.id"), index=True)
    complaint_id: Mapped[int] = mapped_column(ForeignKey("complaints.id"), index=True)
    officer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    calculated_severity: Mapped[str] = mapped_column(String(30))
    previous_severity: Mapped[str] = mapped_column(String(30))
    corrected_severity: Mapped[str] = mapped_column(String(30))
    reason: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        index=True,
    )

    analysis: Mapped[AIAnalysis] = relationship(back_populates="severity_reviews")
    complaint: Mapped[Complaint] = relationship()
    officer: Mapped[User] = relationship()


class PriorityHistory(Base):
    __tablename__ = "priority_history"
    __table_args__ = (
        UniqueConstraint("event_key", name="uq_priority_history_event_key"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    complaint_id: Mapped[int] = mapped_column(ForeignKey("complaints.id"), index=True)
    ai_analysis_id: Mapped[int | None] = mapped_column(
        ForeignKey("ai_analyses.id"),
        nullable=True,
        index=True,
    )
    previous_priority: Mapped[str | None] = mapped_column(String(30), nullable=True)
    new_priority: Mapped[str] = mapped_column(String(30))
    previous_score: Mapped[float | None] = mapped_column(Float, nullable=True)
    new_score: Mapped[float] = mapped_column(Float)
    reason: Mapped[str] = mapped_column(Text)
    change_source: Mapped[str] = mapped_column(String(40))
    event_key: Mapped[str] = mapped_column(String(64), nullable=False)
    actor_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        index=True,
    )

    complaint: Mapped[Complaint] = relationship()
    analysis: Mapped[AIAnalysis | None] = relationship()
    actor: Mapped[User | None] = relationship()
