# Smart Village Intelligence API

Phase 1 provides the backend foundation: configuration, database connectivity, village/user models, JWT authentication, and a health endpoint.

## Local setup

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
uvicorn app.main:app --reload
```

The development default uses SQLite when `DATABASE_URL` is not set. Set `DATABASE_URL` in `.env` to use PostgreSQL.

For deployed environments, set `ENVIRONMENT=production`, use a PostgreSQL
`DATABASE_URL`, provide an explicit list of trusted `CORS_ORIGINS`, and set a
unique `SECRET_KEY` of at least 32 characters. Generate a key with
`python -c "import secrets; print(secrets.token_urlsafe(48))"` and keep it in
`backend/.env`; never commit it. Production startup rejects SQLite, wildcard
CORS origins, placeholder/short signing keys, and non-positive access-token
lifetimes. SQLite remains available for local development and tests.

- Swagger UI: http://127.0.0.1:8000/docs
- Health: http://127.0.0.1:8000/api/v1/health

## Phase 3 AI layer

Train the development classifier from the sample dataset:

```powershell
python -m app.ai.train_baseline
```

The model is a TF-IDF word and character feature pipeline with Logistic Regression. It reports held-out accuracy and macro F1, then refits on all development rows for the saved artifact. The current 24-row dataset is deliberately not production-ready; the measured metrics and low confidence values should not be presented as validated village intelligence.

The analyze endpoint includes `model_status`. The current artifact reports
`development_baseline`; the value identifies the classifier artifact and is not
a claim that its predictions have been validated in the field. On the current
24-row dataset, a reproducible stratified 50% holdout contains only 12
complaints and scored 16.7% category accuracy and 0.109 macro F1. This small
single split is diagnostic only, not evidence of real-world accuracy.

The sample dataset does not validate all analysis outputs: it has no
independent field test set, no gold priority labels, and no representative
duplicate/non-duplicate pair labels. Severity rules can be compared to the
sample labels only as a development check; affected-person counts are absent.
Department recommendations are deterministic mappings from predicted
categories, so their end-to-end accuracy depends on category accuracy.

For field validation, collect consented, de-identified and independently
annotated complaints from multiple villages, languages, and service categories.
Keep a village/time-separated test set untouched during training. Measure
category and severity per-class precision, recall, macro F1, and confusion
matrices; evaluate priority against agreed human priority labels; evaluate
duplicate detection on labeled complaint pairs using precision and recall.
Document annotator agreement and review errors with local officers before
using outputs to make operational decisions.

Analyze a complaint without creating a complaint-submission workflow:

```json
POST /ai/analyze-complaint
{
	"complaint_text": "The road near the school is damaged.",
	"language": "english",
	"affected_people": 20,
	"complaint_age_hours": 24,
	"repeated_complaints": 1,
	"location_importance": 7
}
```

The response combines the replaceable classifier, transparent severity and priority rules, TF-IDF duplicate similarity, department mapping, and evidence validation. Computer-vision inference is explicitly pending.

### Configurable severity scoring

Severity uses four independently explained factors, each scored from 1 to 5:

| Factor | Weight |
| --- | ---: |
| Public safety risk | 40% |
| People affected | 25% |
| Problem impact | 20% |
| Complaint category risk | 15% |

The score is `(safety * 40 + people * 25 + impact * 20 + category * 15) / 5`,
with configurable weights that must total 100. Default levels are Low (0-24),
Medium (25-49), High (50-74), and Critical (75-100).

Affected-population ranges are: 1 person = 1; 2-10 = 2; 11-50 = 3;
51-200 = 4; more than 200 = 5. The impact rules distinguish cosmetic or
minor inconvenience (1-2), localized service damage (3), essential-service or
main-route disruption (4), and village-wide essential-service failure (5).
The public-safety scale is: 1 = explicitly no safety risk/cosmetic damage;
2 = explicit minor hazard; 3 = localized health/structural concern; 4 =
specific injury hazards such as dangerous road damage or an open manhole; 5 =
immediate life-safety hazards such as sparking/exposed wires, contaminated
drinking water, fire, collapse, or a gas leak. The impact scale is: 1 =
cosmetic/no service interruption; 2 = temporary limited inconvenience; 3 =
localized damage or service impairment; 4 = essential-service or main-route
disruption; 5 = village-wide essential-service failure. Text scoring uses
explicit evidence; a category mapping alone does not classify a complaint as
Critical.

If a factor is missing, invalid, or has no reliable evidence, it receives the
documented neutral score of 3. The response records missing factors, marks
whether the result is complete, and explains each score and weighted
contribution. Because the specified formula maps four neutral 3s to 60/100,
an entirely unassessed complaint is High until officers or citizens provide
more reliable information; it is explicitly marked incomplete.
For compatibility, a citizen complaint with no reported affected-person count
still stores the legacy database value of 1, while severity scoring treats the
count as missing and applies the neutral score.

Weights, thresholds, and category risks can be set in `backend/.env` using
JSON objects for the mappings:

```dotenv
SEVERITY_WEIGHTS={"public_safety_risk":40,"people_affected":25,"problem_impact":20,"category_risk":15}
SEVERITY_THRESHOLD_LOW_MAX=24
SEVERITY_THRESHOLD_MEDIUM_MAX=49
SEVERITY_THRESHOLD_HIGH_MAX=74
SEVERITY_CATEGORY_RISK_MAPPING={"Water":4,"Electricity":4,"Roads":3,"Medical":4,"Health":4,"Sanitation":3,"Drainage":3,"Waste":2,"Agriculture":2,"Documents":1,"Other":3}
```

Apply the additive severity migration to an existing database with
`alembic upgrade head`. Existing analyses retain their severity labels and
remain loadable; their new score/factor fields are null because those values
were not recorded at the time. Officer corrections are stored as separate
review records with the calculated value, previous and corrected levels,
reason, officer, and timestamp. The officer complaint detail response exposes
the current reviewed level and the complete review history.

### Configurable priority scoring

Priority is a separate, backend-authoritative score based on the complaint's
effective severity (including an officer review), urgency evidence, and time
waiting:

`(severity * 50 + urgency * 25 + waiting_time * 25) / 5`

Each factor is scored from 1 to 5. Severity maps Low/Medium/High/Critical to
1/2/4/5. Urgency uses configurable safety/service-disruption phrases and
affected-population thresholds; category alone does not raise priority. Waiting
time is measured from the complaint's original creation timestamp. Default
waiting thresholds are 24, 72, 168, and 336 hours. The default priority levels
are Low (0-24), Medium (25-49), High (50-74), and Urgent (75-100).

Missing or invalid factor inputs use the neutral score 3, are recorded in the
result, and mark it incomplete. Each analysis stores factor scores,
contributions, explanations, missing-factor names, algorithm version, and
calculation time. Officer priority corrections are not supported; priority
changes are recalculated from complaint facts and effective severity, with
history retaining the prior and new level/score, source, actor (for officer
actions), reason, and timestamp.

The add-on migration `phase12_configurable_priority` adds nullable factor
metadata and the `priority_history` table. Apply migrations with
`alembic upgrade head` when deploying to an existing database; runtime code
does not apply this migration to an existing database. Existing priority
scores and labels remain available, with new factor metadata left null until
recalculation. A configurable in-process task checks active complaints hourly
by default and records changes caused by elapsed waiting time; disable it with
`PRIORITY_RECALCULATION_ENABLED=false`.

The officer complaint list/detail responses include the score, level,
explanation, factors, completeness, and algorithm metadata. The paginated
`GET /officer/complaints/{complaint_id}/priority-history` endpoint uses the
same village access checks as complaint details. Settings can be overridden in
`backend/.env`:

```dotenv
PRIORITY_WEIGHTS={"complaint_severity":50,"urgency":25,"waiting_time":25}
PRIORITY_THRESHOLD_LOW_MAX=24
PRIORITY_THRESHOLD_MEDIUM_MAX=49
PRIORITY_THRESHOLD_HIGH_MAX=74
PRIORITY_URGENCY_POPULATION_THRESHOLDS=[10,50,200]
PRIORITY_WAITING_TIME_THRESHOLDS_HOURS=[24,72,168,336]
PRIORITY_RECALCULATION_ENABLED=true
PRIORITY_RECALCULATION_INTERVAL_SECONDS=3600
```

Urgency phrase rules are configurable with `PRIORITY_URGENCY_RULES` as a JSON
object with score keys `"2"` through `"5"` and non-empty phrase lists.

For a real model, collect consented complaints from multiple villages and languages, remove personal data, label category and severity with a documented annotation guide, measure inter-annotator agreement, maintain train/validation/test splits by village and time, and retrain only after evaluating macro F1, per-class precision/recall, confusion matrix, and duplicate-detection precision/recall.

## Phase 4 officer dashboard

To provision an officer directly from the command line instead of using the
registration and approval flow:

```powershell
python -m scripts.create_officer --email officer@example.com --full-name "Village Officer" --password "change-this-password" --village-name "Demo Village" --district Pune
```

For officer self-registration with administrator approval, first create an
administrator account:

```powershell
python -m scripts.create_admin --email admin@example.com --full-name "System Administrator" --password "change-this-password"
```

Officers can then register from the dashboard login page by selecting a district
and a village already registered in the database. Their account remains pending
until an administrator signs in and approves it from Settings & Profile.

To register the provided Karveer village catalog (Kolhapur district, Karvir
taluka) for officer and villager selection, run this idempotent command from
the `backend` directory:

```powershell
alembic upgrade head
python -m scripts.seed_karveer_villages
```

Apply the migration first when using an existing deployed database so its
`villages.taluka` column is available before the catalog is seeded.

Run the API and open the dashboard:

```powershell
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Open http://127.0.0.1:8000/dashboard/ and sign in with the officer account. To
open it on another device on the same trusted Wi-Fi, use the backend computer's
private IPv4 address instead of `127.0.0.1` (find it with `ipconfig`). The
dashboard refreshes live data automatically every 30 seconds. The dashboard is
a separate static officer client because Node/npm is not installed in the
current environment. It reads live dashboard, complaint, assignment, status,
insight, and digital-twin APIs; it does not alter the Flutter villager
application.

