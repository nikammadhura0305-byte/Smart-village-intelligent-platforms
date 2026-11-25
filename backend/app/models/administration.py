from datetime import datetime

from sqlalchemy import Boolean, DateTime, ForeignKey, Integer, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.session import Base


class OfficerAssignment(Base):
    """Tracks an officer's assignment to villages.
    Supports PRIMARY village and temporary ADDITIONAL_CHARGE.
    """
    __tablename__ = "officer_assignments"

    id: Mapped[int] = mapped_column(primary_key=True)
    officer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    assignment_type: Mapped[str] = mapped_column(String(50), default="PRIMARY", index=True)  # PRIMARY, ADDITIONAL_CHARGE
    status: Mapped[str] = mapped_column(String(30), default="ACTIVE", index=True)  # PENDING, ACTIVE, TRANSFERRED, REVOKED
    order_number: Mapped[str | None] = mapped_column(String(100), nullable=True)
    start_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    end_date: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    assigned_by_admin_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    remarks: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), onupdate=func.now(), nullable=True)

    officer: Mapped["User"] = relationship(foreign_keys=[officer_id])
    village: Mapped["Village"] = relationship(foreign_keys=[village_id])


class OfficerTransfer(Base):
    """Tracks official transfer orders between Gram Panchayats."""
    __tablename__ = "officer_transfers"

    id: Mapped[int] = mapped_column(primary_key=True)
    transfer_order_no: Mapped[str] = mapped_column(String(100), unique=True, index=True)
    officer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    from_village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    to_village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    effective_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    handover_status: Mapped[str] = mapped_column(String(30), default="PENDING", index=True)  # PENDING, IN_PROGRESS, COMPLETED
    reason: Mapped[str | None] = mapped_column(Text, nullable=True)
    approved_by_admin_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    officer: Mapped["User"] = relationship(foreign_keys=[officer_id])
    from_village: Mapped["Village"] = relationship(foreign_keys=[from_village_id])
    to_village: Mapped["Village"] = relationship(foreign_keys=[to_village_id])


class DigitalHandover(Base):
    """Complete digital handover and continuity ledger between officers."""
    __tablename__ = "digital_handovers"

    id: Mapped[int] = mapped_column(primary_key=True)
    transfer_id: Mapped[int | None] = mapped_column(ForeignKey("officer_transfers.id"), nullable=True, index=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    from_officer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    to_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    pending_complaints_count: Mapped[int] = mapped_column(Integer, default=0)
    pending_applications_count: Mapped[int] = mapped_column(Integer, default=0)
    ongoing_projects_summary: Mapped[str] = mapped_column(Text, default="")
    unresolved_issues_summary: Mapped[str] = mapped_column(Text, default="")
    administrative_notes: Mapped[str] = mapped_column(Text, default="")
    attachments_json: Mapped[str] = mapped_column(Text, default="[]")
    outgoing_officer_ack: Mapped[bool] = mapped_column(Boolean, default=False)
    incoming_officer_ack: Mapped[bool] = mapped_column(Boolean, default=False)
    status: Mapped[str] = mapped_column(String(30), default="DRAFT", index=True)  # DRAFT, SUBMITTED, ACKNOWLEDGED, COMPLETED
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    acknowledged_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    transfer: Mapped["OfficerTransfer | None"] = relationship(foreign_keys=[transfer_id])
    village: Mapped["Village"] = relationship(foreign_keys=[village_id])
    from_officer: Mapped["User"] = relationship(foreign_keys=[from_officer_id])
    to_officer: Mapped["User | None"] = relationship(foreign_keys=[to_officer_id])


class AuditLog(Base):
    """Tamper-evident audit log for all sensitive actions and administrative operations."""
    __tablename__ = "audit_logs"

    id: Mapped[int] = mapped_column(primary_key=True)
    actor_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    actor_name: Mapped[str] = mapped_column(String(150), default="System")
    actor_role: Mapped[str] = mapped_column(String(50), default="system", index=True)
    action: Mapped[str] = mapped_column(String(100), index=True)
    resource_type: Mapped[str] = mapped_column(String(100), index=True)
    resource_id: Mapped[str | None] = mapped_column(String(100), nullable=True)
    village_id: Mapped[int | None] = mapped_column(ForeignKey("villages.id"), nullable=True, index=True)
    details_json: Mapped[str] = mapped_column(Text, default="{}")
    before_state_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    after_state_json: Mapped[str | None] = mapped_column(Text, nullable=True)
    ip_address: Mapped[str | None] = mapped_column(String(50), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)


class GramSabhaMeeting(Base):
    """Digital Gram Sabha meeting schedules, agendas, resolutions, and citizen participation."""
    __tablename__ = "gram_sabha_meetings"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    meeting_date: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    title: Mapped[str] = mapped_column(String(200))
    agenda: Mapped[str] = mapped_column(Text)
    minutes_of_meeting: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(30), default="SCHEDULED", index=True)  # SCHEDULED, COMPLETED, CANCELLED
    attendance_count: Mapped[int] = mapped_column(Integer, default=0)
    created_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    village: Mapped["Village"] = relationship(foreign_keys=[village_id])
