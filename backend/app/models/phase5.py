from datetime import datetime

from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.session import Base


class Verification(Base):
    __tablename__ = "verifications"

    id: Mapped[int] = mapped_column(primary_key=True)
    complaint_id: Mapped[int] = mapped_column(ForeignKey("complaints.id"), index=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    response: Mapped[str | None] = mapped_column(String(20), nullable=True)
    reason: Mapped[str | None] = mapped_column(Text, nullable=True)
    requested_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)
    responded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    complaint: Mapped["Complaint"] = relationship(foreign_keys=[complaint_id], back_populates="verifications")


class Notification(Base):
    __tablename__ = "notifications"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    complaint_id: Mapped[int | None] = mapped_column(ForeignKey("complaints.id"), nullable=True, index=True)
    notification_type: Mapped[str] = mapped_column(String(50), index=True)
    channel: Mapped[str] = mapped_column(String(30), default="database")
    status: Mapped[str] = mapped_column(String(30), default="queued")
    message: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)
    sent_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class Escalation(Base):
    __tablename__ = "escalations"

    id: Mapped[int] = mapped_column(primary_key=True)
    complaint_id: Mapped[int] = mapped_column(ForeignKey("complaints.id"), index=True)
    level: Mapped[int] = mapped_column(Integer, default=1)
    reason: Mapped[str] = mapped_column(Text)
    responsible_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)
    resolved_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class Announcement(Base):
    __tablename__ = "announcements"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int | None] = mapped_column(ForeignKey("villages.id"), index=True, nullable=True)
    title: Mapped[str] = mapped_column(String(200))
    content: Mapped[str] = mapped_column(Text)
    category: Mapped[str] = mapped_column(String(50), default="General", index=True)
    priority: Mapped[str] = mapped_column(String(20), default="Normal")
    created_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)


class VillagePropertyRecord(Base):
    __tablename__ = "village_property_records"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    record_type: Mapped[str] = mapped_column(String(50), index=True)  # form_8, house_number, tax_assessment, water_tax, construction_noc, no_dues
    property_number: Mapped[str] = mapped_column(String(50), index=True)
    owner_name: Mapped[str] = mapped_column(String(150), index=True)
    assessment_amount: Mapped[float] = mapped_column(Float, default=0.0)
    tax_status: Mapped[str] = mapped_column(String(30), default="Paid")  # Paid, Pending, Exempt
    notes: Mapped[str] = mapped_column(Text, default="")
    document_url: Mapped[str | None] = mapped_column(String(255), nullable=True)
    created_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), onupdate=func.now(), nullable=True)


class VillageDevelopmentPlan(Base):
    __tablename__ = "village_development_plans"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    category: Mapped[str] = mapped_column(String(50), index=True)  # gpdp, income_expenditure, budget, demographics
    title: Mapped[str] = mapped_column(String(255))
    financial_year: Mapped[str] = mapped_column(String(50), default="2024-2025")
    allocated_amount: Mapped[float] = mapped_column(Float, default=0.0)
    spent_amount: Mapped[float] = mapped_column(Float, default=0.0)
    description: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(50), default="Approved")
    official_reference: Mapped[str] = mapped_column(String(200), default="eGramSwaraj / Gram Panchayat")
    is_published: Mapped[bool] = mapped_column(Boolean, default=True)
    created_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), onupdate=func.now(), nullable=True)


class VillageProfileUpdate(Base):
    __tablename__ = "village_profile_updates"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), unique=True, index=True)
    population: Mapped[str] = mapped_column(String(50), default="२,४५० (अंदाजे)")
    households: Mapped[str] = mapped_column(String(50), default="४८०")
    farmers_count: Mapped[str] = mapped_column(String(50), default="३१०")
    schools_count: Mapped[str] = mapped_column(String(100), default="२ (प्राथमिक शाळा व माध्यमिक शाळा)")
    anganwadi_count: Mapped[str] = mapped_column(String(100), default="२ अंगणवाडी केंद्रे")
    drinking_water: Mapped[str] = mapped_column(String(200), default="जल जीवन मिशन नळ योजना")
    road_condition: Mapped[str] = mapped_column(String(200), default="८५% पक्के डांबरी व काँक्रीट रस्ते")
    sanitation_status: Mapped[str] = mapped_column(String(200), default="१००% वैयक्तिक शौचालय (ODF गाव)")
    electricity: Mapped[str] = mapped_column(String(200), default="महावितरण २४ तास वीज + सौर दिवे")
    development_projects: Mapped[str] = mapped_column(String(255), default="नवीन समाज मंदिर व रस्ता काँक्रीटीकरण")
    source: Mapped[str] = mapped_column(String(200), default="ग्रामपंचायत अधिकृत नोंद")
    updated_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())


class VillageBeneficiary(Base):
    __tablename__ = "village_beneficiaries"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    scheme_id: Mapped[str] = mapped_column(String(50), index=True)  # pmay_g, ramai_awas, shabari_awas, swachh_bharat_toilet, jal_jeevan_mission
    beneficiary_name: Mapped[str] = mapped_column(String(150), index=True)
    masked_aadhaar: Mapped[str] = mapped_column(String(20))  # e.g. XXXX-XXXX-4589
    masked_phone: Mapped[str] = mapped_column(String(20))    # e.g. XXXXXX7890
    sanction_year: Mapped[str] = mapped_column(String(50), default="२०२४-२०२५")
    benefit_details: Mapped[str] = mapped_column(String(200))
    status: Mapped[str] = mapped_column(String(50), default="Sanctioned")
    added_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class VillageServiceConfig(Base):
    __tablename__ = "village_service_configs"

    id: Mapped[int] = mapped_column(primary_key=True)
    village_id: Mapped[int] = mapped_column(ForeignKey("villages.id"), index=True)
    service_id: Mapped[str] = mapped_column(String(100), index=True)
    is_available: Mapped[bool] = mapped_column(Boolean, default=True)
    local_instructions: Mapped[str] = mapped_column(Text, default="")
    office_contact: Mapped[str] = mapped_column(String(150), default="")
    rts_days: Mapped[str] = mapped_column(String(50), default="५ ते ७ कामाचे दिवस")
    updated_by_officer_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())
