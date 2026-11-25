# GramSaksham — Phase 1: Complete Document Attachment Backend Integration Report

**Date:** 21 November 2026  
**Platform:** Smart Village Intelligence (*GramSaksham*)  
**Phase:** Phase 1 — Document Attachment Integration  
**Status:** Completed & Verified (86/86 Backend Tests Passed, 17/17 Flutter Tests Passed)

---

## 1. Files Modified

| File | Scope of Change |
|---|---|
| `backend/app/api/routes/documents.py` | Added Base64 attachment decoding, file size validation (max 5 MB), content magic byte detection (PDF, JPG, PNG), server-side unique filename generation, atomic disk writing to `uploads/documents/`, relative database path persistence, and secured file streaming endpoint `GET /documents/attachments/{filename}` with RBAC. |
| `backend/app/schemas/document_application.py` | Updated `AttachmentPayload` with `data_base64: str | None = None`, `file_path: str = ""`, and `file_size_bytes: int = 0` for bidirectional backward and forward schema compatibility. |
| `backend/tests/test_document_attachments.py` | Created comprehensive automated test suite (7 test cases) verifying valid PDF, JPG, and PNG uploads, unique filenames, disk persistence, oversized file rejection, invalid Base64 rejection, unsupported format rejection, empty optional attachments, and access control authorization. |

---

## 2. API Payload: Before and After

### A. Request Payload (`POST /api/v1/documents/apply`)

#### Before Integration:
The frontend sent Base64 data under `data_base64`, but the backend schema `AttachmentIn` only recognized `file_path`, ignoring `data_base64`. No bytes were decoded or persisted:
```json
{
  "document_type": "birth_certificate",
  "document_title": "Birth Certificate",
  "applicant_name": "Ramesh Patil",
  "phone_number": "9822012345",
  "email": "ramesh@example.com",
  "details": { "child_name": "Aarav" },
  "attachments": [
    {
      "document_tag": "Hospital Proof",
      "file_name": "hospital_card.pdf",
      "data_base64": "JVBERi0xLjQKMSAwIG9ia...",
      "mime_type": "application/pdf"
    }
  ]
}
```

#### After Integration (Fully Supported & Validated):
The backend `AttachmentIn` safely accepts both `data_base64` and optional legacy `file_path`. When `data_base64` is provided:
1. Strips data URL prefixes if present (`data:application/pdf;base64,...`).
2. Validates clean Base64 encoding.
3. Checks magic bytes for real file signature (`%PDF-`, `\xff\xd8\xff`, `\x89PNG`).
4. Enforces 5 MB limit.
5. Saves to `uploads/documents/doc_{app_id}_{uuid}.{ext}`.
6. Stores the relative streaming route `/documents/attachments/{safe_server_name}` in the database.

---

### B. Response Payload (`DocumentApplicationOut`)

```json
{
  "id": 14,
  "application_number": "GS-DOC-2026-A1B2C3",
  "document_type": "birth_certificate",
  "document_title": "Birth Certificate",
  "applicant_name": "Ramesh Patil",
  "phone_number": "9822012345",
  "email": "ramesh@example.com",
  "details": { "child_name": "Aarav" },
  "status": "Submitted",
  "official_portal_url": "https://aaplesarkar.mahaonline.gov.in",
  "officer_remarks": null,
  "rejection_reason": null,
  "created_at": "2026-11-21T22:35:00Z",
  "updated_at": null,
  "attachments": [
    {
      "id": 8,
      "document_tag": "Hospital Proof",
      "file_name": "hospital_card.pdf",
      "file_path": "/documents/attachments/doc_14_e891ab0c3d4f.pdf",
      "file_size_bytes": 1048576,
      "mime_type": "application/pdf",
      "uploaded_at": "2026-11-21T22:35:00Z"
    }
  ]
}
```

---

## 3. Attachment Storage Implementation

- **Directory:** `uploads/documents/` (created automatically with `parents=True, exist_ok=True`).
- **Filename Sanitization:** The original user filename is sanitized for display purposes only. Files are stored using cryptographic server-side unique names: `doc_{app_record_id}_{uuid.uuid4().hex[:12]}{file_ext}`.
- **Path Traversal Prevention:** Uses `Path(filename).name` and guarantees that file paths are bounded strictly within `uploads/documents/`.
- **Zero Base64 in Database:** Raw Base64 is discarded immediately after disk write. Only metadata (`file_path`, `file_size_bytes`, `mime_type`, `file_name`) is written to `document_attachments`.

