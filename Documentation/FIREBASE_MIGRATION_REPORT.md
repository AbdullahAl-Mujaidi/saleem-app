# SALEEM Firebase Migration Report

Date: 30 November 2026  
Project: `saleem-57f1e`  
Scope: `saleem_app/` only. The copies `saleem_app - Copy` and `saleem_app - Copy (2)` and all files under `supabase/migrations/` were left untouched.

## 1. Result summary

| Area | Status |
|---|---|
| Authentication | Firebase Auth is the only application provider. Supabase Auth is no longer initialized and no session is created. |
| Database | Cloud Firestore backs all seven repository contracts. |
| UI / UX / RTL | No layout, theme, navigation, or workflow widget was changed. Only provider labels and explanatory strings were corrected. |
| Roles / permissions | Same role codes and priority. Enforcement moved to `firestore.rules` plus profile checks; list queries are now scoped to the same rules. |
| Medical logic | Exam statuses, sequence formats, versioned reports, AI queue-only behaviour preserved. |
| MRI binaries | Not stored in Firestore. Upload/signed URLs explicitly disabled behind `MriObjectStorage`. |
| Tests | `flutter analyze --no-pub`: clean. `flutter test`: 27/27 passed. Firestore rules emulator: 19/19 query cases passed. |
| Android build | `flutter build apk --debug`: succeeded (one unrelated `rive_native` Kotlin-plugin warning). |
| Rules / indexes | `firebase deploy --only firestore:rules,firestore:indexes --dry-run --project saleem-57f1e`: compiled successfully. **Not deployed.** |

## 2. What changed in code

### Entry point and providers

- `lib/main.dart` now initializes Firebase only.
- `lib/core/firebase/firestore_backend.dart` adds `firestoreProvider`, `firebaseAuthProvider`, `runFirestore`, safe error mapping, numbering, audit, exam-status helpers, and role-aware query scope helpers (`FsRoles`, `currentFirestoreRoles`, `accessiblePatientIds`).
- `lib/core/firebase/firestore_paths.dart` keeps the SQL table names as Firestore collection names.
- `lib/app/di/injection.dart` still exposes the same seven repository providers.

### Repository migration matrix

| Repository | Firestore collections | Notes |
|---|---|---|
| `AuthRepositoryImpl` | `users`, `user_roles`, `email_lookup`, `patients` | Secondary app `saleem-provisioning` creates users without replacing the active session. Email verification is mandatory. Reset links use `saleem://auth-callback/reset-password`. |
| `AdminRepositoryImpl` | `users`, `user_roles`, `email_lookup`, `audit_logs` | Staff provisioning, role updates, status toggle, soft delete, audit log. Password changes trigger a Firebase reset email. |
| `PatientRepositoryImpl` | `patients`, `doctor_profiles`, `doctor_patient_assignments`, `medical_records`, `number_sequences`, `audit_logs` | `SLM-YYYY-NNNNNN` transaction preserved. `active_doctor_ids` kept for rules/queries. |
| `ExaminationRepositoryImpl` | `mri_examinations`, `mri_files`, `examination_status_history`, `ai_analysis_requests`, `audit_logs` | `EX-YYYY-NNNNNN` and full status machine preserved. Storage boundary returns a clear unavailable message. |
| `AiAnalysisRepositoryImpl` | `ai_analysis_requests`, `ai_request_files`, `ai_results`, `ai_detected_regions`, `doctor_reviews`, `ai_models`, `ai_model_versions` | Flutter only creates `QUEUED`; it never writes AI results. |
| `ReportRepositoryImpl` | `final_reports`, `diagnoses`, `treatment_plans`, `treatment_plan_items`, `doctor_reviews`, `report_deliveries`, `notifications`, `audit_logs` | `RP-YYYY-NNNNNN`, versioning, approval, delivery, and patient notification preserved. |
| `NotificationRepositoryImpl` | `notifications` | Recipient-owned inbox; mark-read is limited by rules. |

### Role-aware query scopes

Firestore rules are not filters, so every list query now carries the same constraint the rules enforce:

- `patients`: staff roles read without a filter; doctors use `active_doctor_ids array-contains uid`; patients use `user_id == uid`.
- `mri_examinations` and `final_reports`: non-staff screens first resolve accessible patient IDs, then query with `patient_id whereIn` (reports also constrain `status == APPROVED`).
- `ai_analysis_requests`: staff only; patients return an empty list without issuing a denied query.
- `users`: staff read the list; a patient reads only their own profile document.
- `report_deliveries` and `notifications`: filtered by `patient_id` / `recipient_user_id` as required by the rules.

New composite indexes cover `patients.user_id + created_at`, `patients.active_doctor_ids CONTAINS + created_at`, and `final_reports.patient_id + status + created_at`.

### Storage boundary

`lib/core/storage/mri_storage.dart` defines `MriObjectStorage`. The wired implementation is `DisabledMriObjectStorage`, so:

- `attachMri` returns `UploadFailure(AuthMessages.storageUnavailable)`.
- `signedUrl` returns `null`.
- No MRI/PDF bytes are ever written to Firestore or logged.

## 3. Firebase Console setup required

1. **Authentication → Sign-in method:** enable Email/Password.
2. **Authentication → Templates:** configure the password-reset template; optionally add a custom domain if you use one.
3. **Android app:** register SHA-1/SHA-256 fingerprints in Firebase Console for `com.example.saleem_app` if Google/Firebase sign-in helpers or Dynamic Links are later added. The existing `saleem` / `auth-callback` intent filter already matches the reset link.
4. **First administrator (Spark):**
   - Create the Auth user in Console.
   - Create `system/bootstrap` with `firstAdminEmail` (exact Auth email) and `consumed: false`.
   - Sign in once in the app; it writes `users/{uid}` and `user_roles/{uid}.codes=['ADMIN']`, then sets `consumed: true`.
   - Alternatively create both documents directly in Console. Never leave `consumed: false` in production.
5. **Deploy rules and indexes:**

   ```text
   firebase deploy --only firestore:rules,firestore:indexes --project saleem-57f1e
   ```

   Only a `--dry-run` was performed during this migration.

6. **Seed reference catalogues** (`roles`, `permissions`, `role_permissions`, `doctor_profiles`, `ai_models`, `ai_model_versions`, `system_settings`) from the SQL migration data if the Firestore project is new. The app does not seed them from the client.

## 4. Known limitations (by design)

| Limitation | Reason | User-visible behaviour |
|---|---|---|
| MRI upload / signed URL unavailable | Supabase Storage object policies require a Supabase Auth session; Firebase Storage requires Blaze or a compatible bucket | Clear Arabic message pointing to this report |
| Admin password field sends a reset email | Firebase client cannot set another user's password; Admin SDK would require a trusted backend | Profile/role update succeeds; the user receives a reset email |
| Admin cannot change another user's Auth email | Requires Admin SDK email update | Clear Arabic error; create a new account and transfer roles |
| Status/delete are app-level soft controls | Disabling an Auth user at the IdP requires Admin SDK | Rules and profile parser block disabled/suspended users |
| AI results remain unwritten by the app | Only a trusted AI service may complete jobs | Jobs stay `QUEUED` until that service exists |
| Firebase quota emails | Spark/Auth quotas depend on the project | Safe Arabic messages; no technical text shown |

## 5. What remains Supabase-related

- `supabase_flutter` remains in `pubspec.yaml` and `core/supabase/` files remain for reference and any future trusted storage work.
- `core/supabase/saleem_backend.dart` and `saleem_config.dart` are **not used by the app at runtime**; no Supabase client is initialized.
- `supabase/migrations/0001`–`0014` were read only and were not modified or deleted.
- The Supabase Storage bucket `saleem-mri` is the intended future destination, but it is not called by the app until a Firebase-Auth-compatible upload path exists.

## 6. Verification commands run

```text
flutter analyze --no-pub
flutter test
flutter build apk --debug
firebase deploy --only firestore:rules,firestore:indexes --dry-run --project saleem-57f1e
<local Firestore emulator loaded with firestore.rules + rules query test script>
```

Results: analyze clean, 27 Flutter tests passed, debug APK built, rules compiled successfully, and 19/19 rule-query cases passed under the local Firestore emulator (admin/patient/doctor scopes, exams, reports, deliveries, notifications, AI jobs, user docs). The Firebase dry run intentionally did not publish rules or indexes.