For Flutter running on a phone or Android emulator, point the app to the
backend computer's network address, not `localhost`:

```powershell
cd ..\mobile
flutter run --dart-define=API_BASE_URL=http://192.168.1.25:8000/api/v1 --dart-define=DEMO_MODE=false
```

Replace the example address with the backend computer's private IPv4 address.
Flutter Web uses the browser's host automatically unless `API_BASE_URL` is
provided. The local Android debug build permits HTTP for development; use
HTTPS for deployed builds. Citizen registration now requires selecting a
village already registered with the Gram Panchayat so reports are attached to
the same village record used by the officer dashboard.

The officer registration form's district and village selectors are populated from
village records in the backend database. Selecting a district lists its
registered villages. Approved officers can select a village to filter dashboard
metrics, complaint management, reports, analytics, and maps. All authenticated
officers can view and manage complaints across villages. Villagers can access
their own complaints and notifications. Assignment and status-change notifications are recorded for
the complaint owner and assigned officer; notification retrieval is private to
the authenticated user. The current notification provider records messages in
the database and does not deliver external push/SMS messages.

Digital-twin map points include their complaint's associated village and repeat-report count. Boundary distance checks use that complaint's village center and configured radius; valid coordinates outside the radius remain visible as warning markers. Complaints without an associated village are not compared against an officer or administrator's village boundary. Confirm village centers, radii, and GPS accuracy before relying on these markers for operational decisions.

Apply database changes to an existing environment before starting the API:

```powershell
alembic upgrade head
```

## Tests

```powershell
pytest
```