---

## 4. Security & Access Validation

### A. Content Type & Magic Byte Validation
Rather than blindly trusting the client-supplied `mime_type`, the backend inspects the initial byte headers:
- **PDF:** Header begins with `b"%PDF-"`.
- **JPEG / JPG:** Header begins with `b"\xff\xd8\xff"`.
- **PNG:** Header begins with `b"\x89PNG\r\n\x1a\n"`.
- Any file failing these signatures raises HTTP `422 Unprocessable Entity` ("Unsupported document format. Allowed formats: PDF, JPG, JPEG, PNG.").

### B. Size Quota Enforcement
Any attachment exceeding 5 MB (5,242,880 bytes) triggers an immediate `422 Unprocessable Entity` rejection before processing.

### C. Secured File Access (`GET /api/v1/documents/attachments/{filename}`)
Unrestricted public static serving of sensitive identity proofs (Aadhaar, caste certificates, land records) is forbidden. Access is guarded via JWT dependencies:
- **Application Owner Citizen:** Permitted (HTTP 200).
- **Assigned Village Officer / Admin:** Permitted (HTTP 200).
- **Unrelated Citizen:** Rejected with HTTP `403 Forbidden`.
- **Unauthenticated Guest:** Rejected with HTTP `401 Unauthorized`.

---

## 5. Database Changes

- **Schema Modifications:** **None required.** The existing `DocumentAttachment` model in `backend/app/models/document_application.py` already includes `document_tag`, `file_name`, `file_path`, `file_size_bytes`, and `mime_type`.
- **Data Integrity:** Existing development and test databases were preserved intact with zero data loss or table alterations.

---

## 6. Tests Executed and Exact Results

### A. Document Attachment Test Suite (`backend/tests/test_document_attachments.py`)
Executed with command:
`pytest tests/test_document_attachments.py -q`

| Test Case | Scenario / Condition Tested | Expected Status | Actual Status |
|---|---|---|---|
| `test_valid_pdf_attachment_upload` | Valid PDF Base64 attachment decoded, saved to disk, DB record created | 201 Created | **PASS** |
| `test_valid_jpg_and_png_attachment_upload` | Multi-attachment submission with JPG and PNG magic bytes, unique filenames | 201 Created | **PASS** |
| `test_invalid_base64_rejection` | Malformed non-base64 string rejected with clear error | 422 Unprocessable Entity | **PASS** |
| `test_unsupported_file_format_rejection` | Plain text / non-allowed format rejected via magic byte check | 422 Unprocessable Entity | **PASS** |
| `test_oversized_file_rejection` | Attachment exceeding 5 MB quota rejected | 422 Unprocessable Entity | **PASS** |
| `test_empty_optional_attachments_success` | Application with zero attachments submits cleanly (backward compatibility) | 201 Created | **PASS** |
| `test_attachment_access_authorization` | Owner & officer allowed (200); other citizen forbidden (403); unauthenticated (401) | 200 / 403 / 401 | **PASS** |

**Result:** **7 passed, 0 failed in 21.39s**.

---

### B. Full Backend Pytest Test Suite
Executed with command:
`pytest tests -q`

| Metric | Count |
|---|---:|
| **Passed Tests** | **86** |
| **Failed Tests** | **0** |
| **Errors** | **0** |
| **Warnings** | **137** |
| **Execution Time** | **61.93s** |

---

### C. Flutter Quality & Static Analysis
1. `flutter analyze --no-fatal-infos`: **0 compilation errors, 0 warnings**.
2. Flutter Test Suites:
   - `test/villager_dashboard_upgrade_test.dart`: **4 passed**
   - `test/officer_dashboard_upgrade_test.dart`: **2 passed**
   - `test/officer_dashboard_restoration_test.dart`: **3 passed**
   - `test/verification_and_api_routes_test.dart`: **4 passed**
   - `test/voice_and_complaint_navigation_test.dart`: **4 passed**
   - **Total Flutter tests passed: 17 passed, 0 failed**.

---

## 7. Remaining Issues / Next Phase Scope

- **Phase 1 Goals Achieved:** The document application attachment gap identified in the audit is completely closed with verified end-to-end disk persistence and security enforcement.
- **Phase 2 Target:** Database-backed CRUD persistence for `/officer/services-config` and `/officer/property-records` to eliminate remaining submodule fallbacks.
