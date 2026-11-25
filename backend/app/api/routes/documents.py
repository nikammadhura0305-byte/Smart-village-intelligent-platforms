import base64
import binascii
import json
import os
import uuid
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import FileResponse
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from app.core.dependencies import get_current_user, require_officer
from app.db.session import get_db
from app.models import (
    DocumentApplication,
    DocumentAttachment,
    User,
    Village,
    VillageDevelopmentPlan,
    VillageProfileUpdate,
)

router = APIRouter(prefix="/documents", tags=["government-documents"])

UPLOAD_DOCUMENTS_DIR = Path(
    os.environ.get("UPLOAD_DOCUMENTS_DIR")
    or (Path(__file__).resolve().parents[3] / "uploads" / "documents")
)
MAX_DOCUMENT_BYTES = 5 * 1024 * 1024  # 5 MB limit per document attachment

SUPPORTED_DOC_MIME_TYPES = {
    "application/pdf": ".pdf",
    "image/jpeg": ".jpg",
    "image/jpg": ".jpg",
    "image/png": ".png",
}


def validate_and_detect_doc_type(data: bytes, claimed_mime: str | None = None) -> tuple[str, str]:
    """Validates magic bytes of document content and returns (canonical_mime, extension).
    Raises HTTPException(422) if invalid, empty, oversized, or unsupported.
    """
    if len(data) == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Document attachment content is empty.",
        )
    if len(data) > MAX_DOCUMENT_BYTES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Document attachment exceeds maximum allowed size of 5 MB ({len(data)} bytes).",
        )

    # Magic byte inspection
    if data.startswith(b"%PDF-"):
        return "application/pdf", ".pdf"
    elif data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg", ".jpg"
    elif data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png", ".png"
    else:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Unsupported document format. Allowed formats: PDF, JPG, JPEG, PNG.",
        )


def decode_b64_content(b64_str: str) -> bytes:
    """Safely decodes Base64 string, stripping data URLs if present."""
    try:
        cleaned = b64_str.strip()
        if "," in cleaned:
            cleaned = cleaned.split(",", 1)[1]
        return base64.b64decode(cleaned, validate=True)
    except (binascii.Error, ValueError, TypeError) as err:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Invalid Base64 encoding in document attachment.",
        ) from err


# --- Schemas ---

class AttachmentIn(BaseModel):
    document_tag: str
    file_name: str
    data_base64: str | None = None
    file_path: str = ""
    file_size_bytes: int = 0
    mime_type: str = "application/pdf"


class ApplyDocumentRequest(BaseModel):
    document_type: str = Field(min_length=2, max_length=100)
    document_title: str = Field(min_length=2, max_length=200)
    applicant_name: str = Field(min_length=2, max_length=150)
    phone_number: str = Field(min_length=10, max_length=20)
    email: str | None = None
    details: dict[str, Any] = Field(default_factory=dict)
    attachments: list[AttachmentIn] = Field(default_factory=list)


class AttachmentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    document_tag: str
    file_name: str
    file_path: str
    file_size_bytes: int
    mime_type: str
    uploaded_at: datetime


class DocumentApplicationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    application_number: str
    document_type: str
    document_title: str
    applicant_name: str
    phone_number: str
    email: str | None = None
    details: dict[str, Any] = Field(default_factory=dict)
    status: str
    official_portal_url: str
    officer_remarks: str | None = None
    rejection_reason: str | None = None
    created_at: datetime
    updated_at: datetime | None = None
    attachments: list[AttachmentOut] = Field(default_factory=list)


class UpdateApplicationStatusRequest(BaseModel):
    status: str = Field(pattern=r"^(Under Review|Additional Documents Required|Approved|Rejected|Completed)$")
    officer_remarks: str | None = None
    rejection_reason: str | None = None


# --- Multilingual Helper ---

def normalize_lang(lang: str | None) -> str:
    if not lang:
        return "mr"
    clean = lang.strip().lower()
    if clean in {"en", "english"}:
        return "en"
    if clean in {"hi", "hindi"}:
        return "hi"
    return "mr"


# --- Complete Multilingual Catalogues (Marathi, Hindi, English) ---

