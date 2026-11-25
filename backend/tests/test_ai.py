from datetime import UTC, datetime, timedelta
import pytest

from fastapi.testclient import TestClient

from app.db.init_db import init_db
from app.db.session import SessionLocal
from app.main import app
from app.models import AIAnalysis, Complaint, PriorityHistory


@pytest.fixture(scope="module", autouse=True)
def setup_database():
    init_db()
    with SessionLocal() as db:
        db.query(Complaint).delete()
        db.commit()
    yield


def test_analyze_sample_complaints() -> None:
    samples = [
        ("The road near the school is damaged", "Roads"),
        ("There has been no electricity in the village since last night", "Electricity"),
        ("The primary health center needs urgent attention", "Medical"),
    ]

    with TestClient(app) as client:
        for text, expected_category in samples:
            response = client.post(
                "/ai/analyze-complaint",
                json={"complaint_text": text, "language": "english", "affected_people": 20},
            )
            assert response.status_code == 201
            body = response.json()
            assert body["category"] == expected_category
            assert body["model_status"] == "development_baseline"
            assert 0 <= body["confidence"] <= 1
            assert body["severity"] in {"Low", "Medium", "High", "Critical"}
            assert 0 <= body["severity_score"] <= 100
            assert set(body["severity_factor_scores"]) == {
                "public_safety_risk",
                "people_affected",
                "problem_impact",
                "category_risk",
            }
            assert "severity_missing_factors" in body
            assert body["severity_algorithm_version"] == "severity-v1"
            assert body["priority_score"] >= 0
            assert body["priority_factor_scores"] is not None
            assert set(body["priority_factor_scores"]) == {
                "complaint_severity",
                "urgency",
                "waiting_time",
            }
            assert body["priority_factor_contributions"] is not None
            assert body["priority_explanation"]
            assert body["priority_complete"] is False
            assert "waiting_time" in body["priority_missing_factors"]
            assert body["priority_algorithm_version"] == "priority-v1"
            assert body["priority_calculated_at"]
            assert body["recommended_department"]
            assert body["analysis_timestamp"]


def test_duplicate_and_evidence_status() -> None:
    with SessionLocal() as db:
        complaint = Complaint(
            text="The road beside the village school has a large pothole",
            language="english",
        )
        db.add(complaint)
        db.commit()
        complaint_id = complaint.id

    with TestClient(app) as client:
        response = client.post(
            "/ai/analyze-complaint",
            json={
                "complaint_text": "A large pothole is damaging the road beside our village school",
                "language": "english",
                "evidence_media_type": "image/jpeg",
                "evidence_size_bytes": 1024,
            },
        )
        assert response.status_code == 201
        body = response.json()
        assert body["possible_duplicate"] is True
        assert body["matching_complaint_id"] == complaint_id
        assert body["evidence_status"] == "pending_model_integration"

    with SessionLocal() as db:
        assert db.query(Complaint).count() == 1


def test_complaint_analysis_persists_priority_factors_and_history() -> None:
    with SessionLocal() as db:
        complaint = Complaint(
            text="Sparking exposed live wire near the school",
            language="english",
            affected_people=20,
            created_at=datetime.now(UTC) - timedelta(days=20),
        )
        db.add(complaint)
        db.commit()
        complaint_id = complaint.id

    with TestClient(app) as client:
        response = client.post(
            "/ai/analyze-complaint",
            json={"complaint_id": complaint_id},
        )

    assert response.status_code == 201
    result = response.json()
    assert result["priority_level"] == "Urgent"
    assert result["priority_factor_scores"]["waiting_time"] == 5
    assert result["priority_factor_scores"]["urgency"] == 5
    assert result["priority_complete"] is True
    with SessionLocal() as db:
        analysis = db.get(AIAnalysis, result["id"])
        assert analysis is not None
        assert analysis.complaint_id == complaint_id
        assert analysis.priority_algorithm_version == "priority-v1"
        assert analysis.priority_calculated_at is not None
        history = (
            db.query(PriorityHistory)
            .filter(PriorityHistory.ai_analysis_id == analysis.id)
            .order_by(PriorityHistory.id.desc())
            .first()
        )
        assert history.change_source == "automatic_recalculation"
        assert db.query(Complaint).first() is not None


def test_invalid_affected_population_is_rejected_without_server_error() -> None:
    with TestClient(app) as client:
        response = client.post(
            "/ai/analyze-complaint",
            json={
                "complaint_text": "The water supply is interrupted",
                "affected_people": 0,
            },
        )

    assert response.status_code == 422


def test_missing_affected_population_is_neutral_and_explicit() -> None:
    with TestClient(app) as client:
        response = client.post(
            "/ai/analyze-complaint",
            json={"complaint_text": "Please review an unclassified village issue"},
        )

    assert response.status_code == 201
    result = response.json()
    assert result["severity_factor_scores"]["people_affected"] == 3
    assert "people_affected" in result["severity_missing_factors"]
    assert result["severity_complete"] is False


def test_unrelated_complaint_is_not_flagged_as_duplicate() -> None:
    with SessionLocal() as db:
        db.add(
            Complaint(
                text="The drain is overflowing beside the village market",
                language="english",
            )
        )
        db.commit()

    with TestClient(app) as client:
        response = client.post(
            "/ai/analyze-complaint",
            json={
                "complaint_text": "The health center needs more medical staff",
                "language": "english",
            },
        )

    assert response.status_code == 201
    body = response.json()
    assert body["possible_duplicate"] is False
    assert body["matching_complaint_id"] is None


def test_multilingual_ai_analysis() -> None:
    cases = [
        ("आमच्या गावात तीन दिवसांपासून पाणी आले नाही", "marathi", "Water"),
        ("कल रात से गाँव में बिजली पूरी तरह से गुल है", "hindi", "Electricity"),
    ]
    with TestClient(app) as client:
        for text, lang, expected in cases:
            response = client.post(
                "/ai/analyze-complaint",
                json={"complaint_text": text, "language": lang, "affected_people": 25},
            )
            assert response.status_code == 201
            body = response.json()
            assert body["category"] == expected
            assert body["severity"] in {"Medium", "High", "Critical"}
            assert body["priority_score"] > 0
