# Brain MRI FastAPI Integration

This document describes the live Brain MRI prediction integration, its
configuration, request/response handling, and the results of testing the
deployed service from the development environment.

## Endpoint and configuration

| Item | Value |
| --- | --- |
| Base URL | `https://nice-games-stick.loca.lt` |
| Prediction path | `POST /predict` |
| Multipart fields | `image`, `age`, `sex` |
| Accepted sex values | `M`, `F`, `UNKNOWN` |

The base URL is defined once in `lib/core/config/api_config.dart` and can be
overridden at build/run time without editing source:

```bash
flutter run --dart-define=SALEEM_API_BASE_URL=https://new-tunnel.loca.lt
```

The URL **must use HTTPS**. Android cleartext traffic is disabled in
`android/app/src/main/AndroidManifest.xml`, and the service rejects non-HTTPS
URLs before any image is sent.

Connection timeout is 30 seconds. Inference/response timeout is 120 seconds.
The maximum forwarded image size is 50 MB, matching the existing upload limit.

## Architecture

```
UI (mri_upload_page / ai_jobs_page)
        │
        ▼
AiAnalysisRepository.predictLive(...)
        │  resolves exam + patient (age/sex) from Firestore
        ▼
MriPredictionService.predictMri(...) / predictMriFromUrl(...)
        │  multipart POST /predict
        ▼
MriPrediction.fromJson(...)  ──►  in-memory AiResult (session only)
```

- `lib/core/config/api_config.dart` — base URL, timeouts, size limit, HTTPS
  guard.
- `lib/features/ai_analysis/data/services/mri_prediction_service.dart` — HTTP
  client, multipart fields, URL-to-temp-file forwarding, HTML/LocalTunnel
  detection, safe Arabic failures, `mriPredictionServiceProvider`.
- `lib/features/ai_analysis/domain/entities/mri_prediction.dart` — tolerant
  response adapter. It reads only fields that actually exist, retains the full
  raw JSON, and never invents a class, confidence, or decision.
- `lib/features/ai_analysis/data/repositories/ai_analysis_repository_impl.dart`
  — resolves patient age/sex, error mapping, session-scoped live result cache,
  merges live results into `getJobs()`, and blocks doctor review for live
  results.
- `lib/features/radiology/presentation/pages/mri_upload_page.dart` — age/sex
  inputs (pre-filled from the patient profile and editable), validation,
  loading state, duplicate-submit prevention, and navigation to the existing
  result screen.
- `lib/features/ai_analysis/presentation/pages/ai_result_page.dart` — shows the
  live class/confidence/threshold/decision/probabilities/extra fields and raw
  JSON, with the research disclaimer. The Firestore review action is hidden for
  session-only results.
- `lib/features/ai_analysis/presentation/pages/ai_jobs_page.dart` — starts a
  live prediction and opens the result directly.

### Why results are session-only

Firestore rules allow clients to create `ai_analysis_requests` but do not allow
client writes to `ai_results`. The live API bypasses the legacy Firestore queue
so the app can show real API output without violating those rules. Live results
are kept in memory for the current signed-in user and are cleared when the
authenticated user changes. They are not written to Firestore and cannot be
reviewed through the legacy doctor-review workflow (the review button is hidden
and the repository also rejects review attempts).

The legacy `startJob()` Firestore queue remains available but is no longer used
by the MRI upload or AI jobs screens.

## Response handling

The deployed `/predict` endpoint returned HTTP 500 for every valid MRI sample
tried during integration, so a successful response body was never observed.
Consequently the adapter is deliberately schema-tolerant:

- Recognized keys include `prediction`, `predicted_class`, `class`, `label`,
  `grade`, `diagnosis`, `confidence`, `threshold`, `accepted`, `rejected`,
  `status`, `message`, and probability maps.
- Fractional confidence/probability values (`0–1`) are converted to percentages.
- Values nested under `data`, `result`, `payload`, or `response` are supported.
- Scalar fields that are not recognized are displayed verbatim.
- The complete decoded JSON is always shown in the result screen.
- If no prediction-like field is present, the request fails with the Arabic
  "invalid response" message instead of displaying a fabricated result.

## Arabic error mapping

| Condition | User-facing message |
| --- | --- |
| No internet / DNS failure | `AuthMessages.noInternet` |
| Backend unreachable / tunnel offline | Service unavailable message (one automatic retry on connection failure) |
| LocalTunnel verification HTML | Message explaining verification and that the app cannot bypass it |
| 120s to headers / 180s to body timeout | Timeout message |
| Unreadable/missing local image, non-2xx image download | Invalid image message |
| Cloudinary image download fails | Dedicated image-download message |
| HTTP 400 / 422 | Validation message (age, sex, image) |
| HTTP 500 | Internal service error message |
| HTTP 502 / 503 (tunnel offline) | Service unavailable message |
| 401 / 403 | Access rejected message |
| Non-JSON or unrecognized JSON | Invalid response message |
| Browser request blocked (CORS or offline on web) | Web connection message advising Android or enabling CORS |
| HTTP base URL configured | Insecure configuration message |

