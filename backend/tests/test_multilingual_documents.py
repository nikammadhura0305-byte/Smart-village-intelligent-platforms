import os
import sys

backend_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if backend_dir not in sys.path:
    sys.path.insert(0, backend_dir)

os.environ["TESTING"] = "true"
import pytest

from app.api.routes.documents import (
    list_services,
    get_development_info,
    list_schemes,
    get_village_profile,
    VILLAGE_PROFILE_STATIC,
)
from app.models import User, Village


def test_documents_services_multilingual():
    # Marathi (default)
    data_mr = list_services(lang="mr")
    assert len(data_mr) >= 13  # 9 certificates + 4 property records
    birth_mr = next((s for s in data_mr if s["id"] == "birth_certificate"), None)
    assert birth_mr is not None
    assert "जन्म" in birth_mr["title"]
    assert "आरोग्य" in birth_mr["department"]
    assert birth_mr["title_mr"] != ""
    assert birth_mr["title_hi"] != ""
    assert birth_mr["title_en"] != ""

    # Hindi
    data_hi = list_services(lang="hi")
    birth_hi = next((s for s in data_hi if s["id"] == "birth_certificate"), None)
    assert birth_hi is not None
    assert "जन्म प्रमाण पत्र" in birth_hi["title"]
    assert "स्वास्थ्य" in birth_hi["department"]

    # English
    data_en = list_services(lang="en")
    birth_en = next((s for s in data_en if s["id"] == "birth_certificate"), None)
    assert birth_en is not None
    assert birth_en["title"] == "Birth Certificate"
    assert "Health" in birth_en["department"]


def test_form_8_legal_clarification():
    for lang, expected_snippet in [
        ("mr", "हा मालकी हक्काचा कायदेशीर पुरावा नाही"),
        ("hi", "स्वामित्व"),
        ("en", "NOT legal proof of property ownership"),
    ]:
        items = list_services(category="property", lang=lang)
        form_8 = next((s for s in items if s["id"] == "form_8_extract"), None)
        assert form_8 is not None
        assert form_8["legal_clarification"] is not None
        assert expected_snippet in form_8["legal_clarification"]


def test_development_info_multilingual():
    for lang, expected_title_sub in [
        ("mr", "ग्रामपंचायत विकास आराखडा"),
        ("hi", "ग्राम पंचायत विकास योजना"),
        ("en", "Village Development Plan"),
    ]:
        items = get_development_info(lang=lang)
        assert len(items) >= 4
        gpdp = next((i for i in items if i["id"] == "gpdp_plan"), None)
        assert gpdp is not None
        assert expected_title_sub in gpdp["title"]


def test_government_schemes_multilingual():
    for lang, expected_title_sub in [
        ("mr", "प्रधानमंत्री आवास योजना"),
        ("hi", "प्रधानमंत्री आवास योजना"),
        ("en", "Pradhan Mantri Awas Yojana"),
    ]:
        items = list_schemes(lang=lang)
        assert len(items) >= 6
        pmay = next((i for i in items if i["id"] == "pmay_g"), None)
        assert pmay is not None
        assert expected_title_sub in pmay["title"]


def test_village_profile_multilingual():
    fake_village = Village(name="वडगाव", district="पुणे", taluka="हवेली")
    fake_user = User(full_name="रमेश पाटील", email="citizen@example.com", village=fake_village)

    for lang, expected_source_sub in [
        ("mr", "ग्रामपंचायत"),
        ("hi", "ग्राम पंचायत"),
        ("en", "Gram Panchayat"),
    ]:
        data = get_village_profile(lang=lang, current_user=fake_user, db=None)
        assert "population" in data
        assert "drinking_water" in data
        assert expected_source_sub in data["source"]
