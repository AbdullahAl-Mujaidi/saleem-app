# SALEEM Firebase Migration Audit

Date: 30 November 2026  
Sources: `Documents/SALEEM_Database_Design` (extracted text at `Documentation/extracted/database_design_text.txt`), `saleem_app/supabase/migrations/` (0001–0014), Flutter `lib/`.

This audit was completed before and used to drive the application code switch. The implemented result and verification status are recorded in `FIREBASE_MIGRATION_REPORT.md`.

## 1. Current backend inventory

### Packages (`pubspec.yaml`)

| Package | Role before migration | After migration |
|---|---|---|
| `supabase_flutter` | Auth, PostgreSQL (PostgREST), Storage | Legacy package only: no client is initialized, no Auth session is created; Storage upload is disabled behind `MriObjectStorage` |
| `firebase_core` | Already initialized | Unchanged (`lib/firebase_options.dart`) |
| `firebase_auth` | Added, unused for app login | **Only authentication provider** |
| `cloud_firestore` | Not present | **Clinical and operational database** |

### Flutter entry and wiring

- Before: `lib/main.dart` initialized Firebase then Supabase Auth.
- After: `lib/main.dart` initializes Firebase only.
- Before: `lib/app/di/injection.dart` wired seven repositories to Supabase.
- After: the same seven contracts are backed by Firebase Auth and Cloud Firestore through `lib/core/firebase/`.
- `lib/core/supabase/saleem_backend.dart` and `lib/core/supabase/saleem_config.dart` remain as legacy/migration reference only; the app no longer reads `supabaseClientProvider`.

### Repositories and operations

| Repository | Tables / RPCs | Return models | Notes |
|---|---|---|---|
| `AuthRepositoryImpl` | Auth + `sa_current_profile`, `sa_ensure_self_profile`, `sa_auth_account_status` | `SessionUser`, `AuthSnapshot`, `SignUpResult` | Temporary Supabase client so admin/receptionist session was not replaced |
| `AdminRepositoryImpl` | `users`, `roles`, `user_roles`, `audit_logs`; `sa_admin_create_user`, `sa_admin_update_user`, `sa_set_user_status` | `SystemUser`, `AuditLog` | Staff provisioning via isolated sign-up |
| `PatientRepositoryImpl` | `patients`, `doctor_profiles`, `doctor_patient_assignments`; `sa_register_patient`, `sa_assign_doctor`, `sa_link_patient_account` | `Patient` | Nested `mri_examinations` embed |
| `ExaminationRepositoryImpl` | `mri_examinations`, `mri_files`; `sa_register_examination`, `sa_register_mri_file`; Storage `saleem-mri` | `Examination` | Radiology fallback insert when RPC role-blocked |
| `AiAnalysisRepositoryImpl` | `ai_analysis_requests` (+ nested results/regions/reviews); `sa_request_ai_analysis`, `sa_start_review`, `sa_submit_review` | `AiResult` | RPC does **not** fabricate AI results |
| `ReportRepositoryImpl` | `final_reports` + diagnoses/reviews/plans; `sa_save_diagnosis`, `sa_save_treatment_plan`, `sa_save_final_report`, `sa_approve_report`, `sa_deliver_report`, `sa_mark_report_viewed` | `MedicalReport` | Versioned clinical content |
| `NotificationRepositoryImpl` | `notifications`; `sa_mark_notification_read` | `AppNotification` | Own inbox only |

All seven repository method contracts are unchanged; their implementations now use `firestoreProvider`, `firebaseAuthProvider`, and `runFirestore`. No PostgREST RPC is called by the app.

### Authentication and account linking

- Login identifier: full email or demo short names (`admin`, `reception`, `radiology`, `doctor`, `patient`).
- Email verification required before a usable session.
- Self-signup may only receive role `PATIENT` (`sa_ensure_self_profile`).
- Receptionist links a patient file to an Auth UID (`0011`/`0012`).
- Administrator creates staff Auth accounts then links profiles (`0013`).
- `0014` exposed Auth account status to avoid duplicate sign-up and email quota burn.

### File storage (out of scope for this database cut)

- Bucket `saleem-mri` via Supabase Storage.
- Metadata in `mri_files` (bucket, key, checksum, MIME, size).
- Signed URLs, 300 seconds.
- Firebase Spark: Cloud Storage for Firebase is **not** assumed available. Supabase Storage is retained.

## 2. Design document vs implemented migrations

The Word document specifies **35 tables, 69 FKs, 7 modules**. Migration `0001_initial_schema.sql` implements those 35 tables.

| Area | Document intent | Implemented (migrations) | Difference |
|---|---|---|---|
| Identity | `users.id` is application UUID; hashes in `users` / `auth_tokens` | `users.id` **is** `auth.users.id`; passwords live in Supabase Auth; `auth_tokens` unused by Flutter | Auth identity is external; do not store password hashes in Firestore |
| Patient portal | OD-08 optional `patients.user_id` | Implemented and used | Keep |
| Radiologist | Inactive until OD-02 | Role exists, `is_active=false`; UI blocks creating the role | Keep inactive |
| AI results | Written only by AI service | `sa_store_ai_result` requires `AI_SERVICE`; Flutter never writes results | Preserve; jobs remain `QUEUED` until a trusted writer exists |
| Numbering | Row-locked sequences | `number_sequences` + `FOR UPDATE` in RPCs | Firestore transactions on `number_sequences/{key}` |
| Audit | Partitioned `audit_logs` | Monthly partitions + Flutter inserts | Single `audit_logs` collection (no SQL partitions) |
| Soft delete | Patients archived; MRI files `is_deleted` | Implemented | Keep |
| Object storage | Separate buckets for MRI / AI / reports | Only `saleem-mri` used by the app | Do not move binaries into Firestore |

Later migrations (0007, 0010–0014) add **account linking and admin user management**. Those workflows must survive the move to Firebase Auth.

## 3. Access patterns (screens)

1. Login / session restore / verification / password reset.
2. Admin: users, settings copy, audit list.
3. Reception: register patient, assign doctor, register exam, optional portal account.
4. Radiology: exam list, MRI upload, AI request, viewer (signed URL).
5. Doctor: assigned patients, AI review, diagnosis, treatment plan, report draft/approve/deliver.
6. Patient portal: delivered reports only.
7. Notifications inbox.

## 4. What must not change

UI, routing, roles, medical workflow, Arabic RTL, and repository method contracts. The MRI upload contract is kept, but the actual upload is explicitly disabled until a storage backend compatible with Firebase Auth is available.

## 5. Spark-plan constraints (must be explicit)

| Capability | Spark | Impact |
|---|---|---|
| Firebase Authentication (email/password) | Yes | Used |
| Cloud Firestore | Yes (limits) | Used |
| Cloud Storage for Firebase | Requires Blaze for new bucket access | **Not used**; MRI upload disabled with a clear in-app message |
| Cloud Functions / Admin SDK in production | Blaze | **Not used from the app**; AI results require a trusted writer |
| Looking up Auth users by email without a profile | Admin SDK | Use Firestore `email_lookup` + secondary Auth app sign-in retry |
| Setting another user’s password | Admin SDK | Admin “new password” field sends a **reset email** instead of writing Auth |
| Changing another user’s Auth email | Admin SDK | Not available from the admin screen; a clear error is returned |
| Disabling an Auth user at IdP | Admin SDK | App-level `users.status` + rules; Firebase Auth user remains until Console/Admin SDK |

Service-account keys must never be placed in the Flutter client.
