import json
import re
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from app.ai.classifier import ClassifierUnavailable
from app.ai.priority import priority_response_fields
from app.ai.severity import severity_response_fields
from app.ai.service import ComplaintAnalysisService
from app.db.session import get_db
from app.models import AIAnalysis, Complaint
from app.schemas.ai import (
    AIAnalysisResponse,
    AIChatRequest,
    AIChatResponse,
    AnalyzeComplaintRequest,
)

router = APIRouter(prefix="/ai", tags=["ai-intelligence"])
analysis_service = ComplaintAnalysisService()


@router.post("/analyze-complaint", response_model=AIAnalysisResponse, status_code=status.HTTP_201_CREATED)
def analyze_complaint(
    payload: AnalyzeComplaintRequest,
    db: Session = Depends(get_db),
) -> AIAnalysisResponse:
    complaint = None
    if payload.complaint_id is not None:
        complaint = db.get(Complaint, payload.complaint_id)
        if complaint is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Complaint not found")

    text = payload.complaint_text or (complaint.text if complaint else None)
    if text is None:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="Complaint text is unavailable")

    if payload.complaint_text:
        language = payload.language
    elif complaint is not None:
        language = complaint.language
    else:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Complaint text is unavailable",
        )

    affected_people = payload.affected_people
    if not payload.complaint_text and complaint is not None:
        affected_people = complaint.affected_people
        previous_analysis = db.scalar(
            select(AIAnalysis)
            .where(AIAnalysis.complaint_id == complaint.id)
            .order_by(desc(AIAnalysis.analysis_timestamp), desc(AIAnalysis.id))
            .limit(1)
        )
        if previous_analysis and previous_analysis.severity_missing_factors_json:
            try:
                missing_factors: object = json.loads(
                    previous_analysis.severity_missing_factors_json
                )
            except json.JSONDecodeError:
                missing_factors = None
            if isinstance(missing_factors, list) and "people_affected" in missing_factors:
                affected_people = None

    try:
        outcome = analysis_service.analyze(
            db=db,
            text=text,
            language=language,
            complaint_id=payload.complaint_id,
            affected_people=affected_people,
            complaint_age_hours=payload.complaint_age_hours,
            evidence_media_type=payload.evidence_media_type,
            evidence_size_bytes=payload.evidence_size_bytes,
        )
    except ClassifierUnavailable as error:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(error)) from error
    analysis_response = AIAnalysisResponse.model_validate(outcome.analysis)
    return analysis_response.model_copy(
        update={
            "model_status": outcome.model_status,
            **severity_response_fields(
                outcome.analysis.severity_score,
                outcome.analysis.severity_factor_scores_json,
                outcome.analysis.severity_missing_factors_json,
                outcome.analysis.severity_algorithm_version,
            ),
            **priority_response_fields(
                outcome.analysis.priority_severity_factor,
                outcome.analysis.priority_urgency_factor,
                outcome.analysis.priority_waiting_time_factor,
                outcome.analysis.priority_factor_contributions_json,
                outcome.analysis.priority_factor_explanations_json,
                outcome.analysis.priority_missing_factors_json,
                outcome.analysis.priority_complete,
                outcome.analysis.priority_algorithm_version,
                outcome.analysis.priority_calculated_at,
            ),
        }
    )


