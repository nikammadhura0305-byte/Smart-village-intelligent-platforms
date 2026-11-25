from datetime import datetime
from typing import Any
from pydantic import BaseModel, Field


class DocumentServiceInfo(BaseModel):
    id: str
    title_en: str
    title_mr: str
    department: str
    description: str
    eligibility: list[str]
    benefits: list[str]
    mandatory_documents: list[str]
    optional_documents: list[str]
    procedure: list[str]
    govt_fee: str
    processing_days: str
    official_portal_url: str


class AttachmentPayload(BaseModel):
    document_tag: str
    file_name: str
    data_base64: str | None = None
    file_path: str = ""
    file_size_bytes: int = 0
    mime_type: str = "application/pdf"


class DocumentApplicationCreate(BaseModel):
    document_type: str
    document_title: str
    applicant_name: str
    phone_number: str
    email: str | None = None
    details: dict[str, Any] = Field(default_factory=dict)
    attachments: list[AttachmentPayload] = Field(default_factory=list)


class DocumentAttachmentResponse(BaseModel):
    id: int
    document_tag: str
    file_name: str
    file_size_bytes: int
    mime_type: str
    uploaded_at: datetime


class DocumentApplicationResponse(BaseModel):
    id: int
    application_number: str
    document_type: str
    document_title: str
    applicant_name: str
    phone_number: str
    email: str | None = None
    details: dict[str, Any]
    status: str
    official_portal_url: str
    officer_remarks: str | None = None
    created_at: datetime
    attachments: list[DocumentAttachmentResponse] = Field(default_factory=list)