Technical details (status codes, paths, stack traces) are logged through
`debugBackend` in debug mode but are not shown in the UI.

## Live connectivity test results

Tests were run from the development machine with `curl.exe`.

| Request | Result |
| --- | --- |
| `GET /` | `200` — `{"status":"Brain MRI API is running"}` |
| `GET /openapi.json` | `200` — confirms multipart fields `image`, `age`, `sex` |
| `POST /predict` with valid MRI PNG/JPG (128/224/256 px) | `500 Internal Server Error` for every sample |
| `POST /predict` via Dart `http` client (latest probe) | `503 - Tunnel Unavailable` in 5.6s |
| `POST /predict` without `image` | `422` JSON with `detail[].loc = ["body","image"]` |
| `OPTIONS /predict` with an `Origin` header | `405 Method Not Allowed` |
| `POST /predict` with an `Origin` header | no `Access-Control-Allow-Origin` header |

The LocalTunnel verification page was **not** encountered for `/` or
`/openapi.json` from this environment, but the service still detects HTML and
LocalTunnel-specific content and reports the Arabic verification message if it
appears.

### Flutter web and CORS

The current backend does not send CORS headers and rejects `OPTIONS`
preflight requests. A Flutter **web** build therefore cannot call `/predict`
from a browser, even though the same request works with `curl`. This is a
server-side limitation, not an app bug, and the app must not work around it by
routing patient images through a third-party proxy. The intended target is
Android (or another native Flutter platform), where CORS does not apply.

To use Flutter web, the FastAPI owner must enable CORS explicitly, for example:

```python
from fastapi.middleware.cors import CORSMiddleware

app.add_middleware(
    CORSMiddleware,
    allow_origins=["https://saleem-57f1e.web.app", "http://localhost:5000"],
    allow_methods=["POST", "GET", "OPTIONS"],
    allow_headers=["*"],
)
```

**Conclusion:** the client compiles and the request format matches the
documented OpenAPI contract, but end-to-end prediction is currently blocked by
the tunnel being intermittently unavailable (502/503) and by the deployed
backend's HTTP 500. No successful response schema or prediction was observed,
and the UI does not claim otherwise.

## Verification

```bash
flutter pub get
flutter analyze          # no issues
flutter test             # parser/unit tests pass; see note below
flutter build apk --debug
```

Added tests in `test/mri_prediction_test.dart` cover flat and nested responses,
percentage conversion, rejection handling, raw JSON retention, and invalid
responses.

Note: `test/auth_signup_client_test.dart` has one pre-existing failure unrelated
to this integration. It expects a `saleem://auth-callback/reset-password`
action URL while the current auth implementation produces
`https://saleem-57f1e.web.app/reset-password.html`. This integration does not
modify authentication.

## Manual test flow

1. Sign in as a staff user.
2. Open **رفع صورة الرنين المغناطيسي**.
3. Select an examination, pick a PNG/JPG MRI image, and upload it.
4. Confirm or edit the age, choose the sex, then press
   **بدء تحليل الذكاء الاصطناعي**.
5. On success, the existing result page opens with the live prediction section
   and the full raw JSON.
6. On failure, the Arabic error appears, and the selected image/age/sex remain
   unchanged so the request can be retried.
7. The same live request can be started from **مهام الذكاء الاصطناعي** for an
   exam that already has an uploaded image.

## Troubleshooting

- **`backendUnavailable` with `status: null`:** the HTTP client threw a
  `ClientException` before receiving a response. The low-level cause is logged
  as `[SALEEM:mri_predict_client]` and a single retry is attempted. The tunnel
  was observed taking 25–55 seconds per request, so timeouts were raised to
  120s/180s. If the failure persists, the tunnel or the device network is down.
- **`imageDownload`:** the stored Cloudinary image could not be downloaded.
  Legacy `http://` URLs are upgraded to `https://` automatically.
- **HTTP 500:** backend/model issue; the app intentionally shows no result.
- **`نموذج الذكاء الاصطناعي غير مُعدّ`:** this came from the old Firestore
  queue (`startJob`) which required an active `ai_model_versions` document.
  All three analysis entry points (MRI upload, AI jobs, MRI viewer) now call
  `predictLive` instead.
- **Flutter web cannot connect:** the backend has no CORS headers. Run on
  Android, or ask the backend owner to enable CORS as shown above.
- **Verification page message:** open the tunnel URL in a browser, complete the
  LocalTunnel verification, then retry in the app. The app never bypasses it.
- **Tunnel URL expired:** start a new tunnel and rebuild/run with
  `--dart-define=SALEEM_API_BASE_URL=https://...`.
- **HTTP URL rejected:** use HTTPS. Cleartext is disabled by design.