@router.post("/chat", response_model=AIChatResponse)
def ai_chat(
    payload: AIChatRequest,
    db: Session = Depends(get_db),
) -> AIChatResponse:
    raw_message = payload.message.strip()
    lang = (payload.language or "marathi").lower()
    is_hi = "hi" in lang or "hindi" in lang
    is_en = "en" in lang or "english" in lang
    is_mr = not (is_hi or is_en)

    # 1. Check if user is asking about a specific complaint ID
    id_match = re.search(r"#?(\d{1,6})", raw_message)
    target_id = payload.complaint_id or (int(id_match.group(1)) if id_match and any(w in raw_message.lower() for w in ["तक्रार", "शिकायत", "complaint", "status", "स्थिती", "स्थिति", "id", "#"]) else None)

    if target_id is not None:
        complaint = db.get(Complaint, target_id)
        if complaint:
            status_text = getattr(complaint, "status", None) or "Pending"
            dept = getattr(complaint, "assigned_department", None) or getattr(complaint, "department", None) or "ग्रामपंचायत"
            notes = getattr(complaint, "action_notes", None) or getattr(complaint, "resolution_note", None)
            note = f" (अधिकारी नोंद: {notes})" if notes else ""

            comp_category = None
            if hasattr(complaint, "ai_analyses") and complaint.ai_analyses:
                comp_category = complaint.ai_analyses[0].category
            elif hasattr(complaint, "category"):
                comp_category = complaint.category

            if is_mr:
                reply = f"तक्रार क्रमांक #{target_id} ची सद्यस्थिती '{status_text}' आहे. संबंधित विभाग: {dept} आहे.{note} आपण 'माझ्या तक्रारी' विभागात प्रगती पाहू शकता."
            elif is_hi:
                reply = f"शिकायत क्रमांक #{target_id} की वर्तमान स्थिति '{status_text}' है। संबंधित विभाग: {dept} है।{note} आप 'मेरी शिकायतें' में विस्तृत जानकारी देख सकते हैं।"
            else:
                reply = f"Complaint #{target_id} current status is '{status_text}'. Assigned department: {dept}.{note} You can track the progress in the 'My Complaints' section."

            return AIChatResponse(
                reply=reply,
                language=payload.language,
                category=comp_category,
                suggested_action="track_complaints",
                complaint_status=status_text,
            )

    # 2. Domain Knowledge Base for Smart Village Intelligence
    msg_lower = raw_message.lower()

    # Water
    if any(w in msg_lower for w in ["पाणी", "पानी", "water", "नल", "गळती", "टँकर", "जल जीवन"]):
        if is_mr:
            reply = "गावात पाणीपुरवठा, जल जीवन मिशन किंवा पाईपलाईन गळतीची समस्या असल्यास 'समस्या नोंदवा' वरून थेट तक्रार दाखल करा. तातडीच्या टँकर मागणीसाठी ग्रामपंचायतीच्या पाणीपुरवठा विभागाशी संपर्क साधा."
        elif is_hi:
            reply = "गाँव में पेयजल, जल जीवन मिशन या पाइपलाइन रिसाव की समस्या के लिए 'समस्या दर्ज करें' विकल्प का उपयोग करें। तत्काल टैंकर हेतु ग्राम पंचायत के जल विभाग से संपर्क करें।"
        else:
            reply = "For water supply issues, pipeline leakage, or Jal Jeevan Mission queries, please tap 'Report a Problem'. For emergency tankers, contact the Gram Panchayat water department."
        return AIChatResponse(reply=reply, language=payload.language, category="पाणी समस्या", suggested_action="report_problem")

    # Electricity
    if any(w in msg_lower for w in ["वीज", "बिजली", "light", "electricity", "power", "पथदिवा", "लोडशेडिंग", "डीपी"]):
        if is_mr:
            reply = "गावातील पथदिवे बंद असणे, ट्रान्सफॉर्मर/डीपी फॉल्ट किंवा वीज समस्येसाठी त्वरित 'समस्या नोंदवा' निवडा. महावितरण आपत्कालीन सेवा टोल फ्री: १९१२."
        elif is_hi:
            reply = "स्ट्रीट लाइट बंद होने, ट्रांसफार्मर या बिजली कटौती की शिकायत के लिए 'समस्या दर्ज करें' चुनें। महावितरण आपातकालीन नंबर: 1912."
        else:
            reply = "For streetlights, transformer faults, or electricity disruptions, please use 'Report a Problem'. MSEDCL emergency toll-free: 1912."
        return AIChatResponse(reply=reply, language=payload.language, category="वीज समस्या", suggested_action="report_problem")

    # Roads
    if any(w in msg_lower for w in ["रस्ता", "सड़क", "road", "खड्डा", "गड्ढा", "पूल", "डांबरीकरण"]):
        if is_mr:
            reply = "रस्त्यावरील खड्डे, डांबरीकरण किंवा पूल दुरुस्तीबाबत तक्रार करण्यासाठी 'समस्या नोंदवा' वापरा. शक्य असल्यास रस्त्याचा फोटो नक्की जोडा."
        elif is_hi:
            reply = "सड़क के गड्ढों, मरम्मत या निर्माण संबंधी शिकायत हेतु 'समस्या दर्ज करें' का उपयोग करें। कृपया फोटो भी संलग्न करें।"
        else:
            reply = "For potholes, damaged roads, or repair requests, please use 'Report a Problem'. Adding a location photo speeds up resolution."
        return AIChatResponse(reply=reply, language=payload.language, category="रस्ता समस्या", suggested_action="report_problem")

    # Waste / Cleanliness
    if any(w in msg_lower for w in ["कचरा", "स्वच्छता", "कूड़ा", "garbage", "cleanliness", "सफाई", "गटार", "नाली"]):
        if is_mr:
            reply = "कचरा साचणे किंवा बंद पडलेली गटारे स्वच्छ करण्यासाठी ग्रामपंचायत स्वच्छता विभागाकडे त्वरित तक्रार नोंदवा. स्वच्छ भारत अभियानांतर्गत नियमित स्वच्छता केली जाते."
        elif is_hi:
            reply = "कचरा उठान या नाली की सफाई के लिए ग्राम पंचायत स्वच्छता विभाग में शिकायत दर्ज करें। स्वच्छ भारत अभियान के तहत प्राथमिकता दी जाती है।"
        else:
            reply = "For garbage accumulation or drainage clearance, submit a grievance to the Sanitation Department via 'Report a Problem'."
        return AIChatResponse(reply=reply, language=payload.language, category="स्वच्छता", suggested_action="report_problem")

    # Documents & Certificates
    if any(w in msg_lower for w in ["७/१२", "7/12", "उतारा", "दाखला", "प्रमाणपत्र", "कागदपत्र", "दस्तऐवज", "दस्तावेज़", "certificate", "ration", "रेशन"]):
        if is_mr:
            reply = "७/१२ उतारा व ८-अ महाभूलेख पोर्टलवरून (mahabhulekh.maharashtra.gov.in) किंवा गाव तलाठी कार्यालयातून मिळतो. जन्म, मृत्यू व रहिवासी दाखला ग्रामपंचायत कार्यालयात १ ते ३ दिवसांत उपलब्ध होतो."
        elif is_hi:
            reply = "7/12 खतौनी महाभूलेख पोर्टल या तलाठी कार्यालय से मिलती है। जन्म, मृत्यु और निवास प्रमाण पत्र ग्राम पंचायत कार्यालय से 1-3 दिनों में जारी होते हैं।"
        else:
            reply = "7/12 land records are available online via Mahabhulekh portal or the local Talathi office. Birth, death, and domicile certificates can be obtained from the Gram Panchayat within 1-3 working days."
        return AIChatResponse(reply=reply, language=payload.language, category="दस्तऐवज", suggested_action="general_info")

    # Agriculture & Schemes
    if any(w in msg_lower for w in ["शेती", "खेती", "farming", "पीक", "किसान", "योजना", "सबसिडी", "subsidy"]):
        if is_mr:
            reply = "पीएम किसान सन्मान निधी (वार्षिक ₹६,०००), नमो शेतकरी महासन्मान निधी आणि पीएम पीक विमा योजनेसाठी 'आपले सरकार' सेवा केंद्र किंवा कृषी सहाय्यकांशी संपर्क साधा."
        elif is_hi:
            reply = "पीएम किसान सम्मान निधि और फसल बीमा योजना हेतु नजदीकी सेवा केंद्र या ग्राम कृषि सहायक से संपर्क करें।"
        else:
            reply = "For PM-KISAN, crop insurance, or agricultural subsidies, contact the Village Agriculture Assistant (Krishi Sahayak) or the local Seva Kendra."
        return AIChatResponse(reply=reply, language=payload.language, category="शेती", suggested_action="general_info")

    # Healthcare / Emergency
    if any(w in msg_lower for w in ["दवाखाना", "रुग्णालय", "आरोग्य", "डॉक्टर", "ambulance", "रुग्णवाहिका", "१०८", "108"]):
        if is_mr:
            reply = "आपत्कालीन वैद्यकीय मदतीसाठी मोफत रुग्णवाहिका १०८ वर कॉल करा. गावातील प्राथमिक आरोग्य केंद्र (PHC) सकाळी ९ ते दुपारी ४ या वेळेत सुरू असते."
        elif is_hi:
            reply = "आपातकालीन चिकित्सा हेतु 108 एम्बुलेंस पर कॉल करें। प्राथमिक स्वास्थ्य केंद्र (PHC) सुबह 9 से शाम 4 बजे तक उपलब्ध है।"
        else:
            reply = "For medical emergencies, call the free ambulance helpline 108. The Primary Health Center (PHC) operates from 9 AM to 4 PM."
        return AIChatResponse(reply=reply, language=payload.language, category="वैद्यकीय सेवा", suggested_action="general_info")

    # Greetings / Default intelligent response
    if any(w in msg_lower for w in ["नमस्कार", "नमस्ते", "hello", "hi", "hey"]):
        if is_mr:
            reply = "नमस्कार! मी ग्रामसक्षम AI सहाय्यक आहे. पाणी, वीज, रस्ते, स्वच्छता, शेती, शासकीय योजना किंवा तुमच्या तक्रारींच्या स्थितीबाबत मला विचारा. मी कशी मदत करू?"
        elif is_hi:
            reply = "नमस्ते! मैं ग्रामसक्षम AI सहायक हूँ। पानी, बिजली, सड़क, सफाई, कृषि, सरकारी योजनाओं या आपकी शिकायतों की स्थिति के बारे में पूछें।"
        else:
            reply = "Hello! I am your GramSaksham AI Village Assistant. Ask me about water, electricity, roads, sanitation, government schemes, or your complaint status."
        return AIChatResponse(reply=reply, language=payload.language, suggested_action="general_info")

    # General fallback
    if is_mr:
        reply = "मी गावातील सेवा आणि तक्रार निवारणाबाबत मार्गदर्शन करू शकतो. कृपया आपली अडचण (उदा. पाणी, वीज, रस्ता, दाखला किंवा तक्रार क्रमांक) स्पष्ट लिहा. अधिकृत तक्रारीसाठी 'समस्या नोंदवा' वापरा."
    elif is_hi:
        reply = "मैं ग्राम सेवाओं एवं शिकायत निवारण में आपकी सहायता कर सकता हूँ। कृपया अपनी समस्या (जैसे पानी, बिजली, सड़क या शिकायत संख्या) स्पष्ट लिखें।"
    else:
        reply = "I can assist you with village grievances and public services. Please specify your query (e.g. water, electricity, roads, documents, or complaint ID)."

    return AIChatResponse(reply=reply, language=payload.language, suggested_action="report_problem")