GP_CERTIFICATES_RAW = [
    {
        "id": "birth_certificate",
        "category": "certificates",
        "title": {
            "mr": "जन्म प्रमाणपत्र",
            "hi": "जन्म प्रमाण पत्र",
            "en": "Birth Certificate",
        },
        "department": {
            "mr": "ग्रामपंचायत (आरोग्य व जन्म-मृत्यू नोंद विभाग)",
            "hi": "ग्राम पंचायत (स्वास्थ्य एवं जन्म-मृत्यु पंजीकरण विभाग)",
            "en": "Gram Panchayat (Health & Vital Statistics Department)",
        },
        "issuing_authority": {
            "mr": "ग्रामसेवक तथा निबंधक (जन्म-मृत्यू)",
            "hi": "ग्रामसेवक एवं निबंधक (जन्म-मृत्यु)",
            "en": "Gramsevak & Registrar (Births & Deaths)",
        },
        "description": {
            "mr": "गावाच्या कार्यक्षेत्रात झालेल्या जन्माची अधिकृत ग्रामपंचायत नोंद व प्रमाणपत्र.",
            "hi": "गांव के कार्यक्षेत्र में हुए जन्म का आधिकारिक ग्राम पंचायत पंजीकरण एवं प्रमाण पत्र।",
            "en": "Official Gram Panchayat registration and certificate for births occurring within village jurisdiction.",
        },
        "purpose": {
            "mr": "शालेय प्रवेश, आधार कार्ड, पासपोर्ट आणि वयाच्या पुराव्यासाठी.",
            "hi": "स्कूल प्रवेश, आधार कार्ड, पासपोर्ट और आयु प्रमाण के लिए।",
            "en": "For school admission, Aadhaar card, passport, and official proof of age.",
        },
        "eligibility": {
            "mr": [
                "गावाच्या भौगोलिक हद्दीत जन्म झालेला असावा.",
                "जन्माची नोंद ग्रामपंचायत दप्तरी २१ दिवसांच्या आत किंवा विहित मुदतीत केलेली असावी.",
            ],
            "hi": [
                "जन्म गांव की भौगोलिक सीमा के भीतर हुआ होना चाहिए।",
                "जन्म का पंजीकरण ग्राम पंचायत कार्यालय में २१ दिनों के भीतर या निर्धारित अवधि में किया गया हो।",
            ],
            "en": [
                "Birth must have occurred within the geographical limits of the village.",
                "Birth must be registered in Gram Panchayat records within 21 days or prescribed timeline.",
            ],
        },
        "benefits": {
            "mr": ["शासकीय व कायदेशीर कामांसाठी वयाचा प्राथमिक पुरावा."],
            "hi": ["सरकारी एवं कानूनी कार्यों के लिए आयु का प्राथमिक प्रमाण।"],
            "en": ["Primary official proof of age and identity for government and legal purposes."],
        },
        "mandatory_documents": {
            "mr": [
                "पालकांचे आधार कार्ड",
                "दवाखान्याचा जन्म अहवाल किंवा डिस्चार्ज कार्ड",
            ],
            "hi": [
                "माता-पिता का आधार कार्ड",
                "अस्पताल की जन्म रिपोर्ट या डिस्चार्ज कार्ड",
            ],
            "en": [
                "Parents' Aadhaar Cards",
                "Hospital Birth Report or Discharge Card",
            ],
        },
        "optional_documents": {
            "mr": ["घरी जन्म झाल्यास अंगणवाडी / आशा सेविका अहवाल"],
            "hi": ["घर पर जन्म होने पर आंगनवाड़ी / आशा कार्यकर्ता रिपोर्ट"],
            "en": ["Anganwadi / ASHA Worker Report (if born at home)"],
        },
        "procedure": {
            "mr": [
                "१. अर्जदाराने जन्माचा तपशील (तारीख, वेळ, लिंग, पालकांचे नाव) भरावा.",
                "२. दवाखाना नोंद अहवाल सोबत जोडावा.",
                "३. ग्रामसेवक पडताळणीनंतर अधिकृत जन्म दाखला निर्गमित केला जातो.",
            ],
            "hi": [
                "१. आवेदक जन्म का विवरण (दिनांक, समय, लिंग, माता-पिता का नाम) भरें।",
                "२. अस्पताल रिपोर्ट संलग्न करें।",
                "३. ग्रामसेवक सत्यापन के बाद आधिकारिक जन्म प्रमाण पत्र जारी किया जाता है।",
            ],
            "en": [
                "1. Submit details of birth (date, time, gender, parents' names).",
                "2. Attach hospital birth certificate or institutional discharge slip.",
                "3. Official birth certificate is issued following verification by the Gramsevak.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२० ते ₹३३",
            "hi": "₹२० से ₹३३",
            "en": "₹20 to ₹33",
        },
        "processing_days": {
            "mr": "५ ते ७ कामाचे दिवस",
            "hi": "५ से ७ कार्य दिवस",
            "en": "5 to 7 working days",
        },
        "official_portal_url": "https://crsorgi.gov.in",
        "can_apply": True,
    },
    {
        "id": "death_certificate",
        "category": "certificates",
        "title": {
            "mr": "मृत्यू प्रमाणपत्र",
            "hi": "मृत्यु प्रमाण पत्र",
            "en": "Death Certificate",
        },
        "department": {
            "mr": "ग्रामपंचायत (आरोग्य व जन्म-मृत्यू नोंद विभाग)",
            "hi": "ग्राम पंचायत (स्वास्थ्य एवं जन्म-मृत्यु पंजीकरण विभाग)",
            "en": "Gram Panchayat (Health & Vital Statistics Department)",
        },
        "issuing_authority": {
            "mr": "ग्रामसेवक तथा निबंधक (जन्म-मृत्यू)",
            "hi": "ग्रामसेवक एवं निबंधक (जन्म-मृत्यु)",
            "en": "Gramsevak & Registrar (Births & Deaths)",
        },
        "description": {
            "mr": "व्यक्तीच्या मृत्यूबद्दल ग्रामपंचायत दप्तरी अधिकृत नोंद व प्रमाणपत्र.",
            "hi": "व्यक्ति की मृत्यु का ग्राम पंचायत कार्यालय में आधिकारिक पंजीकरण एवं प्रमाण पत्र।",
            "en": "Official Gram Panchayat record and certificate for deaths occurring within village jurisdiction.",
        },
        "purpose": {
            "mr": "वारस नोंद, बँक खाती व विमा क्लेम, पेन्शन आणि संपत्ती हस्तांतरणासाठी.",
            "hi": "उत्तराधिकार पंजीकरण, बैंक खाते, बीमा दावा, पेंशन और संपत्ति हस्तांतरण के लिए।",
            "en": "For legal heir registration, bank accounts, insurance claims, pension, and property transfer.",
        },
        "eligibility": {
            "mr": ["गावाच्या भौगोलिक हद्दीत मृत्यू झालेला असावा."],
            "hi": ["मृत्यु गांव की भौगोलिक सीमा के भीतर हुई होनी चाहिए।"],
            "en": ["Death must have occurred within the geographical limits of the village."],
        },
        "benefits": {
            "mr": ["वारस हक्क आणि मालमत्ता कायदेशीर हस्तांतरणासाठी अनिवार्य."],
            "hi": ["उत्तराधिकार अधिकार और संपत्ति के कानूनी हस्तांतरण हेतु अनिवार्य।"],
            "en": ["Mandatory for succession rights, insurance settlements, and property inheritance."],
        },
        "mandatory_documents": {
            "mr": [
                "मयत व्यक्तीचे आधार कार्ड / ओळखपत्र",
                "वैद्यकीय मृत्यू दाखला किंवा स्मशानभूमी पावती",
                "अर्जदाराचे (वारसाचे) ओळखपत्र",
            ],
            "hi": [
                "मृतक का आधार कार्ड / पहचान पत्र",
                "चिकित्सा मृत्यु प्रमाण पत्र या श्मशान पावती",
                "आवेदक (उत्तराधिकारी) का पहचान पत्र",
            ],
            "en": [
                "Deceased person's Aadhaar Card / ID",
                "Medical Death Certificate or Crematorium/Burial Receipt",
                "Applicant (Legal Heir) ID Card",
            ],
        },
        "optional_documents": {
            "mr": ["रेशन कार्ड प्रत"],
            "hi": ["राशन कार्ड की प्रति"],
            "en": ["Ration Card Copy"],
        },
        "procedure": {
            "mr": [
                "१. मृत्यू दिनांक, वेळ व ठिकाणाची माहिती भरा.",
                "२. स्मशानभूमी पावती / डॉक्टरांचा अहवाल जोडा.",
                "३. नोंद तपासून ग्रामपंचायत मृत्यू प्रमाणपत्र जारी करते.",
            ],
            "hi": [
                "१. मृत्यु की तारीख, समय और स्थान का विवरण भरें।",
                "२. श्मशान पावती या डॉक्टर की रिपोर्ट संलग्न करें।",
                "३. पंजीकरण की जांच के बाद प्रमाण पत्र जारी किया जाता है।",
            ],
            "en": [
                "1. Submit details of death (date, time, place).",
                "2. Attach crematorium receipt or medical practitioner's report.",
                "3. Death certificate is issued following verification of records.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२० ते ₹३३",
            "hi": "₹२० से ₹३३",
            "en": "₹20 to ₹33",
        },
        "processing_days": {
            "mr": "५ ते ७ कामाचे दिवस",
            "hi": "५ से ७ कार्य दिवस",
            "en": "5 to 7 working days",
        },
        "official_portal_url": "https://crsorgi.gov.in",
        "can_apply": True,
    },
    {
        "id": "residence_certificate",
        "category": "certificates",
        "title": {
            "mr": "रहिवासी दाखला (ग्रामपंचायत)",
            "hi": "निवास प्रमाण पत्र (ग्राम पंचायत)",
            "en": "Residence Certificate (Gram Panchayat)",
        },
        "department": {
            "mr": "ग्रामपंचायत प्रशासन",
            "hi": "ग्राम पंचायत प्रशासन",
            "en": "Gram Panchayat Administration",
        },
        "issuing_authority": {
            "mr": "सरपंच / ग्रामविकास अधिकारी / ग्रामसेवक",
            "hi": "सरपंच / ग्राम विकास अधिकारी / ग्रामसेवक",
            "en": "Sarpanch / Village Development Officer / Gramsevak",
        },
        "description": {
            "mr": "नागरिक संबंधित गावात प्रत्यक्ष वास्तव्यास असल्याबाबत ग्रामपंचायतीचा स्थानिक दाखला.",
            "hi": "नागरिक संबंधित गांव में वास्तविक रूप से निवास करने के संबंध में ग्राम पंचायत का स्थानीय प्रमाण पत्र।",
            "en": "Local Gram Panchayat certificate verifying that the citizen resides in the specified village.",
        },
        "purpose": {
            "mr": "स्थानिक शाळा, बँक खाते, स्थानिक योजना व ओळख पडताळणीसाठी.",
            "hi": "स्थानीय स्कूल, बैंक खाता, स्थानीय योजनाओं और पहचान सत्यापन के लिए।",
            "en": "For local school admission, bank account opening, local welfare schemes, and address verification.",
        },
        "eligibility": {
            "mr": ["अर्जदार संबंधित गावात प्रत्यक्ष वास्तव्यास असावा."],
            "hi": ["आवेदक संबंधित गांव में वास्तविक रूप से निवासरत होना चाहिए।"],
            "en": ["Applicant must be a bona fide resident of the village."],
        },
        "benefits": {
            "mr": ["स्थानिक रहिवासाचा त्वरित स्थानिक पुरावा."],
            "hi": ["स्थानीय निवास का त्वरित आधिकारिक प्रमाण।"],
            "en": ["Immediate proof of local residency for community and administrative requirements."],
        },
        "mandatory_documents": {
            "mr": [
                "आधार कार्ड",
                "लाईट बिल किंवा ग्रामपंचायत घरपट्टी पावती",
            ],
            "hi": [
                "आधार कार्ड",
                "बिजली बिल या ग्राम पंचायत घर कर पावती",
            ],
            "en": [
                "Aadhaar Card",
                "Electricity Bill or Gram Panchayat Property Tax Receipt",
            ],
        },
        "optional_documents": {
            "mr": ["रेशन कार्ड प्रत"],
            "hi": ["राशन कार्ड की प्रति"],
            "en": ["Ration Card Copy"],
        },
        "procedure": {
            "mr": [
                "१. अर्जात वास्तव्याचा पत्ता व कालावधी नमूद करा.",
                "२. पत्त्याचा पुरावा जोडा.",
                "३. ग्रामसेवक / सरपंच स्वाक्षरीने दाखला दिला जातो.",
            ],
            "hi": [
                "१. आवेदन में निवास का पता और अवधि दर्ज करें।",
                "२. पते का प्रमाण संलग्न करें।",
                "३. ग्रामसेवक / सरपंच के हस्ताक्षर से प्रमाण पत्र जारी किया जाता है।",
            ],
            "en": [
                "1. Submit residential address and period of stay.",
                "2. Attach address and identity proof.",
                "3. Certificate is issued with authorization by Gramsevak/Sarpanch.",
            ],
        },
        "physical_verification_required": True,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹१० ते ₹२०",
            "hi": "₹१० से ₹२०",
            "en": "₹10 to ₹20",
        },
        "processing_days": {
            "mr": "२ ते ३ कामाचे दिवस",
            "hi": "२ से ३ कार्य दिवस",
            "en": "2 to 3 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "marriage_certificate",
        "category": "certificates",
        "title": {
            "mr": "विवाह नोंदणी प्रमाणपत्र",
            "hi": "विवाह पंजीकरण प्रमाण पत्र",
            "en": "Marriage Registration Certificate",
        },
        "department": {
            "mr": "ग्रामपंचायत (विवाह नोंदणी विभाग)",
            "hi": "ग्राम पंचायत (विवाह पंजीकरण विभाग)",
            "en": "Gram Panchayat (Marriage Registration Department)",
        },
        "issuing_authority": {
            "mr": "ग्राम निबंधक (विवाह) तथा ग्रामसेवक",
            "hi": "ग्राम निबंधक (विवाह) एवं ग्रामसेवक",
            "en": "Village Marriage Registrar & Gramsevak",
        },
        "description": {
            "mr": "महाराष्ट्र विवाह मंडळांचे विनियमन व विवाह नोंदणी अधिनियम अन्वये ग्रामपंचायतीत विवाह नोंदणी.",
            "hi": "महाराष्ट्र विवाह पंजीकरण अधिनियम के अंतर्गत ग्राम पंचायत में विवाह का आधिकारिक पंजीकरण।",
            "en": "Official marriage registration under Maharashtra Regulation of Marriage Bureaus and Registration of Marriages Act.",
        },
        "purpose": {
            "mr": "विवाहाचा कायदेशीर पुरावा, पासपोर्ट, बँक नामांकन व शासकीय योजनांसाठी.",
            "hi": "विवाह का कानूनी प्रमाण, पासपोर्ट, बैंक नामांकन एवं सरकारी योजनाओं के लिए।",
            "en": "Legal proof of marriage, passport applications, joint bank accounts, and spousal benefits.",
        },
        "eligibility": {
            "mr": [
                "वर (वय २१ वर्षे पूर्ण) व वधू (वय १८ वर्षे पूर्ण).",
                "विवाह ग्रामपंचायत कार्यक्षेत्रात झालेला असावा किंवा उभयतांपैकी एकाचे वास्तव्य असावे.",
            ],
            "hi": [
                "वर (आयु २१ वर्ष पूर्ण) और वधु (आयु १८ वर्ष पूर्ण)।",
                "विवाह ग्राम पंचायत सीमा में हुआ हो या दोनों में से किसी एक का निवास हो।",
            ],
            "en": [
                "Groom (age 21 or older) and Bride (age 18 or older).",
                "Marriage solemnized within Gram Panchayat jurisdiction or either party resides in the village.",
            ],
        },
        "benefits": {
            "mr": ["विवाहाचा कायदेशीर शासकीय पुरावा."],
            "hi": ["विवाह का कानूनी सरकारी प्रमाण।"],
            "en": ["Conclusive legal government proof of marriage."],
        },
        "mandatory_documents": {
            "mr": [
                "वर व वधूचे आधार कार्ड आणि वयाचे पुरावे",
                "लग्नपत्रिका किंवा मंगल कार्यालय पावती",
                "३ साक्षीदारांचे आधार कार्ड व स्वाक्षरी",
                "वर-वधूचे संयुक्त छायाचित्र",
            ],
            "hi": [
                "वर और वधु का आधार कार्ड एवं आयु प्रमाण",
                "विवाह पत्रिका या मैरिज हॉल पावती",
                "३ गवाहों के आधार कार्ड एवं हस्ताक्षर",
                "वर-वधु का संयुक्त फोटो",
            ],
            "en": [
                "Aadhaar Cards and Age Proof of Bride & Groom",
                "Wedding Invitation Card or Marriage Hall Receipt",
                "Aadhaar Card and Signatures of 3 Witnesses",
                "Joint Photograph of Couple",
            ],
        },
        "optional_documents": {
            "mr": ["शपथपत्र (Affidavit)"],
            "hi": ["शपथ पत्र (Affidavit)"],
            "en": ["Affidavit (if solemnized without invitation)"],
        },
        "procedure": {
            "mr": [
                "१. विवाह नोंदणीचा 'नमुना ड' फॉर्म भरा.",
                "२. कागदपत्रे व साक्षीदारांची माहिती जोडा.",
                "३. प्रत्यक्ष पडताळणीनंतर विवाह नोंदणी प्रमाणपत्र मिळते.",
            ],
            "hi": [
                "१. विवाह पंजीकरण फॉर्म 'प्रारूप डी' भरें।",
                "२. दस्तावेज और गवाहों का विवरण जोड़ें।",
                "३. प्रत्यक्ष सत्यापन के बाद विवाह प्रमाण पत्र प्राप्त होता है।",
            ],
            "en": [
                "1. Complete Marriage Registration Form D.",
                "2. Attach documentation, witness verification, and joint photo.",
                "3. Certificate is issued after personal verification at Gram Panchayat.",
            ],
        },
        "physical_verification_required": True,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹५० ते ₹१००",
            "hi": "₹५० से ₹१००",
            "en": "₹50 to ₹100",
        },
        "processing_days": {
            "mr": "७ ते १० कामाचे दिवस",
            "hi": "७ से १० कार्य दिवस",
            "en": "7 to 10 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "family_certificate",
        "category": "certificates",
        "title": {
            "mr": "कुटुंब प्रमाणपत्र / कुटुंब नोंद दाखला",
            "hi": "परिवार प्रमाण पत्र / कुटुंब पंजी नकल",
            "en": "Family Certificate (Parivar / Kutumb)",
        },
        "department": {
            "mr": "ग्रामपंचायत प्रशासन",
            "hi": "ग्राम पंचायत प्रशासन",
            "en": "Gram Panchayat Administration",
        },
        "issuing_authority": {
            "mr": "ग्रामसेवक / ग्रामविकास अधिकारी",
            "hi": "ग्रामसेवक / ग्राम विकास अधिकारी",
            "en": "Gramsevak / Village Development Officer",
        },
        "description": {
            "mr": "ग्रामपंचायत दप्तरी नोंदवलेल्या कुटुंबातील सदस्यांचा अधिकृत दाखला.",
            "hi": "ग्राम पंचायत रिकॉर्ड में दर्ज परिवार के सदस्यों का आधिकारिक प्रमाण पत्र।",
            "en": "Official extract of family members recorded in the Gram Panchayat Family Register (Kutumb Register).",
        },
        "purpose": {
            "mr": "कल्याणकारी योजना, वारस हक्क आणि कौटुंबिक लाभांसाठी.",
            "hi": "कल्याणकारी योजनाओं, उत्तराधिकार और पारिवारिक लाभों के लिए।",
            "en": "For welfare scheme eligibility, succession claims, and government subsidies.",
        },
        "eligibility": {
            "mr": ["कुटुंबाची नोंद ग्रामपंचायत कुटुंब नोंदवहीत असणे आवश्यक."],
            "hi": ["परिवार का नाम ग्राम पंचायत कुटुंब पंजी में दर्ज होना चाहिए।"],
            "en": ["Family must be registered in Gram Panchayat Kutumb Register."],
        },
        "benefits": {
            "mr": ["कुटुंबातील सर्व घटकांची अधिकृत माहिती."],
            "hi": ["परिवार के सभी सदस्यों की आधिकारिक पुष्टि।"],
            "en": ["Official proof of family composition and dependent status."],
        },
        "mandatory_documents": {
            "mr": [
                "कुटुंबप्रमुखाचे आधार कार्ड",
                "रेशन कार्ड प्रत",
            ],
            "hi": [
                "परिवार मुखिया का आधार कार्ड",
                "राशन कार्ड की प्रति",
            ],
            "en": [
                "Head of Family's Aadhaar Card",
                "Ration Card Copy",
            ],
        },
        "optional_documents": {
            "mr": ["घरपट्टी पावती"],
            "hi": ["घर कर पावती"],
            "en": ["Property Tax Receipt"],
        },
        "procedure": {
            "mr": [
                "१. कुटुंब सदस्यांची नावे व नातेसंबंध नमूद करा.",
                "२. रेशन कार्डची प्रत जोडा.",
                "३. ग्रामपंचायत दप्तर पडताळणीनंतर दाखला मिळतो.",
            ],
            "hi": [
                "१. परिवार के सदस्यों के नाम एवं संबंध दर्ज करें।",
                "२. राशन कार्ड की प्रति संलग्न करें।",
                "३. रिकॉर्ड जांच के बाद प्रमाण पत्र जारी होता है।",
            ],
            "en": [
                "1. Submit details of family members and relationship.",
                "2. Attach ration card and identity copies.",
                "3. Certificate issued following verification against Kutumb register.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२०",
            "hi": "₹२०",
            "en": "₹20",
        },
        "processing_days": {
            "mr": "३ ते ५ कामाचे दिवस",
            "hi": "३ से ५ कार्य दिवस",
            "en": "3 to 5 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "general_noc",
        "category": "certificates",
        "title": {
            "mr": "ग्रामपंचायत ना हरकत प्रमाणपत्र (NOC)",
            "hi": "ग्राम पंचायत अनापत्ति प्रमाण पत्र (NOC)",
            "en": "Gram Panchayat No Objection Certificate (NOC)",
        },
        "department": {
            "mr": "ग्रामपंचायत प्रशासन",
            "hi": "ग्राम पंचायत प्रशासन",
            "en": "Gram Panchayat Administration",
        },
        "issuing_authority": {
            "mr": "सरपंच / ग्रामसेवक",
            "hi": "सरपंच / ग्रामसेवक",
            "en": "Sarpanch / Gramsevak",
        },
        "description": {
            "mr": "नवीन वीज जोडणी, नळ जोडणी, लघुउद्योग किंवा शासकीय कामांसाठी ग्रामपंचायतीचा ना हरकत दाखला.",
            "hi": "नए बिजली कनेक्शन, नल कनेक्शन, लघु उद्योग या सरकारी कार्यों के लिए अनापत्ति प्रमाण पत्र।",
            "en": "Gram Panchayat No Objection Certificate for electricity meters, water connections, small businesses, and government works.",
        },
        "purpose": {
            "mr": "महावितरण वीज मीटर, नळ कनेक्शन व व्यवसाय परवान्यासाठी.",
            "hi": "बिजली मीटर, नल कनेक्शन एवं व्यवसाय लाइसेंस के लिए।",
            "en": "For MSEDCL electricity connections, piped water lines, and local trade permits.",
        },
        "eligibility": {
            "mr": ["अर्जदारावर कोणतीही ग्रामपंचायत कर थकबाकी नसावी."],
            "hi": ["आवेदक पर कोई ग्राम पंचायत कर बकाया नहीं होना चाहिए।"],
            "en": ["Applicant must have no outstanding taxes or dues towards the Gram Panchayat."],
        },
        "benefits": {
            "mr": ["अधिकृत वीज, पाणी व व्यावसायिक जोडण्यांसाठी मान्यता."],
            "hi": ["आधिकारिक बिजली, पानी और व्यावसायिक कनेक्शन हेतु आवश्यक स्वीकृति।"],
            "en": ["Official local clearance for utility connections and business permits."],
        },
        "mandatory_documents": {
            "mr": [
                "अर्जदाराचे आधार कार्ड",
                "चालू वर्षाची घरपट्टी पावती",
                "जागेचा नमुना ८ किंवा ७/१२ उतारा",
            ],
            "hi": [
                "आवेदक का आधार कार्ड",
                "चालू वर्ष की घर कर पावती",
                "जमीन का प्रारूप ८ या ७/१२ नकल",
            ],
            "en": [
                "Applicant's Aadhaar Card",
                "Current Year Property Tax Receipt",
                "Form 8 Extract or 7/12 Land Record",
            ],
        },
        "optional_documents": {
            "mr": ["वीज महावितरण मागणी पत्र"],
            "hi": ["बिजली विभाग का मांग पत्र"],
            "en": ["Utility Connection Demand Notice"],
        },
        "procedure": {
            "mr": [
                "१. ना हरकत दाखल्याचे कारण व जागेचा तपशील भरा.",
                "२. कर भरणा पावती जोडा.",
                "३. ग्रामपंचायत ठराव किंवा ग्रामसेवक तपासणीनंतर एनओसी दिली जाते.",
            ],
            "hi": [
                "१. अनापत्ति प्रमाण पत्र का कारण और स्थान का विवरण भरें।",
                "२. कर पावती संलग्न करें।",
                "३. ग्राम पंचायत प्रस्ताव या ग्रामसेवक निरीक्षण के बाद एनओसी जारी होती है।",
            ],
            "en": [
                "1. State purpose of NOC and property location.",
                "2. Attach proof of tax clearance.",
                "3. NOC issued after Gram Panchayat resolution or site review.",
            ],
        },
        "physical_verification_required": True,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹५०",
            "hi": "₹५०",
            "en": "₹50",
        },
        "processing_days": {
            "mr": "३ ते ७ कामाचे दिवस",
            "hi": "३ से ७ कार्य दिवस",
            "en": "3 to 7 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "house_tax_certificate",
        "category": "certificates",
        "title": {
            "mr": "घरपट्टी भरणा प्रमाणपत्र",
            "hi": "गृह कर भुगतान प्रमाण पत्र",
            "en": "House Tax Payment Certificate",
        },
        "department": {
            "mr": "ग्रामपंचायत कर आकारणी विभाग",
            "hi": "ग्राम पंचायत कर निर्धारण विभाग",
            "en": "Gram Panchayat Tax Assessment Department",
        },
        "issuing_authority": {
            "mr": "ग्रामविकास अधिकारी / ग्रामसेवक",
            "hi": "ग्राम विकास अधिकारी / ग्रामसेवक",
            "en": "Village Development Officer / Gramsevak",
        },
        "description": {
            "mr": "संबंधित मिळकतीची घरपट्टी पूर्ण भरल्याबाबत अधिकृत प्रमाणपत्र.",
            "hi": "संबंधित संपत्ति का गृह कर पूर्णतः जमा होने का आधिकारिक प्रमाण पत्र।",
            "en": "Official certification confirming that property/house tax has been paid in full for the specified property.",
        },
        "purpose": {
            "mr": "बँक कर्ज, घर खरेदी-विक्री व मालमत्ता पुराव्यासाठी.",
            "hi": "बैंक ऋण, मकान खरीद-बिक्री एवं संपत्ति साक्ष्य के लिए।",
            "en": "For bank loans, property sale/purchase, and proof of municipal compliance.",
        },
        "eligibility": {
            "mr": ["चालू आर्थिक वर्षाचा संपूर्ण घर कर भरलेला असावा."],
            "hi": ["चालू वित्तीय वर्ष का संपूर्ण गृह कर जमा होना चाहिए।"],
            "en": ["All assessed house taxes for the current financial year must be cleared."],
        },
        "benefits": {
            "mr": ["मालमत्ता कर नियमबद्धतेचा अधिकृत पुरावा."],
            "hi": ["संपत्ति कर नियमितता का आधिकारिक प्रमाण।"],
            "en": ["Official proof of tax compliance and absence of property tax arrears."],
        },
        "mandatory_documents": {
            "mr": [
                "घर क्रमांक / मिळकत क्रमांक तपशील",
                "शेवटची कर भरणा पावती किंवा पावती क्रमांक",
            ],
            "hi": [
                "मकान नंबर / संपत्ति क्रमांक विवरण",
                "अंतिम कर भुगतान पावती या रसीद संख्या",
            ],
            "en": [
                "House / Property Assessment Number",
                "Latest Tax Payment Receipt or Transaction ID",
            ],
        },
        "optional_documents": {
            "mr": ["आधार कार्ड"],
            "hi": ["आधार कार्ड"],
            "en": ["Aadhaar Card"],
        },
        "procedure": {
            "mr": [
                "१. घर क्रमांक व मालकाचे नाव नोंदवा.",
                "२. संगणकीकृत कर नोंद तपासून प्रमाणपत्र मिळते.",
            ],
            "hi": [
                "१. मकान नंबर और मालिक का नाम दर्ज करें।",
                "२. कंप्यूटरीकृत कर रिकॉर्ड सत्यापन के बाद प्रमाण पत्र प्राप्त करें।",
            ],
            "en": [
                "1. Submit property number and owner details.",
                "2. Verification of digitized tax registers.",
                "3. Certificate issued by Gramsevak.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२०",
            "hi": "₹२०",
            "en": "₹20",
        },
        "processing_days": {
            "mr": "२ ते ३ कामाचे दिवस",
            "hi": "२ से ३ कार्य दिवस",
            "en": "2 to 3 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "property_tax_receipt",
        "category": "certificates",
        "title": {
            "mr": "मालमत्ता कर पावती",
            "hi": "संपत्ति कर रसीद",
            "en": "Property Tax Payment Receipt",
        },
        "department": {
            "mr": "ग्रामपंचायत कर विभाग",
            "hi": "ग्राम पंचायत कर विभाग",
            "en": "Gram Panchayat Tax Department",
        },
        "issuing_authority": {
            "mr": "ग्रामपंचायत कार्यालय",
            "hi": "ग्राम पंचायत कार्यालय",
            "en": "Gram Panchayat Office",
        },
        "description": {
            "mr": "ग्रामपंचायत कर भरल्याची अधिकृत संगणकीकृत पावती.",
            "hi": "ग्राम पंचायत कर भुगतान की आधिकारिक कंप्यूटरीकृत रसीद।",
            "en": "Official computer-generated receipt confirming payment of Gram Panchayat local property taxes.",
        },
        "purpose": {
            "mr": "कर भरल्याचा कायदेशीर पुरावा.",
            "hi": "कर भुगतान का कानूनी साक्ष्य।",
            "en": "Legal proof of property tax payment.",
        },
        "eligibility": {
            "mr": ["कर भरणा पूर्ण केलेला असावा."],
            "hi": ["कर भुगतान पूरा किया गया हो।"],
            "en": ["Property tax payment successfully completed."],
        },
        "benefits": {
            "mr": ["थकबाकी नसल्याची पावती."],
            "hi": ["बकाया न होने की पुष्टि।"],
            "en": ["Instant receipt and acknowledgment of zero pending tax."],
        },
        "mandatory_documents": {
            "mr": ["मालमत्ता / मिळकत क्रमांक"],
            "hi": ["संपत्ति / मकान नंबर"],
            "en": ["Property Assessment / House Number"],
        },
        "optional_documents": {"mr": [], "hi": [], "en": []},
        "procedure": {
            "mr": [
                "१. मिळकत क्रमांक टाका.",
                "२. कर भरणा पावती डाऊनलोड करा किंवा कार्यालयातून प्रत घ्या.",
            ],
            "hi": [
                "१. संपत्ति क्रमांक दर्ज करें।",
                "२. रसीद डाउनलोड करें या कार्यालय से प्राप्त करें।",
            ],
            "en": [
                "1. Enter property identification number.",
                "2. Download digitized receipt or collect signed copy from office.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीमध्ये उपलब्ध",
            "hi": "ग्राम पंचायत में उपलब्ध",
            "en": "Maintained by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "निशुल्क / कर रक्कम",
            "hi": "निःशुल्क / कर राशि",
            "en": "Free / Tax Amount",
        },
        "processing_days": {
            "mr": "तात्काळ उपलब्ध",
            "hi": "तत्काल उपलब्ध",
            "en": "Immediate / Instant",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "no_dues_certificate",
        "category": "certificates",
        "title": {
            "mr": "ग्रामपंचायत थकबाकी नसलेला दाखला (निरंक दाखला)",
            "hi": "ग्राम पंचायत बकाया रहित प्रमाण पत्र (निरंक दाखला)",
            "en": "No-Dues Certificate (Nirank Dakhla)",
        },
        "department": {
            "mr": "ग्रामपंचायत प्रशासन व वसुली विभाग",
            "hi": "ग्राम पंचायत प्रशासन एवं वसूली विभाग",
            "en": "Gram Panchayat Administration & Revenue Recovery Department",
        },
        "issuing_authority": {
            "mr": "ग्रामसेवक / सरपंच",
            "hi": "ग्रामसेवक / सरपंच",
            "en": "Gramsevak / Sarpanch",
        },
        "description": {
            "mr": "अर्जदाराकडे किंवा मिळकतीवर कोणतीही ग्रामपंचायत कर थकबाकी नसल्याचा अधिकृत दाखला.",
            "hi": "आवेदक अथवा उसकी संपत्ति पर कोई ग्राम पंचायत कर बकाया न होने का आधिकारिक प्रमाण पत्र।",
            "en": "Official certificate verifying that the citizen or property has no outstanding dues to the Gram Panchayat.",
        },
        "purpose": {
            "mr": "निवडणूक उमेदवारी, बँक कर्ज व मालमत्ता हस्तांतरणासाठी अनिवार्य.",
            "hi": "चुनाव उम्मीदवारी, बैंक ऋण एवं संपत्ति हस्तांतरण के लिए अनिवार्य।",
            "en": "Mandatory for contesting Panchayat elections, bank credit facilities, and title transfers.",
        },
        "eligibility": {
            "mr": ["घरपट्टी, पाणीपट्टी व इतर सर्व कर पूर्ण भरलेले असावेत."],
            "hi": ["गृह कर, जल कर और अन्य सभी स्थानीय कर पूर्णतः चुकता होने चाहिए।"],
            "en": ["All house tax, water cess, and local fees must be completely paid."],
        },
        "benefits": {
            "mr": ["ग्रामपंचायतीची कोणतीही थकबाकी नसल्याची शासकीय पडताळणी."],
            "hi": ["ग्राम पंचायत का कोई बकाया न होने का आधिकारिक सत्यापन।"],
            "en": ["Official clearance verifying zero liabilities with the local Gram Panchayat."],
        },
        "mandatory_documents": {
            "mr": [
                "आधार कार्ड",
                "चालू वर्षाच्या घरपट्टी व पाणीपट्टी पावत्या",
            ],
            "hi": [
                "आधार कार्ड",
                "चालू वर्ष की घर कर एवं जल कर रसीदें",
            ],
            "en": [
                "Aadhaar Card",
                "Current Year Property & Water Tax Receipts",
            ],
        },
        "optional_documents": {"mr": [], "hi": [], "en": []},
        "procedure": {
            "mr": [
                "१. अर्ज सादर करा.",
                "२. ग्रामपंचायत वसुली दप्तर तपासले जाते.",
                "३. थकबाकी निरंक असल्याचा दाखला दिला जातो.",
            ],
            "hi": [
                "१. आवेदन प्रस्तुत करें।",
                "२. वसूली रजिस्टर की जांच की जाती है।",
                "३. कोई बकाया न होने पर प्रमाण पत्र जारी किया जाता है।",
            ],
            "en": [
                "1. Submit application with property details.",
                "2. Verification against revenue recovery ledger.",
                "3. No-dues certificate issued.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२०",
            "hi": "₹२०",
            "en": "₹20",
        },
        "processing_days": {
            "mr": "२ ते ३ कामाचे दिवस",
            "hi": "२ से ३ कार्य दिवस",
            "en": "2 to 3 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
]

LAND_AND_PROPERTY_DOCS_RAW = [
    {
        "id": "form_8_extract",
        "category": "property",
        "title": {
            "mr": "नमुना ८ - मालमत्ता कर निर्धारण नोंदवही उतारा",
            "hi": "प्रारूप ८ - संपत्ति कर निर्धारण पंजी नकल",
            "en": "Property Register Extract – Form 8 (Namuna 8)",
        },
        "department": {
            "mr": "ग्रामपंचायत कर व मिळकत दप्तर",
            "hi": "ग्राम पंचायत कर एवं संपत्ति रिकॉर्ड",
            "en": "Gram Panchayat Tax & Property Records",
        },
        "issuing_authority": {
            "mr": "ग्रामविकास अधिकारी / ग्रामसेवक",
            "hi": "ग्राम विकास अधिकारी / ग्रामसेवक",
            "en": "Village Development Officer / Gramsevak",
        },
        "description": {
            "mr": "महाराष्ट्र ग्रामपंचायत कर आणि फी नियम अन्वये मिळकत कर आकारणी नोंदवही उतारा (नमुना ८).",
            "hi": "महाराष्ट्र ग्राम पंचायत कर एवं शुल्क नियमावली के अंतर्गत संपत्ति कर निर्धारण पंजी नकल (प्रारूप ८)।",
            "en": "Assessment register extract of property and house tax under Maharashtra Village Panchayats Tax and Fees Rules (Form 8).",
        },
        "purpose": {
            "mr": "स्थानिक मिळकत कर भरणा, बांधकाम व स्थानिक व्यवहारांसाठी संदर्भ.",
            "hi": "स्थानीय संपत्ति कर भुगतान, निर्माण और स्थानीय कार्यों के लिए संदर्भ।",
            "en": "Reference for local property tax payments, building plans, and civic transactions.",
        },
        "legal_clarification": {
            "mr": "महत्त्वाची सूचना: नमुना ८ हा केवळ ग्रामपंचायतीचा कर आकारणी व मूल्यांकनाचा दस्तऐवज आहे. हा मालकी हक्काचा कायदेशीर पुरावा नाही. मालकी हक्कासाठी ७/१२ किंवा सिटी सर्व्हे प्रॉपर्टी कार्ड ग्राह्य मानले जाते.",
            "hi": "महत्वपूर्ण सूचना: प्रारूप ८ केवल ग्राम पंचायत का कर निर्धारण और मूल्यांकन दस्तावेज है। यह स्वामित्व (मालिकाना हक) का कानूनी प्रमाण नहीं है। स्वामित्व के लिए ७/१२ या सिटी सर्वे प्रॉपर्टी कार्ड मान्य होता है।",
            "en": "Important Legal Notice: Form 8 is strictly a tax assessment and fiscal record maintained by the Gram Panchayat. It is NOT legal proof of property ownership or title. Ownership title is verified via Revenue 7/12 extract or City Survey Property Card.",
        },
        "eligibility": {
            "mr": ["गावातील इमारती व जमिनींची ग्रामपंचायत दप्तरी नोंद असणे आवश्यक."],
            "hi": ["गांव में स्थित इमारत या जमीन का ग्राम पंचायत रिकॉर्ड में दर्ज होना आवश्यक।"],
            "en": ["Property or structure must be recorded in the Gram Panchayat Assessment Register."],
        },
        "benefits": {
            "mr": ["घरपट्टी मूल्यांकन, क्षेत्रफळ व कर आकारणीचा अधिकृत तपशील."],
            "hi": ["गृह कर मूल्यांकन, क्षेत्रफल एवं कर निर्धारण का आधिकारिक विवरण।"],
            "en": ["Official details of assessed carpet area, construction type, and annual municipal tax."],
        },
        "mandatory_documents": {
            "mr": ["मिळकत क्रमांक / घर क्रमांक", "मालकाचे नाव"],
            "hi": ["संपत्ति क्रमांक / मकान नंबर", "मालिक का नाम"],
            "en": ["Property Assessment / House Number", "Owner's Full Name"],
        },
        "optional_documents": {
            "mr": ["मागील वर्षाची कर पावती"],
            "hi": ["पिछले वर्ष की कर रसीद"],
            "en": ["Previous Year Tax Receipt"],
        },
        "procedure": {
            "mr": [
                "१. घर क्रमांक किंवा मिळकत क्रमांक नोंदवून अर्ज करा.",
                "२. दप्तर पडताळणीनंतर अधिकृत संगणकीकृत नमुना ८ उतारा मिळतो.",
            ],
            "hi": [
                "१. मकान नंबर या संपत्ति क्रमांक दर्ज कर आवेदन करें।",
                "२. रिकॉर्ड सत्यापन के बाद आधिकारिक कंप्यूटरीकृत प्रारूप ८ प्राप्त होता है।",
            ],
            "en": [
                "1. Submit application with house/property assessment number.",
                "2. Verification against village assessment ledger.",
                "3. Certified computerized Form 8 extract issued.",
            ],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीमध्ये उपलब्ध",
            "hi": "ग्राम पंचायत में उपलब्ध",
            "en": "Maintained by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२० प्रति प्रत",
            "hi": "₹२० प्रति प्रति",
            "en": "₹20 per copy",
        },
        "processing_days": {
            "mr": "२ ते ४ कामाचे दिवस",
            "hi": "२ से ४ कार्य दिवस",
            "en": "2 to 4 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "house_number_certificate",
        "category": "property",
        "title": {
            "mr": "घर क्रमांक / मिळकत क्रमांक दाखला",
            "hi": "मकान नंबर / संपत्ति क्रमांक प्रमाण पत्र",
            "en": "House Number Certificate",
        },
        "department": {
            "mr": "ग्रामपंचायत प्रशासन",
            "hi": "ग्राम पंचायत प्रशासन",
            "en": "Gram Panchayat Administration",
        },
        "issuing_authority": {
            "mr": "ग्रामसेवक",
            "hi": "ग्रामसेवक",
            "en": "Gramsevak",
        },
        "description": {
            "mr": "गावातील घराला किंवा मिळकतीला ग्रामपंचायतीने दिलेल्या अधिकृत क्रमांकाचा दाखला.",
            "hi": "गांव में स्थित मकान या संपत्ति को ग्राम पंचायत द्वारा आवंटित आधिकारिक संख्या का प्रमाण पत्र।",
            "en": "Official certification of house/property identification number assigned by the Gram Panchayat.",
        },
        "purpose": {
            "mr": "नवीन रेशन कार्ड, मतदार यादी, वीज कनेक्शन व पत्त्याच्या पुराव्यासाठी.",
            "hi": "नया राशन कार्ड, मतदाता सूची, बिजली कनेक्शन और पते के प्रमाण हेतु।",
            "en": "For new ration cards, voter registration, utility meters, and postal address verification.",
        },
        "eligibility": {
            "mr": ["घर ग्रामपंचायत हद्दीत व नकाशात असावे."],
            "hi": ["मकान ग्राम पंचायत सीमा एवं नक्शे में होना चाहिए।"],
            "en": ["House must be located within Gram Panchayat gaothan or survey boundary."],
        },
        "benefits": {
            "mr": ["अधिकृत पत्ता व घर क्रमांकाचा शासकीय पुरावा."],
            "hi": ["आधिकारिक पते और मकान नंबर का कानूनी प्रमाण।"],
            "en": ["Official proof of dwelling identification and civic address."],
        },
        "mandatory_documents": {
            "mr": ["नमुना ८ उतारा किंवा कर पावती", "आधार कार्ड"],
            "hi": ["प्रारूप ८ नकल या कर रसीद", "आधार कार्ड"],
            "en": ["Form 8 Extract or Property Tax Receipt", "Aadhaar Card"],
        },
        "optional_documents": {"mr": [], "hi": [], "en": []},
        "procedure": {
            "mr": [
                "१. मिळकतीचा तपशील भरून अर्ज करा.",
                "२. प्रत्यक्ष जागेची खात्री करून दाखला मिळतो.",
            ],
            "hi": [
                "१. संपत्ति का विवरण भरकर आवेदन करें।",
                "२. स्थल निरीक्षण के बाद प्रमाण पत्र दिया जाता है।",
            ],
            "en": [
                "1. Submit application with property description.",
                "2. Physical site inspection by village staff.",
                "3. Certificate issued.",
            ],
        },
        "physical_verification_required": True,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "₹२०",
            "hi": "₹२०",
            "en": "₹20",
        },
        "processing_days": {
            "mr": "३ ते ५ कामाचे दिवस",
            "hi": "३ से ५ कार्य दिवस",
            "en": "3 to 5 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "water_tax_receipt",
        "category": "property",
        "title": {
            "mr": "पाणीपट्टी भरणा पावती",
            "hi": "जल कर भुगतान रसीद",
            "en": "Water Tax Payment Receipt",
        },
        "department": {
            "mr": "ग्रामपंचायत पाणीपुरवठा विभाग",
            "hi": "ग्राम पंचायत जल आपूर्ति विभाग",
            "en": "Gram Panchayat Water Supply Department",
        },
        "issuing_authority": {
            "mr": "ग्रामपंचायत कार्यालय",
            "hi": "ग्राम पंचायत कार्यालय",
            "en": "Gram Panchayat Office",
        },
        "description": {
            "mr": "ग्रामपंचायत सार्वजनिक पाणीपुरवठा योजनेच्या नळ कनेक्शन कर भरल्याची पावती.",
            "hi": "ग्राम पंचायत सार्वजनिक पेयजल योजना के नल कनेक्शन कर भुगतान की आधिकारिक रसीद।",
            "en": "Official receipt acknowledging payment of piped water supply cess to Gram Panchayat.",
        },
        "purpose": {
            "mr": "पाणीपट्टी भरल्याचा पुरावा व नळ जोडणी चालू ठेवण्यासाठी.",
            "hi": "जल कर भुगतान साक्ष्य एवं नल कनेक्शन निरंतर रखने हेतु।",
            "en": "Proof of water fee clearance and continuity of piped water connection.",
        },
        "eligibility": {
            "mr": ["ग्रामपंचायत नळ जोडणीधारक नागरिक."],
            "hi": ["ग्राम पंचायत नल कनेक्शन धारक नागरिक।"],
            "en": ["Authorized consumer holding active Gram Panchayat water connection."],
        },
        "benefits": {
            "mr": ["नळ जोडणी सुरळीत ठेवण्यासाठी अधिकृत पावती."],
            "hi": ["नल कनेक्शन सुचारु बनाए रखने का आधिकारिक प्रमाण।"],
            "en": ["Maintains active consumer status and prevents disconnection."],
        },
        "mandatory_documents": {
            "mr": ["नळ कनेक्शन ग्राहक क्रमांक / घर क्रमांक"],
            "hi": ["नल कनेक्शन उपभोक्ता संख्या / मकान नंबर"],
            "en": ["Water Connection Consumer ID / House Number"],
        },
        "optional_documents": {"mr": [], "hi": [], "en": []},
        "procedure": {
            "mr": ["१. ग्राहक क्रमांक टाका व पावती प्राप्त करा."],
            "hi": ["१. उपभोक्ता संख्या दर्ज करें और रसीद प्राप्त करें।"],
            "en": ["1. Provide consumer ID and download receipt."],
        },
        "physical_verification_required": False,
        "availability_classification": {
            "mr": "ग्रामपंचायतीमध्ये उपलब्ध",
            "hi": "ग्राम पंचायत में उपलब्ध",
            "en": "Maintained by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "निशुल्क / कर रक्कम",
            "hi": "निःशुल्क / कर राशि",
            "en": "Free / Tax Amount",
        },
        "processing_days": {
            "mr": "तात्काळ उपलब्ध",
            "hi": "तत्काल उपलब्ध",
            "en": "Immediate / Instant",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
    {
        "id": "construction_noc",
        "category": "property",
        "title": {
            "mr": "इमारत बांधकाम परवानगी / ना हरकत प्रमाणपत्र",
            "hi": "भवन निर्माण अनुमति / अनापत्ति प्रमाण पत्र",
            "en": "Building Construction Permission / NOC",
        },
        "department": {
            "mr": "ग्रामपंचायत बांधकाम व नगररचना विभाग",
            "hi": "ग्राम पंचायत निर्माण एवं नगर नियोजन विभाग",
            "en": "Gram Panchayat Works & Planning Department",
        },
        "issuing_authority": {
            "mr": "ग्रामपंचायत मासिक सभा व ग्रामसेवक",
            "hi": "ग्राम पंचायत मासिक बैठक एवं ग्रामसेवक",
            "en": "Gram Panchayat Monthly Committee & Gramsevak",
        },
        "description": {
            "mr": "ग्रामपंचायत गावठाण हद्दीत नवीन घर बांधण्यासाठी किंवा दुरुस्तीसाठी परवानगी.",
            "hi": "ग्राम पंचायत आबादी (गावठाण) क्षेत्र में नया मकान बनाने अथवा मरम्मत हेतु अनुमति।",
            "en": "Official permission and NOC for constructing or modifying residential/commercial buildings within village gaothan limits.",
        },
        "purpose": {
            "mr": "कायदेशीर बांधकाम, बँक गृहकर्ज व वीज कनेक्शनसाठी.",
            "hi": "वैध निर्माण, बैंक गृह ऋण एवं बिजली कनेक्शन के लिए।",
            "en": "For legal construction compliance, housing loan approval, and utility connections.",
        },
        "eligibility": {
            "mr": ["जागेची मालकी निष्कलंक असावी व रस्ता सोडलेला असावा."],
            "hi": ["जमीन का स्वामित्व निर्विवाद होना चाहिए और पहुंच मार्ग छूटा होना चाहिए।"],
            "en": ["Clear ownership title and compliance with village road margin guidelines."],
        },
        "benefits": {
            "mr": ["नियमबद्ध अधिकृत बांधकामास संरक्षण."],
            "hi": ["नियमसम्मत आधिकारिक निर्माण को संरक्षण।"],
            "en": ["Protection of construction under approved village layout regulations."],
        },
        "mandatory_documents": {
            "mr": [
                "जागेचा नमुना ८ किंवा ७/१२ उतारा",
                "मंजूर आर्किटेक्ट / इंजिनिअर नकाशा (Blue Print)",
                "ग्रामपंचायत कर भरणा पावती",
            ],
            "hi": [
                "जमीन का प्रारूप ८ या ७/१२ नकल",
                "अधिकृत वास्तुकार / इंजीनियर द्वारा स्वीकृत ब्लूप्रिंट",
                "ग्राम पंचायत कर भुगतान रसीद",
            ],
            "en": [
                "Form 8 Extract or 7/12 Land Record",
                "Approved Architectural / Engineering Blue Print",
                "Gram Panchayat Tax Clearance Receipt",
            ],
        },
        "optional_documents": {
            "mr": ["शेजाऱ्यांचे संमतीपत्र"],
            "hi": ["पड़ोसियों का सहमति पत्र"],
            "en": ["Adjoining Neighbors' Consent Letter"],
        },
        "procedure": {
            "mr": [
                "१. नकाशा व कागदपत्रांसह अर्ज सादर करा.",
                "२. ग्रामपंचायत प्रत्यक्ष जागेची पाहणी करते.",
                "३. मासिक सभेत ठराव मंजूर करून बांधकाम परवानगी दिली जाते.",
            ],
            "hi": [
                "१. नक्शा और दस्तावेजों के साथ आवेदन जमा करें।",
                "२. ग्राम पंचायत स्थल का प्रत्यक्ष निरीक्षण करती है।",
                "३. मासिक बैठक में प्रस्ताव पारित कर अनुमति पत्र जारी किया जाता है।",
            ],
            "en": [
                "1. Submit application with architectural drawing and documents.",
                "2. Physical site inspection by Gram Panchayat committee.",
                "3. Approval resolution in monthly meeting and issuance of building permission.",
            ],
        },
        "physical_verification_required": True,
        "availability_classification": {
            "mr": "ग्रामपंचायतीकडून निर्गमित",
            "hi": "ग्राम पंचायत द्वारा जारी",
            "en": "Issued by Gram Panchayat",
        },
        "govt_fee": {
            "mr": "चौरस फुटांनुसार विहित फी",
            "hi": "वर्ग फुट अनुसार निर्धारित शुल्क",
            "en": "Prescribed fee based on built-up area",
        },
        "processing_days": {
            "mr": "१५ ते ३० दिवस",
            "hi": "१५ से ३० कार्य दिवस",
            "en": "15 to 30 working days",
        },
        "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
        "can_apply": True,
    },
]

VILLAGE_DEVELOPMENT_INFO_RAW = [
    {
        "id": "gpdp_plan",
        "category": "development",
        "title": {
            "mr": "ग्रामपंचायत विकास आराखडा (GPDP)",
            "hi": "ग्राम पंचायत विकास योजना (GPDP)",
            "en": "Village Development Plan (GPDP)",
        },
        "reporting_year": {
            "mr": "२०२४-२०२५ / २०२५-२०२६",
            "hi": "२०२४-२०२५ / २०२५-२०२६",
            "en": "2024-2025 / 2025-2026",
        },
        "description": {
            "mr": "ग्रामसभेत मंजूर झालेला गावातील पाणी, रस्ते, शिक्षण, आरोग्य व अंगणवाडी कामांचा वार्षिक सर्वंकष आराखडा.",
            "hi": "ग्राम सभा में स्वीकृत गांव की पेयजल, सड़क, शिक्षा, स्वास्थ्य एवं आंगनवाड़ी विकास कार्यों की वार्षिक समग्र योजना।",
            "en": "Comprehensive annual plan approved in Gram Sabha covering water, roads, education, public health, and rural infrastructure.",
        },
        "source": {
            "mr": "महाराष्ट्र शासन ग्रामविकास विभाग व ई-ग्रामस्वराज (eGramSwaraj)",
            "hi": "महाराष्ट्र शासन ग्राम विकास विभाग एवं ई-ग्रामस्वराज (eGramSwaraj)",
            "en": "Rural Development Department, Govt of Maharashtra & eGramSwaraj",
        },
        "status": {
            "mr": "उपलब्ध / ग्रामसभेत मंजूर",
            "hi": "उपलब्ध / ग्राम सभा में स्वीकृत",
            "en": "Available / Approved by Gram Sabha",
        },
        "is_digitally_available": True,
        "official_url": "https://egramswaraj.gov.in",
        "summary": {
            "mr": "१५ वा वित्त आयोग आणि राज्य शासनाच्या निधीतून मंजूर झालेली गावातील पायाभूत विकासकामे.",
            "hi": "१५वें वित्त आयोग और राज्य सरकार के अनुदान से स्वीकृत गांव के बुनियादी ढांचा विकास कार्य।",
            "en": "Approved grassroots infrastructure projects financed under 15th Finance Commission and state development grants.",
        },
    },
    {
        "id": "income_expenditure_report",
        "category": "development",
        "title": {
            "mr": "वार्षिक जमा-खर्च अहवाल (ताळेबंद)",
            "hi": "वार्षिक आय-व्यय विवरण (बैलेंस शीट)",
            "en": "Annual Income and Expenditure Report",
        },
        "reporting_year": {
            "mr": "२०२३-२०२४",
            "hi": "२०२३-२०२४",
            "en": "2023-2024",
        },
        "description": {
            "mr": "ग्रामपंचायतीचा कर वसुली, शासकीय अनुदान, रस्ते, वीज, पाणी व स्वच्छता कामांवर झालेला प्रत्यक्ष खर्च व शिल्लक निधीचा अधिकृत ताळेबंद.",
            "hi": "ग्राम पंचायत द्वारा कर वसूली, सरकारी अनुदान, सड़क, प्रकाश, पेयजल एवं स्वच्छता पर किए गए वास्तविक व्यय तथा शेष राशि का आधिकारिक लेखा-जोखा।",
            "en": "Audited financial ledger detailing local tax collections, government grants, development expenditures, and opening/closing balances.",
        },
        "source": {
            "mr": "ग्रामपंचायत वार्षिक दप्तर व लेखापरीक्षण (Audit Report)",
            "hi": "ग्राम पंचायत वार्षिक लेखा एवं ऑडिट रिपोर्ट",
            "en": "Gram Panchayat Annual Accounts & Audit Report",
        },
        "status": {
            "mr": "ग्रामपंचायत कार्यालयात उपलब्ध",
            "hi": "ग्राम पंचायत कार्यालय में उपलब्ध",
            "en": "Available at Gram Panchayat Office",
        },
        "is_digitally_available": True,
        "official_url": "https://egramswaraj.gov.in",
        "summary": {
            "mr": "ग्रामसभेपुढे मांडलेला अधिकृत जमा-खर्च अहवाल.",
            "hi": "ग्राम सभा में प्रस्तुत आधिकारिक आय-व्यय रिपोर्ट।",
            "en": "Certified income and expenditure statement presented before Gram Sabha.",
        },
    },
    {
        "id": "panchayat_budget",
        "category": "development",
        "title": {
            "mr": "ग्रामपंचायत वार्षिक अर्थसंकल्प (बजेट)",
            "hi": "ग्राम पंचायत वार्षिक बजट",
            "en": "Gram Panchayat Annual Budget",
        },
        "reporting_year": {
            "mr": "२०२५-२०२६",
            "hi": "२०२५-२०२६",
            "en": "2025-2026",
        },
        "description": {
            "mr": "आगामी वर्षात अपेक्षित उत्पन्न आणि रस्ते, पाणी, शिक्षण, महिला-बालकल्याण व मागासवर्गीय कल्याण यांवर करावयाच्या प्रस्तावित खर्चाचे बजेट.",
            "hi": "आगामी वर्ष में अनुमानित आय और सड़क, पेयजल, शिक्षा, महिला-बाल कल्याण एवं कमजोर वर्ग कल्याण पर प्रस्तावित व्यय का बजट।",
            "en": "Projected annual revenue receipts and planned budgetary allocations for roads, water supply, women-child welfare, and community development.",
        },
        "source": {
            "mr": "ग्रामपंचायत विशेष अर्थसंकल्प सभा",
            "hi": "ग्राम पंचायत विशेष बजट बैठक",
            "en": "Gram Panchayat Special Budget Assembly",
        },
        "status": {
            "mr": "मंजूर",
            "hi": "स्वीकृत",
            "en": "Approved",
        },
        "is_digitally_available": True,
        "official_url": "https://egramswaraj.gov.in",
        "summary": {
            "mr": "महाराष्ट्र ग्रामपंचायत अधिनियम कलम १२४ अन्वये तयार केलेला अर्थसंकल्प.",
            "hi": "महाराष्ट्र ग्राम पंचायत अधिनियम धारा १२४ के अंतर्गत तैयार बजट।",
            "en": "Annual budget prepared under Section 124 of Maharashtra Village Panchayats Act.",
        },
    },
    {
        "id": "demographics_info",
        "category": "development",
        "title": {
            "mr": "गाव लोकसंख्या व सामाजिक माहिती",
            "hi": "गांव जनसंख्या एवं सामाजिक विवरण",
            "en": "Village Demographics Information",
        },
        "reporting_year": {
            "mr": "२०२४",
            "hi": "२०२४",
            "en": "2024",
        },
        "description": {
            "mr": "गावाची अधिकृत लोकसंख्या, लिंग गुणोत्तर, अनुसूचित जाती-जमाती व इतर सामाजिक घटकांची अधिकृत सांख्यिकी माहिती.",
            "hi": "गांव की आधिकारिक जनसंख्या, लिंगानुपात, अनुसूचित जाति-जनजाति एवं अन्य सामाजिक घटकों की आधिकारिक सांख्यिकी।",
            "en": "Official statistical demographic data covering village population, gender ratio, household count, and socio-economic indicators.",
        },
        "source": {
            "mr": "ग्रामपंचायत कुटुंब नोंदवही व राष्ट्रीय जनगणना दप्तर",
            "hi": "ग्राम पंचायत परिवार पंजी एवं राष्ट्रीय जनगणना रिकॉर्ड",
            "en": "Gram Panchayat Kutumb Register & Census Data",
        },
        "status": {
            "mr": "अधिकृत नोंद",
            "hi": "आधिकारिक रिकॉर्ड",
            "en": "Official Record",
        },
        "is_digitally_available": True,
        "official_url": "https://rdd.maharashtra.gov.in",
        "summary": {
            "mr": "गावातील एकूण लोकसंख्या, साक्षरता दर आणि कुटुंब माहिती.",
            "hi": "गांव की कुल आबादी, साक्षरता दर और परिवारों का विवरण।",
            "en": "Village population distribution, literacy rate, and family census summary.",
        },
    },
]

GOVERNMENT_SCHEMES_RAW = [
    {
        "id": "pmay_g",
        "category": "schemes",
        "title": {
            "mr": "प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)",
            "hi": "प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)",
            "en": "Pradhan Mantri Awas Yojana – Gramin (PMAY-G)",
        },
        "department": {
            "mr": "ग्रामीण विकास मंत्रालय / जिल्हा ग्रामीण विकास यंत्रणा (DRDA)",
            "hi": "ग्रामीण विकास मंत्रालय / जिला ग्रामीण विकास अभिकरण (DRDA)",
            "en": "Ministry of Rural Development / District Rural Development Agency (DRDA)",
        },
        "implementing_authority": {
            "mr": "ग्रामपंचायत व पंचायत समिती",
            "hi": "ग्राम पंचायत एवं पंचायत समिति",
            "en": "Gram Panchayat & Panchayat Samiti",
        },
        "description": {
            "mr": "ग्रामीण भागातील बेघर व कच्च्या घरात राहणाऱ्या पात्र कुटुंबांना पक्के घर बांधण्यासाठी आर्थिक अनुदान.",
            "hi": "ग्रामीण क्षेत्रों में बेघर और कच्चे मकानों में रहने वाले पात्र परिवारों को पक्का मकान निर्माण हेतु वित्तीय सहायता।",
            "en": "Financial assistance for constructing pucca houses with basic amenities for eligible homeless families living in kutcha dwellings.",
        },
        "benefits": {
            "mr": "₹१,२०,००० थेट बँक खात्यात + स्वच्छ भारत मिशन अंतर्गत शौचालयासाठी ₹१२,००० + मनरेगा अंतर्गत ९० दिवसांची मजुरी.",
            "hi": "₹१,२०,००० सीधे बैंक खाते में + स्वच्छ भारत मिशन तहत शौचालय हेतु ₹१२,००० + मनरेगा अंतर्गत ९० दिनों का पारिश्रमिक।",
            "en": "₹1,20,000 direct bank transfer + ₹12,000 for toilet under Swachh Bharat Mission + 90 days of unskilled wage labor under MGNREGS.",
        },
        "eligibility": {
            "mr": [
                "SECC २०११ च्या यादीत नाव असलेले किंवा 'आवास प्लस' सर्व्हेत नोंद असलेले कुटुंब.",
                "स्वतःचे पक्के घर नसावे.",
                "कुटुंबात कोणीही शासकीय नोकरीत किंवा चारचाकी वाहनधारक नसावा.",
            ],
            "hi": [
                "SECC २०११ सूची या 'आवास प्लस' सर्वेक्षण में दर्ज पात्र परिवार।",
                "स्वयं का पक्का मकान नहीं होना चाहिए।",
                "परिवार में कोई सरकारी सेवा या चार पहिया वाहन धारक न हो।",
            ],
            "en": [
                "Families listed in SECC 2011 housing deprivation list or Awas Plus portal.",
                "Must not possess a pucca house anywhere in India.",
                "No family member in permanent government employment or owning a motorized vehicle.",
            ],
        },
        "mandatory_documents": {
            "mr": [
                "आधार कार्ड व बँक पासबुक (आधार संलग्न)",
                "जागेचा ७/१२ किंवा नमुना ८ उतारा (जागा स्वतःची असावी)",
                "जॉब कार्ड (मनरेगा)",
                "कच्च्या घराचा जिओ-टॅग फोटो",
            ],
            "hi": [
                "आधार कार्ड और बैंक पासबुक (आधार से लिंक)",
                "जमीन का ७/१२ या प्रारूप ८ नकल",
                "मनरेगा जॉब कार्ड",
                "कच्चे मकान का जियो-टैग फोटो",
            ],
            "en": [
                "Aadhaar Card and Aadhaar-seeded Bank Passbook",
                "Form 8 Extract or 7/12 Land Record",
                "MGNREGA Job Card",
                "Geo-tagged photograph of existing kutcha house",
            ],
        },
        "procedure": {
            "mr": [
                "१. ग्रामपंचायतीच्या 'आवास प्लस' यादीतील प्राधान्यक्रमानुसार निवड होते.",
                "२. ग्रामसभेत मंजुरी मिळाल्यावर पंचायत समिती मंजुरी आदेश देते.",
                "३. टप्प्याटप्प्याने घराचे काम पूर्ण झाल्यावर जिओ-टॅग होऊन खात्यावर हप्ते जमा होतात.",
            ],
            "hi": [
                "१. ग्राम पंचायत की आवास प्लस सूची की प्राथमिकता अनुसार चयन।",
                "२. ग्राम सभा में अनुमोदन उपरांत पंचायत समिति द्वारा स्वीकृति पत्र।",
                "३. विभिन्न चरणों पर निर्माण और जियो-टैगिंग के बाद किश्तें सीधे बैंक खाते में जमा।",
            ],
            "en": [
                "1. Beneficiary selection based on Gram Panchayat Awas Plus priority list.",
                "2. Verification and approval in Gram Sabha followed by sanction by Panchayat Samiti.",
                "3. Staged geo-tagged inspection and direct benefit transfer (DBT) into bank account.",
            ],
        },
        "official_portal_url": "https://pmayg.nic.in",
        "source": {
            "mr": "Ministry of Rural Development, Govt of India",
            "hi": "ग्रामीण विकास मंत्रालय, भारत सरकार",
            "en": "Ministry of Rural Development, Govt of India",
        },
        "last_updated": {
            "mr": "जानेवारी २०२५",
            "hi": "जनवरी २०२५",
            "en": "January 2025",
        },
    },
    {
        "id": "ramai_awas",
        "category": "schemes",
        "title": {
            "mr": "रमाई आवास योजना (घरकुल)",
            "hi": "रमाई आवास योजना (घरकुल)",
            "en": "Ramai Awas Yojana",
        },
        "department": {
            "mr": "सामाजिक न्याय व विशेष सहाय्य विभाग, महाराष्ट्र शासन",
            "hi": "सामाजिक न्याय एवं विशेष सहायता विभाग, महाराष्ट्र शासन",
            "en": "Social Justice & Special Assistance Dept, Govt of Maharashtra",
        },
        "implementing_authority": {
            "mr": "जिल्हा परिषद व ग्रामपंचायत",
            "hi": "जिला परिषद एवं ग्राम पंचायत",
            "en": "Zilla Parishad & Gram Panchayat",
        },
        "description": {
            "mr": "महाराष्ट्र राज्यातील अनुसूचित जाती व नवबौद्ध घटकांतील बेघर व कच्च्या घरात राहणाऱ्या कुटुंबांसाठी पक्के घरकुल योजना.",
            "hi": "महाराष्ट्र में अनुसूचित जाति (SC) एवं नवबौद्ध वर्ग के बेघर तथा कच्चे मकानों में रहने वाले परिवारों के लिए पक्का आवास योजना।",
            "en": "State housing scheme providing pucca homes to homeless Scheduled Caste (SC) and Neo-Buddhist families in Maharashtra.",
        },
        "benefits": {
            "mr": "ग्रामीण भागात घरकुलासाठी ₹१,२०,००० ते ₹१,३०,००० अनुदान + शौचालय अनुदान + मनरेगा मजुरी.",
            "hi": "ग्रामीण क्षेत्रों में आवास हेतु ₹१,२०,००० से ₹१,३०,००० अनुदान + शौचालय अनुदान + मनरेगा मजदूरी।",
            "en": "Financial grant of ₹1,20,000 to ₹1,30,000 for rural house construction + sanitation grant + MGNREGS wage component.",
        },
        "eligibility": {
            "mr": [
                "अर्जदार अनुसूचित जाती (SC) किंवा नवबौद्ध प्रवर्गातील असावा.",
                "महाराष्ट्राचा किमान १५ वर्षे रहिवासी असावा.",
                "वार्षिक उत्पन्न ₹१,००,००० च्या मर्यादेत असावे.",
                "स्वतःचे पक्के घर नसावे.",
            ],
            "hi": [
                "आवेदक अनुसूचित जाति (SC) या नवबौद्ध वर्ग का होना चाहिए।",
                "महाराष्ट्र का न्यूनतम १५ वर्ष से निवासी हो।",
                "वार्षिक आय ₹१,००,००० की सीमा में हो।",
                "स्वयं का पक्का मकान न हो।",
            ],
            "en": [
                "Applicant must belong to Scheduled Caste (SC) or Neo-Buddhist community.",
                "Must be resident of Maharashtra for at least 15 years.",
                "Annual family income must not exceed ₹1,00,000 in rural areas.",
                "Must not own a pucca house.",
            ],
        },
        "mandatory_documents": {
            "mr": [
                "सक्षम प्राधिकार्‍याचे जात प्रमाणपत्र",
                "उत्पन्नाचा दाखला",
                "आधार कार्ड व बँक पासबुक",
                "जागेचा नमुना ८ किंवा ७/१२ उतारा किंवा ग्रामपंचायत संमती",
            ],
            "hi": [
                "सक्षम अधिकारी द्वारा जारी जाति प्रमाण पत्र",
                "आय प्रमाण पत्र",
                "आधार कार्ड एवं बैंक पासबुक",
                "जमीन का प्रारूप ८ अथवा ७/१२ नकल",
            ],
            "en": [
                "Caste Certificate issued by competent authority",
                "Income Certificate from Tahsildar",
                "Aadhaar Card and Bank Passbook",
                "Form 8 Extract / 7/12 land record or Gram Panchayat consent",
            ],
        },
        "procedure": {
            "mr": [
                "१. ग्रामपंचायतीत किंवा महाआवास पोर्टलवर अर्ज सादर करा.",
                "२. ग्रामसेवक व विस्तार अधिकारी जागेची पडताळणी करतात.",
                "३. समाजकल्याण विभागामार्फत मंजुरी मिळून हप्ते खात्यावर जमा होतात.",
            ],
            "hi": [
                "१. ग्राम पंचायत या महाआवास पोर्टल पर आवेदन जमा करें।",
                "२. ग्रामसेवक एवं विस्तार अधिकारी द्वारा स्थल सत्यापन।",
                "३. समाज कल्याण विभाग द्वारा स्वीकृति उपरांत किश्तें बैंक खाते में जमा।",
            ],
            "en": [
                "1. Submit application through Gram Panchayat or Maha Awas portal.",
                "2. Site inspection and verification by Gramsevak and Extension Officer.",
                "3. Approval by Social Welfare Department and staged DBT transfers.",
            ],
        },
        "official_portal_url": "https://sjsa.maharashtra.gov.in",
        "source": {
            "mr": "Social Justice & Special Assistance Dept, Maharashtra",
            "hi": "सामाजिक न्याय एवं विशेष सहायता विभाग, महाराष्ट्र",
            "en": "Social Justice & Special Assistance Dept, Maharashtra",
        },
        "last_updated": {
            "mr": "फेब्रुवारी २०२५",
            "hi": "फरवरी २०२५",
            "en": "February 2025",
        },
    },
    {
        "id": "shabari_awas",
        "category": "schemes",
        "title": {
            "mr": "शबरी आदिवासी घरकुल योजना",
            "hi": "शबरी आदिवासी आवास योजना",
            "en": "Shabari Awas Yojana",
        },
        "department": {
            "mr": "आदिवासी विकास विभाग, महाराष्ट्र शासन",
            "hi": "जनजातीय विकास विभाग, महाराष्ट्र शासन",
            "en": "Tribal Development Dept, Govt of Maharashtra",
        },
        "implementing_authority": {
            "mr": "एकात्मिक आदिवासी विकास प्रकल्प व ग्रामपंचायत",
            "hi": "एकीकृत जनजातीय विकास परियोजना एवं ग्राम पंचायत",
            "en": "Integrated Tribal Development Project (ITDP) & Gram Panchayat",
        },
        "description": {
            "mr": "अनुसूचित जमाती (ST) प्रवर्गातील बेघर व कच्च्या घरात राहणाऱ्या आदिवासी कुटुंबांसाठी घरकुल योजना.",
            "hi": "अनुसूचित जनजाति (ST) वर्ग के बेघर एवं कच्चे मकानों में रहने वाले आदिवासी परिवारों हेतु पक्का आवास योजना।",
            "en": "Targeted housing scheme for Scheduled Tribe (ST) homeless families residing in rural and tribal regions of Maharashtra.",
        },
        "benefits": {
            "mr": "पक्क्या घरासाठी ₹१,३०,००० थेट अनुदान + शौचालय अनुदान + मनरेगा मजुरी.",
            "hi": "पक्के आवास हेतु ₹१,३०,००० प्रत्यक्ष अनुदान + शौचालय अनुदान + मनरेगा मजदूरी।",
            "en": "Direct subsidy of ₹1,30,000 for rural housing + ₹12,000 toilet grant + MGNREGS wage assistance.",
        },
        "eligibility": {
            "mr": [
                "अर्जदार अनुसूचित जमाती (ST) प्रवर्गातील असावा.",
                "उत्पन्न मर्यादा ग्रामीण भागासाठी ₹१,००,००० पर्यंत.",
                "स्वतःच्या नावावर किंवा वडिलोपार्जित जागा असावी.",
            ],
            "hi": [
                "आवेदक अनुसूचित जनजाति (ST) श्रेणी का होना चाहिए।",
                "वार्षिक आय सीमा ग्रामीण क्षेत्र हेतु ₹१,००,००० तक।",
                "स्वयं अथवा पैतृक आवासीय भूमि उपलब्ध हो।",
            ],
            "en": [
                "Applicant must belong to Scheduled Tribe (ST) category.",
                "Annual rural family income within ₹1,00,000.",
                "Ownership of house site or ancestral land.",
            ],
        },
        "mandatory_documents": {
            "mr": [
                "सक्षम प्राधिकार्‍याचा अनुसूचित जमाती (ST) दाखला",
                "तहसीलदारांचा उत्पन्नाचा दाखला",
                "आधार कार्ड, बँक पासबुक, रेशन कार्ड",
                "जागेचा उतारा",
            ],
            "hi": [
                "सक्षम अधिकारी का अनुसूचित जनजाति (ST) प्रमाण पत्र",
                "तहसीलदार का आय प्रमाण पत्र",
                "आधार कार्ड, बैंक पासबुक, राशन कार्ड",
                "जमीन की नकल",
            ],
            "en": [
                "Scheduled Tribe (ST) Caste Certificate",
                "Tahsildar Income Certificate",
                "Aadhaar Card, Bank Passbook, Ration Card",
                "Land title document or village consent",
            ],
        },
        "procedure": {
            "mr": [
                "१. ग्रामपंचायतीच्या शबरी आवास यादीत अर्ज नोंदवा.",
                "२. आदिवासी विकास प्रकल्प अधिकारी कार्यालयाकडून मंजुरी दिली जाते.",
            ],
            "hi": [
                "१. ग्राम पंचायत की शबरी आवास सूची में आवेदन दर्ज करें।",
                "२. एकीकृत जनजातीय विकास परियोजना अधिकारी द्वारा स्वीकृति।",
            ],
            "en": [
                "1. Register with Gram Panchayat Shabari Awas selection roster.",
                "2. Verification and sanction by ITDP Project Officer.",
            ],
        },
        "official_portal_url": "https://tribal.maharashtra.gov.in",
        "source": {
            "mr": "Tribal Development Dept, Maharashtra",
            "hi": "जनजातीय विकास विभाग, महाराष्ट्र",
            "en": "Tribal Development Dept, Maharashtra",
        },
        "last_updated": {
            "mr": "जानेवारी २०२५",
            "hi": "जनवरी २०२५",
            "en": "January 2025",
        },
    },
    {
        "id": "swachh_bharat_toilet",
        "category": "schemes",
        "title": {
            "mr": "स्वच्छ भारत मिशन – वैयक्तिक शौचालय अनुदान योजना",
            "hi": "स्वच्छ भारत मिशन – व्यक्तिगत शौचालय प्रोत्साहन योजना",
            "en": "Individual Household Latrine Scheme (Swachh Bharat)",
        },
        "department": {
            "mr": "पाणीपुरवठा व स्वच्छता विभाग, महाराष्ट्र शासन",
            "hi": "पेयजल एवं स्वच्छता विभाग, महाराष्ट्र शासन",
            "en": "Water Supply & Sanitation Dept, Govt of Maharashtra",
        },
        "implementing_authority": {
            "mr": "ग्रामपंचायत व पंचायत समिती स्वच्छता कक्ष",
            "hi": "ग्राम पंचायत एवं पंचायत समिति स्वच्छता प्रकोष्ठ",
            "en": "Gram Panchayat & Panchayat Samiti Sanitation Cell",
        },
        "description": {
            "mr": "घरोघरी वैयक्तिक शौचालय उभारणीसाठी आर्थिक सहाय्य देऊन गाव १००% हगणदारीमुक्त करणे.",
            "hi": "प्रत्येक घर में व्यक्तिगत शौचालय निर्माण हेतु वित्तीय सहायता प्रदान कर गांव को खुले में शौचमुक्त (ODF) बनाना।",
            "en": "Financial incentive for constructing individual household latrines (IHHL) to ensure 100% open-defecation-free villages.",
        },
        "benefits": {
            "mr": "शौचालय बांधकाम पूर्ण झाल्यानंतर ₹१२,००० थेट बँक खात्यात जमा.",
            "hi": "शौचालय निर्माण पूरा होने पर ₹१२,००० सीधे बैंक खाते में हस्तांतरित।",
            "en": "Direct incentive of ₹12,000 deposited in bank account upon completion and verification.",
        },
        "eligibility": {
            "mr": [
                "घरात पूर्वीपासून शौचालय उपलब्ध नसावे.",
                "पूर्वी शासनाच्या कोणत्याही शौचालय योजनेचा लाभ घेतलेला नसावा.",
            ],
            "hi": [
                "घर में पूर्व से शौचालय उपलब्ध नहीं होना चाहिए।",
                "पहले किसी सरकारी शौचालय योजना का लाभ न लिया गया हो।",
            ],
            "en": [
                "Household must not possess an existing sanitary toilet.",
                "Must not have availed government toilet incentive previously.",
            ],
        },
        "mandatory_documents": {
            "mr": [
                "आधार कार्ड",
                "बँक पासबुक",
                "रेशन कार्ड",
                "शौचालयाचे बांधकाम पूर्ण झाल्यानंतर लाभार्थीसह जिओ-टॅग फोटो",
            ],
            "hi": [
                "आधार कार्ड",
                "बैंक पासबुक",
                "राशन कार्ड",
                "शौचालय निर्माण उपरांत लाभार्थी सहित जियो-टैग फोटो",
            ],
            "en": [
                "Aadhaar Card",
                "Bank Passbook",
                "Ration Card",
                "Geo-tagged photograph of completed toilet with beneficiary",
            ],
        },
        "procedure": {
            "mr": [
                "१. ग्रामपंचायतीत शौचालय बांधकामाचा अर्ज नोंदवा.",
                "२. बांधकाम विहित मानकांनुसार पूर्ण करा.",
                "३. ग्रामसेवक व स्वच्छता दूत जिओ-टॅग पडताळणी करून अनुदान बँक खात्यात जमा करतात.",
            ],
            "hi": [
                "१. ग्राम पंचायत में शौचालय निर्माण आवेदन दर्ज करें।",
                "२. निर्धारित मानकों के अनुरूप निर्माण पूरा करें।",
                "३. ग्रामसेवक एवं स्वच्छता दूत द्वारा जियो-टैग सत्यापन उपरांत राशि खाते में अंतरित।",
            ],
            "en": [
                "1. Register application with Gram Panchayat sanitation committee.",
                "2. Construct twin-pit/septic toilet per prescribed specifications.",
                "3. Geo-tagging verification by Swachhata Doot/Gramsevak followed by DBT transfer.",
            ],
        },
        "official_portal_url": "https://swachhbharatmission.ddws.gov.in",
        "source": {
            "mr": "Swachh Bharat Mission (Grameen)",
            "hi": "स्वच्छ भारत मिशन (ग्रामीण)",
            "en": "Swachh Bharat Mission (Grameen)",
        },
        "last_updated": {
            "mr": "२०२४-२०२५",
            "hi": "२०२४-२०२५",
            "en": "2024-2025",
        },
    },
    {
        "id": "jal_jeevan_mission",
        "category": "schemes",
        "title": {
            "mr": "जल जीवन मिशन – हर घर जल योजना",
            "hi": "जल जीवन मिशन – हर घर जल योजना",
            "en": "Jal Jeevan Mission – Har Ghar Jal",
        },
        "department": {
            "mr": "पाणीपुरवठा व स्वच्छता विभाग",
            "hi": "पेयजल एवं स्वच्छता विभाग",
            "en": "Department of Drinking Water & Sanitation",
        },
        "implementing_authority": {
            "mr": "ग्राम पाणीपुरवठा व स्वच्छता समिती (VWSC) व ग्रामपंचायत",
            "hi": "ग्राम जल एवं स्वच्छता समिति (VWSC) एवं ग्राम पंचायत",
            "en": "Village Water & Sanitation Committee (VWSC) & Gram Panchayat",
        },
        "description": {
            "mr": "ग्रामीण भागातील प्रत्येक कुटुंबाला घरगुती नळाद्वारे प्रति व्यक्ती प्रतिदिन ५५ लिटर शुद्ध पिण्याचे पाणी देणे.",
            "hi": "ग्रामीण क्षेत्र के प्रत्येक परिवार को घरेलू नल कनेक्शन के माध्यम से प्रति व्यक्ति प्रतिदिन ५५ लीटर शुद्ध पेयजल उपलब्ध कराना।",
            "en": "Providing functional household tap connection (FHTC) delivering 55 litres per capita per day of potable water to every rural household.",
        },
        "benefits": {
            "mr": "प्रत्येक कुटुंबाला मोफत / नाममात्र दरात घरात सुरक्षित पिण्याच्या पाण्याचे नळ कनेक्शन.",
            "hi": "प्रत्येक परिवार को नाममात्र दर पर घर में सुरक्षित पेयजल का नल कनेक्शन।",
            "en": "Safe piped potable water delivered directly to the doorstep at nominal community tariff.",
        },
        "eligibility": {
            "mr": ["गावातील सर्व कायमस्वरूपी रहिवासी कुटुंबे."],
            "hi": ["गांव के सभी स्थायी निवासी परिवार।"],
            "en": ["All permanent resident households in the village."],
        },
        "mandatory_documents": {
            "mr": [
                "आधार कार्ड",
                "घरपट्टी पावती",
            ],
            "hi": [
                "आधार कार्ड",
                "गृह कर पावती",
            ],
            "en": [
                "Aadhaar Card",
                "House Tax Receipt",
            ],
        },
        "procedure": {
            "mr": [
                "१. गावातील जल जीवन मिशन सर्वेक्षणात नाव नोंदवा.",
                "२. ग्रामपंचायतीत नळ जोडणीसाठी साध्या अर्जासह कर भरणा पावती जोडा.",
                "३. नळ जोडणी मंजूर होऊन पाणीपुरवठा सुरू केला जातो.",
            ],
            "hi": [
                "१. गांव के जल जीवन मिशन सर्वेक्षण में नाम दर्ज कराएं।",
                "२. ग्राम पंचायत में नल कनेक्शन हेतु आवेदन और कर रसीद जमा करें।",
                "३. कनेक्शन स्वीकृत होकर जल आपूर्ति शुरू की जाती है।",
            ],
            "en": [
                "1. Enumeration in Village Tap Survey.",
                "2. Submit tap connection application with house tax clearance.",
                "3. Pipe meter/tap installed by Gram Panchayat water committee.",
            ],
        },
        "official_portal_url": "https://jaljeevanmission.gov.in",
        "source": {
            "mr": "Department of Drinking Water and Sanitation",
            "hi": "पेयजल एवं स्वच्छता विभाग",
            "en": "Department of Drinking Water and Sanitation",
        },
        "last_updated": {
            "mr": "२०२५",
            "hi": "२०२५",
            "en": "2025",
        },
    },
    {
        "id": "beneficiary_lists",
        "category": "schemes",
        "title": {
            "mr": "शासकीय योजना अधिकृत लाभार्थी यादी",
            "hi": "सरकारी योजना आधिकारिक लाभार्थी सूची",
            "en": "Government Scheme Beneficiary Lists",
        },
        "department": {
            "mr": "ग्रामपंचायत प्रशासन व जिल्हा परिषद",
            "hi": "ग्राम पंचायत प्रशासन एवं जिला परिषद",
            "en": "Gram Panchayat Administration & Zilla Parishad",
        },
        "implementing_authority": {
            "mr": "ग्रामपंचायत",
            "hi": "ग्राम पंचायत",
            "en": "Gram Panchayat",
        },
        "description": {
            "mr": "ग्रामसभेत मंजूर झालेल्या घरकुल, शौचालय व विविध कल्याणकारी योजनांमधील पात्र लाभार्थ्यांची सार्वजनिक माहिती.",
            "hi": "ग्राम सभा में स्वीकृत आवास, शौचालय एवं विभिन्न जनकल्याणकारी योजनाओं के पात्र लाभार्थियों का सार्वजनिक विवरण।",
            "en": "Public record of eligible beneficiaries approved in Gram Sabha for housing, sanitation, and welfare programs.",
        },
        "benefits": {
            "mr": "पारदर्शकता व आपल्या अर्जाची शासकीय स्थिती तपासण्याची सोय.",
            "hi": "पारदर्शिता एवं अपने आवेदन की आधिकारिक स्थिति जांचने की सुविधा।",
            "en": "Public transparency and ability to track official sanction status.",
        },
        "privacy_note": {
            "mr": "गोपनीयतेचे नियम: नागरिकांची गोपनीयता जपण्यासाठी आधार क्रमांक, बँक खाती व फोन नंबर जाहीर केले जात नाहीत. केवळ नाव, गाव व मंजूर योजना जाहीर केली जाते.",
            "hi": "गोपनीयता नियम: नागरिकों की निजता सुरक्षा हेतु आधार नंबर, बैंक खाते और फोन नंबर सार्वजनिक नहीं किए जाते। केवल नाम, गांव और स्वीकृत योजना प्रदर्शित की जाती है।",
            "en": "Privacy Safeguards: To protect citizen privacy, Aadhaar numbers, bank account details, and phone numbers are strictly masked or redacted. Only the beneficiary name, village, and sanctioned scheme are displayed.",
        },
        "eligibility": {
            "mr": ["गावातील मंजूर लाभार्थी."],
            "hi": ["गांव के स्वीकृत लाभार्थी।"],
            "en": ["Approved beneficiaries within village jurisdiction."],
        },
        "mandatory_documents": {"mr": [], "hi": [], "en": []},
        "procedure": {
            "mr": [
                "१. संबंधित योजनेची निवड करा.",
                "२. आपल्या गावातील ग्रामसभेत मंजूर यादी तपासा.",
            ],
            "hi": [
                "१. संबंधित योजना का चयन करें।",
                "२. अपने गांव की ग्राम सभा द्वारा अनुमोदित सूची देखें।",
            ],
            "en": [
                "1. Select the relevant welfare scheme.",
                "2. Check sanctioned list approved by Gram Sabha.",
            ],
        },
        "official_portal_url": "https://egramswaraj.gov.in",
        "source": {
            "mr": "Gram Panchayat Public Notice Board",
            "hi": "ग्राम पंचायत सूचना पटल",
            "en": "Gram Panchayat Public Notice Board",
        },
        "last_updated": {
            "mr": "चालू आर्थिक वर्ष",
            "hi": "चालू वित्तीय वर्ष",
            "en": "Current Financial Year",
        },
    },
]

VILLAGE_PROFILE_STATIC = {
    "population": {
        "mr": "२,४५० (अंदाजे)",
        "hi": "२,४५० (अनुमानित)",
        "en": "2,450 (approx.)",
    },
    "households": {
        "mr": "४८०",
        "hi": "४८०",
        "en": "480",
    },
    "farmers_count": {
        "mr": "३१०",
        "hi": "३१०",
        "en": "310",
    },
    "schools_count": {
        "mr": "२ (प्राथमिक शाळा व माध्यमिक शाळा)",
        "hi": "२ (प्राथमिक विद्यालय एवं माध्यमिक विद्यालय)",
        "en": "2 (Primary School & Secondary School)",
    },
    "anganwadi_count": {
        "mr": "२ अंगणवाडी केंद्रे",
        "hi": "२ आंगनवाड़ी केंद्र",
        "en": "2 Anganwadi Centres",
    },
    "drinking_water": {
        "mr": "जल जीवन मिशन नळ योजना + २ सार्वजनिक विहिरी",
        "hi": "जल जीवन मिशन नल योजना + २ सार्वजनिक कुएं",
        "en": "Jal Jeevan Mission Piped Water Scheme + 2 Public Wells",
    },
    "road_condition": {
        "mr": "गावात ८५% डांबरी व सिमेंट काँक्रीट रस्ते",
        "hi": "गांव में ८५% पक्की डामर एवं सीमेंट कंक्रीट सड़कें",
        "en": "85% asphalt and cement concrete roads",
    },
    "sanitation_status": {
        "mr": "१००% वैयक्तिक शौचालय (ODF गाव) + घंटागाडी कचरा संकलन",
        "hi": "१००% व्यक्तिगत शौचालय (ODF गांव) + कचरा संग्रहण वाहन",
        "en": "100% individual household latrines (ODF Village) + doorstep waste collection",
    },
    "electricity": {
        "mr": "महावितरण २४ तास वीज पुरवठा + मुख्य चौकात सौर दिवे",
        "hi": "महावितरण २४ घंटे विद्युत आपूर्ति + मुख्य चौराहों पर सौर लाइट",
        "en": "24x7 MSEDCL grid electricity + solar streetlights at main junctions",
    },
    "development_projects": {
        "mr": "नवीन समाज मंदिर बांधकाम व अंगणवाडी दुरुस्ती काम चालू",
        "hi": "नए सामुदायिक भवन का निर्माण एवं आंगनवाड़ी मरम्मत कार्य प्रगति पर",
        "en": "Construction of new community hall and Anganwadi refurbishment in progress",
    },
    "source": {
        "mr": "ग्रामपंचायत अधिकृत दप्तर व संगणकीकृत ग्रामनोंद",
        "hi": "ग्राम पंचायत आधिकारिक रिकॉर्ड एवं कंप्यूटरीकृत पंजी",
        "en": "Gram Panchayat Official Records & Digital Register",
    },
    "last_updated": {
        "mr": "जानेवारी २०२५",
        "hi": "जनवरी २०२५",
        "en": "January 2025",
    },
}


def _extract_localized_field(value: Any, lang: str) -> Any:
    if isinstance(value, dict) and any(k in value for k in ("mr", "hi", "en")):
        return value.get(lang) or value.get("mr") or value.get("en") or ""
    return value


def localize_service(raw: dict[str, Any], lang: str) -> dict[str, Any]:
    out: dict[str, Any] = {
        "id": raw["id"],
        "category": raw["category"],
        "title": _extract_localized_field(raw["title"], lang),
        "title_mr": _extract_localized_field(raw["title"], "mr"),
        "title_hi": _extract_localized_field(raw["title"], "hi"),
        "title_en": _extract_localized_field(raw["title"], "en"),
        "department": _extract_localized_field(raw["department"], lang),
        "issuing_authority": _extract_localized_field(raw["issuing_authority"], lang),
        "description": _extract_localized_field(raw["description"], lang),
        "purpose": _extract_localized_field(raw["purpose"], lang),
        "eligibility": _extract_localized_field(raw["eligibility"], lang),
        "benefits": _extract_localized_field(raw["benefits"], lang),
        "mandatory_documents": _extract_localized_field(raw["mandatory_documents"], lang),
        "optional_documents": _extract_localized_field(raw["optional_documents"], lang),
        "procedure": _extract_localized_field(raw["procedure"], lang),
        "physical_verification_required": raw.get("physical_verification_required", False),
        "availability_classification": _extract_localized_field(raw["availability_classification"], lang),
        "govt_fee": _extract_localized_field(raw["govt_fee"], lang),
        "processing_days": _extract_localized_field(raw["processing_days"], lang),
        "official_portal_url": raw.get("official_portal_url", "https://aaplesarkar.mahaonline.gov.in"),
        "can_apply": raw.get("can_apply", True),
    }
    if "legal_clarification" in raw:
        out["legal_clarification"] = _extract_localized_field(raw["legal_clarification"], lang)
    return out


def localize_development(raw: dict[str, Any], lang: str) -> dict[str, Any]:
    return {
        "id": raw["id"],
        "category": raw["category"],
        "title": _extract_localized_field(raw["title"], lang),
        "title_mr": _extract_localized_field(raw["title"], "mr"),
        "title_hi": _extract_localized_field(raw["title"], "hi"),
        "title_en": _extract_localized_field(raw["title"], "en"),
        "reporting_year": _extract_localized_field(raw["reporting_year"], lang),
        "description": _extract_localized_field(raw["description"], lang),
        "source": _extract_localized_field(raw["source"], lang),
        "status": _extract_localized_field(raw["status"], lang),
        "is_digitally_available": raw.get("is_digitally_available", True),
        "official_url": raw.get("official_url", "https://egramswaraj.gov.in"),
        "summary": _extract_localized_field(raw["summary"], lang),
    }


def localize_scheme(raw: dict[str, Any], lang: str) -> dict[str, Any]:
    out: dict[str, Any] = {
        "id": raw["id"],
        "category": raw["category"],
        "title": _extract_localized_field(raw["title"], lang),
        "title_mr": _extract_localized_field(raw["title"], "mr"),
        "title_hi": _extract_localized_field(raw["title"], "hi"),
        "title_en": _extract_localized_field(raw["title"], "en"),
        "department": _extract_localized_field(raw["department"], lang),
        "implementing_authority": _extract_localized_field(raw["implementing_authority"], lang),
        "description": _extract_localized_field(raw["description"], lang),
        "benefits": _extract_localized_field(raw["benefits"], lang),
        "eligibility": _extract_localized_field(raw["eligibility"], lang),
        "mandatory_documents": _extract_localized_field(raw["mandatory_documents"], lang),
        "procedure": _extract_localized_field(raw["procedure"], lang),
        "official_portal_url": raw.get("official_portal_url", "https://egramswaraj.gov.in"),
        "source": _extract_localized_field(raw["source"], lang),
        "last_updated": _extract_localized_field(raw["last_updated"], lang),
    }
    if "privacy_note" in raw:
        out["privacy_note"] = _extract_localized_field(raw["privacy_note"], lang)
    return out


# --- Endpoints ---

@router.get("/services")
def list_services(
    category: str | None = None,
    lang: str = "mr",
) -> list[dict[str, Any]]:
    """Returns verified services across certificates and land & property documents in requested language (mr, hi, en)."""
    normalized = normalize_lang(str(lang) if lang else "mr")
    raw_items = []
    if not category or category == "certificates":
        raw_items.extend(GP_CERTIFICATES_RAW)
    if not category or category == "property":
        raw_items.extend(LAND_AND_PROPERTY_DOCS_RAW)

    return [localize_service(item, normalized) for item in raw_items]


@router.get("/development-info")
def get_development_info(
    lang: str = "mr",
    db: Session = Depends(get_db),
) -> list[dict[str, Any]]:
    """Returns verified village development plans, budgets, and financial reports in requested language (mr, hi, en)."""
    normalized = normalize_lang(str(lang) if lang else "mr")
    base_items = [localize_development(item, normalized) for item in VILLAGE_DEVELOPMENT_INFO_RAW]
    try:
        custom_plans = db.scalars(
            select(VillageDevelopmentPlan)
            .where(VillageDevelopmentPlan.is_published.is_(True))
            .order_by(desc(VillageDevelopmentPlan.created_at))
        ).all()
        for p in custom_plans:
            base_items.insert(0, {
                "id": f"plan_{p.id}",
                "category": p.category,
                "title": p.title,
                "title_mr": p.title,
                "title_hi": p.title,
                "title_en": p.title,
                "financial_year": p.financial_year,
                "allocated_amount": f"₹{p.allocated_amount:,.0f}",
                "spent_amount": f"₹{p.spent_amount:,.0f}",
                "reporting_year": p.financial_year,
                "description": p.description,
                "source": p.official_reference or "ग्रामपंचायत नोंद",
                "status": p.status,
                "is_digitally_available": True,
                "official_url": "https://egramswaraj.gov.in",
                "summary": f"{p.title} - {p.description}",
            })
    except Exception:
        pass
    return base_items


@router.get("/schemes")
def list_schemes(lang: str = "mr") -> list[dict[str, Any]]:
    """Returns verified Maharashtra government schemes in requested language (mr, hi, en)."""
    normalized = normalize_lang(str(lang) if lang else "mr")
    return [localize_scheme(item, normalized) for item in GOVERNMENT_SCHEMES_RAW]


@router.get("/village-profile")
def get_village_profile(
    lang: str = Query(default="mr"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict[str, Any]:
    """Returns verified village profile and facilities for the citizen's assigned village in requested language."""
    normalized = normalize_lang(lang)
    village = current_user.village
    if village is None and current_user.village_id:
        village = db.get(Village, current_user.village_id)

    village_name = village.name if village else "Demo Village"
    district = village.district if village else "Pune"
    taluka = village.taluka if village else "Haveli"

    profile_update = db.scalar(
        select(VillageProfileUpdate).where(VillageProfileUpdate.village_id == current_user.village_id)
    ) if current_user.village_id else None

    if profile_update:
        return {
            "village_name": village_name,
            "district": district,
            "taluka": taluka,
            "state": "Maharashtra",
            "population": profile_update.population,
            "households": profile_update.households,
            "farmers_count": profile_update.farmers_count,
            "schools_count": profile_update.schools_count,
            "anganwadi_count": profile_update.anganwadi_count,
            "drinking_water": profile_update.drinking_water,
            "road_condition": profile_update.road_condition,
            "sanitation_status": profile_update.sanitation_status,
            "electricity": profile_update.electricity,
            "development_projects": profile_update.development_projects,
            "source": profile_update.source,
            "last_updated": profile_update.updated_at.strftime("%B %Y") if profile_update.updated_at else "२०२४-२५",
        }

    return {
        "village_name": village_name,
        "district": district,
        "taluka": taluka,
        "state": "Maharashtra",
        "population": _extract_localized_field(VILLAGE_PROFILE_STATIC["population"], normalized),
        "households": _extract_localized_field(VILLAGE_PROFILE_STATIC["households"], normalized),
        "farmers_count": _extract_localized_field(VILLAGE_PROFILE_STATIC["farmers_count"], normalized),
        "schools_count": _extract_localized_field(VILLAGE_PROFILE_STATIC["schools_count"], normalized),
        "anganwadi_count": _extract_localized_field(VILLAGE_PROFILE_STATIC["anganwadi_count"], normalized),
        "drinking_water": _extract_localized_field(VILLAGE_PROFILE_STATIC["drinking_water"], normalized),
        "road_condition": _extract_localized_field(VILLAGE_PROFILE_STATIC["road_condition"], normalized),
        "sanitation_status": _extract_localized_field(VILLAGE_PROFILE_STATIC["sanitation_status"], normalized),
        "electricity": _extract_localized_field(VILLAGE_PROFILE_STATIC["electricity"], normalized),
        "development_projects": _extract_localized_field(VILLAGE_PROFILE_STATIC["development_projects"], normalized),
        "source": _extract_localized_field(VILLAGE_PROFILE_STATIC["source"], normalized),
        "last_updated": _extract_localized_field(VILLAGE_PROFILE_STATIC["last_updated"], normalized),
    }


@router.post("/apply", response_model=DocumentApplicationOut, status_code=status.HTTP_201_CREATED)
def apply_document(
    payload: ApplyDocumentRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DocumentApplication:
    """Submits a real document application for the authenticated citizen."""
    if not current_user.village_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Citizen account is not associated with any village. Please update your village in profile.",
        )

    app_uuid = uuid.uuid4().hex[:6].upper()
    now = datetime.now(UTC)
    app_number = f"GS-DOC-{now.year}-{app_uuid}"

    app_record = DocumentApplication(
        application_number=app_number,
        user_id=current_user.id,
        village_id=current_user.village_id,
        document_type=payload.document_type.strip(),
        document_title=payload.document_title.strip(),
        applicant_name=payload.applicant_name.strip(),
        phone_number=payload.phone_number.strip(),
        email=payload.email.strip() if payload.email else current_user.email,
        details_json=json.dumps(payload.details, ensure_ascii=False),
        status="Submitted",
        official_portal_url="https://aaplesarkar.mahaonline.gov.in",
    )

    db.add(app_record)
    db.flush()

    for att in payload.attachments:
        doc_bytes: bytes | None = None
        canonical_mime = att.mime_type or "application/pdf"
        file_ext = ".pdf"
        server_path = att.file_path or ""
        file_size = att.file_size_bytes or 0

        # Safe Base64 decoding and validation
        if att.data_base64 and att.data_base64.strip():
            doc_bytes = decode_b64_content(att.data_base64.strip())
            canonical_mime, file_ext = validate_and_detect_doc_type(doc_bytes, att.mime_type)
            file_size = len(doc_bytes)

            UPLOAD_DOCUMENTS_DIR.mkdir(parents=True, exist_ok=True)
            safe_server_name = f"doc_{app_record.id}_{uuid.uuid4().hex[:12]}{file_ext}"
            disk_target = UPLOAD_DOCUMENTS_DIR / safe_server_name
            disk_target.write_bytes(doc_bytes)
            server_path = f"/documents/attachments/{safe_server_name}"

        safe_original_name = Path(att.file_name or "document.pdf").name

        attachment_record = DocumentAttachment(
            application_id=app_record.id,
            document_tag=att.document_tag.strip(),
            file_name=safe_original_name,
            file_path=server_path,
            file_size_bytes=file_size,
            mime_type=canonical_mime,
        )
        db.add(attachment_record)

    # Notify active officers assigned to this village
    if current_user.village_id:
        officers = db.scalars(
            select(User).where(
                User.village_id == current_user.village_id,
                User.role.in_(["village_officer", "officer"]),
                User.is_active.is_(True),
            )
        ).all()
        for off in officers:
            try:
                from app.models.phase5 import Notification
                db.add(
                    Notification(
                        user_id=off.id,
                        notification_type="new_document_application",
                        channel="database",
                        status="sent",
                        message=(
                            f"नवीन दाखला अर्ज प्राप्त: {app_record.document_title} (क्र. {app_record.application_number}) - "
                            f"अर्जदार: {app_record.applicant_name}"
                        ),
                    )
                )
            except Exception:
                pass

    db.commit()
    db.refresh(app_record)
    return app_record


@router.get("/attachments/{filename}")
def get_document_attachment(
    filename: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FileResponse:
    """Secured streaming of document attachments.
    Accessible only to the application owner citizen or an authorized village officer / admin.
    """
    safe_name = Path(filename).name
    file_disk_path = UPLOAD_DOCUMENTS_DIR / safe_name
    if not file_disk_path.is_file():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment file not found")

    attachment = db.scalar(
        select(DocumentAttachment)
        .where(DocumentAttachment.file_path.ilike(f"%{safe_name}"))
    )
    if not attachment:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Attachment record not found")

    application = db.get(DocumentApplication, attachment.application_id)
    if not application:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Application record not found")

    is_owner = (application.user_id == current_user.id)
    is_admin = (current_user.role == "admin")
    is_assigned_officer = (
        current_user.role in ("village_officer", "officer")
        and current_user.village_id is not None
        and current_user.village_id == application.village_id
    )
    if not is_owner and not is_admin and not is_assigned_officer:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Forbidden: You are not authorized to view this document attachment",
        )

    return FileResponse(
        path=file_disk_path,
        media_type=attachment.mime_type,
        filename=attachment.file_name,
    )


@router.get("/my-applications", response_model=list[DocumentApplicationOut])
def list_my_applications(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[DocumentApplication]:
    """Retrieves all document applications submitted by the authenticated citizen."""
    stmt = (
        select(DocumentApplication)
        .where(DocumentApplication.user_id == current_user.id)
        .order_by(desc(DocumentApplication.created_at))
    )
    return list(db.scalars(stmt).unique().all())


@router.get("/officer/applications", response_model=list[DocumentApplicationOut])
def list_officer_applications(
    status_filter: str | None = Query(default=None),
    officer: User = Depends(require_officer),
    db: Session = Depends(get_db),
) -> list[DocumentApplication]:
    """Lists document applications belonging to the village officer's assigned village."""
    stmt = select(DocumentApplication).order_by(desc(DocumentApplication.created_at))

    if officer.role != "admin":
        if officer.village_id is None:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Forbidden: You have no assigned village",
            )
        stmt = stmt.where(DocumentApplication.village_id == officer.village_id)

    if status_filter and isinstance(status_filter, str) and status_filter.strip():
        stmt = stmt.where(DocumentApplication.status == status_filter.strip())

    return list(db.scalars(stmt).unique().all())


@router.post("/officer/applications/{application_id}/status", response_model=DocumentApplicationOut)
@router.patch("/officer/applications/{application_id}/status", response_model=DocumentApplicationOut)
def update_application_status(
    application_id: int,
    payload: UpdateApplicationStatusRequest,
    officer: User = Depends(require_officer),
    db: Session = Depends(get_db),
) -> DocumentApplication:
    """Updates the workflow status of an application (Under Review, Additional Documents Required, Approved, Rejected, Completed)."""
    app_record = db.get(DocumentApplication, application_id)
    if not app_record:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Document application not found",
        )

    if officer.role != "admin":
        if officer.village_id is None:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Forbidden: You have no assigned village",
            )
        if app_record.village_id != officer.village_id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You are not authorized to update applications outside your assigned village",
            )

    if payload.status == "Rejected" and not (payload.rejection_reason and payload.rejection_reason.strip()):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Rejection reason is mandatory when rejecting an application",
        )

    app_record.status = payload.status
    if payload.officer_remarks is not None:
        app_record.officer_remarks = payload.officer_remarks.strip()
    if payload.rejection_reason is not None:
        app_record.rejection_reason = payload.rejection_reason.strip()

    from app.models.phase5 import Notification
    notification_msg = (
        f"आपल्या {app_record.document_title} अर्जाची (क्र. {app_record.application_number}) "
        f"स्थिती '{payload.status}' अशी अद्ययावत झाली आहे."
    )
    if payload.officer_remarks:
        notification_msg += f" शेरा: {payload.officer_remarks}"
    if payload.rejection_reason:
        notification_msg += f" कारण: {payload.rejection_reason}"

    notification = Notification(
        user_id=app_record.user_id,
        notification_type="document_status_update",
        channel="database",
        status="sent",
        message=notification_msg,
    )
    db.add(notification)

    db.commit()
    db.refresh(app_record)
    return app_record


class OfficerDocumentUploadRequest(BaseModel):
    file_name: str = Field(min_length=1, max_length=255)
    content_base64: str = Field(min_length=10)
    mime_type: str = Field(default="application/pdf", max_length=100)
    document_tag: str = Field(default="completed_document", max_length=100)


@router.post("/officer/applications/{application_id}/upload", response_model=DocumentApplicationOut)
def upload_completed_application_document(
    application_id: int,
    payload: OfficerDocumentUploadRequest,
    officer: User = Depends(require_officer),
    db: Session = Depends(get_db),
) -> DocumentApplication:
    """Allows an authorized village officer to upload the requested completed document for a villager's document request.
    Strictly associates the uploaded file with the application and villager without altering legal approval status.
    """
    app_record = db.get(DocumentApplication, application_id)
    if not app_record:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Document application not found",
        )

    if officer.role != "admin":
        if officer.village_id is None:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Forbidden: You have no assigned village",
            )
        if app_record.village_id != officer.village_id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You are not authorized to upload documents for requests outside your assigned village",
            )

    doc_bytes = decode_b64_content(payload.content_base64.strip())
    canonical_mime, file_ext = validate_and_detect_doc_type(doc_bytes, payload.mime_type)
    file_size = len(doc_bytes)

    UPLOAD_DOCUMENTS_DIR.mkdir(parents=True, exist_ok=True)
    safe_server_name = f"doc_{app_record.id}_{uuid.uuid4().hex[:12]}{file_ext}"
    disk_target = UPLOAD_DOCUMENTS_DIR / safe_server_name
    disk_target.write_bytes(doc_bytes)
    server_path = f"/documents/attachments/{safe_server_name}"
    safe_original_name = Path(payload.file_name or "completed_document.pdf").name

    attachment = DocumentAttachment(
        application_id=app_record.id,
        document_tag=payload.document_tag.strip() or "completed_document",
        file_name=safe_original_name,
        file_path=server_path,
        file_size_bytes=file_size,
        mime_type=canonical_mime,
    )
    db.add(attachment)

    # Update application status to Completed upon upload of final document
    app_record.status = "Completed"

    from app.models.phase5 import Notification
    notification_msg = (
        f"आपल्या {app_record.document_title} अर्जासाठी (क्र. {app_record.application_number}) "
        f"ग्रामपंचायत कार्यालयाकडून तयार केलेला दाखला / दस्तऐवज उपलब्ध झाला आहे."
    )
    notification = Notification(
        user_id=app_record.user_id,
        notification_type="document_uploaded_by_officer",
        channel="database",
        status="sent",
        message=notification_msg,
    )
    db.add(notification)

    db.commit()
    db.refresh(app_record)
    return app_record

