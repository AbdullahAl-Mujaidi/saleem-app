# SALEEM Firestore Schema and SQL Mapping

Firebase project: `saleem-57f1e`  
Source of truth for fields: `supabase/migrations/0001_initial_schema.sql` plus linking columns from 0010–0014.

Firestore is not a 1:1 table dump. Collections still represent every business entity. Relationships use stored IDs (same meaning as SQL FKs). Large files stay in object storage.

## 1. Collection plan

Document IDs:

- `users/{firebaseUid}` — Firebase Authentication UID (replaces `auth.users.id`).
- `user_roles/{firebaseUid}` — one document per user; `codes` is a small array of role codes (bounded, not unbounded growth).
- `roles/{roleCode}`, `permissions/{permissionCode}` — natural keys (`ADMIN`, `PATIENT.VIEW`, …).
- `role_permissions/{roleCode}__{permissionCode}` — junction.
- `email_lookup/{normalizedEmail}` — derived index for account linking (not a new clinical entity).
- All other clinical entities: Firestore auto-IDs (stable once assigned), with the SQL `id` stored as the document ID.

### Module A — Identity

| SQL table | Firestore | Notes |
|---|---|---|
| `roles` | `roles/{roleCode}` | Seeded catalogue |
| `permissions` | `permissions/{permissionCode}` | Seeded catalogue |
| `role_permissions` | `role_permissions/{role}__{perm}` | Seeded catalogue |
| `users` | `users/{uid}` | No `password_hash`. Privileged fields: `status`, `account_type` |
| `user_roles` | `user_roles/{uid}` | `{ codes: string[], assigned_by, assigned_at }` |
| `doctor_profiles` | `doctor_profiles/{uid}` | Same id as treating doctor user |
| `auth_tokens` | **omitted** | Firebase Auth issues verification and reset tokens |

### Module B — Patients

| SQL table | Firestore | Notes |
|---|---|---|
| `number_sequences` | `number_sequences/{sequence_key}` | Transactional increment |
| `patients` | `patients/{id}` | Adds `active_doctor_ids` (denormalised from assignments, small array) |
| `medical_records` | `medical_records/{id}` | Still 1:1 with `patient_id` unique |
| `medical_history_entries` | `medical_history_entries/{id}` | `medical_record_id` |
| `doctor_patient_assignments` | `doctor_patient_assignments/{id}` | `is_active`, `ended_at` |

### Module C — MRI

| SQL table | Firestore | Notes |
|---|---|---|
| `mri_examinations` | `mri_examinations/{id}` | Status machine unchanged |
| `mri_files` | `mri_files/{id}` | Metadata only; `storage_bucket` + `storage_key` |
| `examination_status_history` | `examination_status_history/{id}` | Append-only |

### Module D — AI

| SQL table | Firestore | Notes |
|---|---|---|
| `ai_models` | `ai_models/{id}` | Catalogue |
| `ai_model_versions` | `ai_model_versions/{id}` | One `is_active` per model (enforced in writes) |
| `ai_analysis_requests` | `ai_analysis_requests/{id}` | Flutter creates `QUEUED` only |
| `ai_request_files` | `ai_request_files/{autoId}` | Junction carrying `request_id` + `file_id` |
| `ai_results` | `ai_results/{id}` | **AI service / admin console only** to complete |
| `ai_result_artifacts` | `ai_result_artifacts/{id}` | Storage refs, not blobs |
| `ai_detected_regions` | `ai_detected_regions/{id}` | Per-result regions |

### Module E — Clinical review

| SQL table | Firestore | Notes |
|---|---|---|
| `doctor_reviews` | `doctor_reviews/{id}` | IN_PROGRESS → SUBMITTED |
| `region_review_decisions` | `region_review_decisions/{id}` | Per region verdict |
| `diagnoses` | `diagnoses/{id}` | `is_current`, `version_no` |
| `radiology_reports` | `radiology_reports/{id}` | OD-02 unused until activated |
| `clinical_notes` | `clinical_notes/{id}` | |
| `treatment_plans` | `treatment_plans/{id}` | `is_current`, `version_no` |
| `treatment_plan_items` | `treatment_plan_items/{id}` | Child of plan |

### Module F — Reporting

| SQL table | Firestore | Notes |
|---|---|---|
| `final_reports` | `final_reports/{id}` | DRAFT / APPROVED / SUPERSEDED |
| `report_files` | `report_files/{id}` | PDF refs only; unused until storage exists |
| `report_deliveries` | `report_deliveries/{id}` | Patient portal source |

### Module G — Operations

| SQL table | Firestore | Notes |
|---|---|---|
| `notifications` | `notifications/{id}` | Filtered by `recipient_user_id` |
| `audit_logs` | `audit_logs/{id}` | Append-only; no SQL partitions |
| `system_settings` | `system_settings/{setting_key}` | `ai.confidence_threshold`, `upload.max_size_mb` |
| — | `system/bootstrap` | Console-only first-admin email |

## 2. Numbering (race-safe)

Document `number_sequences/PATIENT_FILE_{year}` (`prefix` `SLM`), `EXAM_{year}` (`EX`), `REPORT_{year}` (`RP`).

A Firestore transaction reads `last_value`, increments, writes, and formats `{prefix}-{year}-{6 digits}`.

## 3. Status machines (unchanged codes)

Examinations: `PENDING_UPLOAD` → `UPLOADED` → `PROCESSING` → `ANALYSIS_COMPLETED` / `PROCESSING_FAILED` → `AWAITING_REVIEW` → `UNDER_REVIEW` → `REPORT_IN_PROGRESS` → `APPROVED` → `DELIVERED`.

AI request: `QUEUED` / `SENDING` / `PROCESSING` / `COMPLETED` / `FAILED`.

Reports: `DRAFT` / `APPROVED` / `SUPERSEDED`. Delivery: `PENDING` / `AVAILABLE` / `VIEWED` / `FAILED` / `REVOKED`.

## 4. Intentionally denormalised

- `patients.active_doctor_ids` — query assigned patients and enforce doctor rules without collection-group scans.
- `email_lookup` — O(1) email → uid for receptionist/admin linking.
- `user_roles.codes` — small role list for rules `get()` (avoids joining `roles` on every request).
- `final_reports.patient_id` — lets the patient portal and rules check ownership without scanning examinations.

These do not invent clinical meaning; they preserve SQL relationships under Firestore query limits.

## 5. What is not stored in Firestore

MRI binaries, overlays, report PDFs, password hashes, Firebase Admin credentials. `mri_files` stores metadata only; actual uploads are currently disabled (see `FIREBASE_MIGRATION_REPORT.md`).

## 6. Composite indexes

`firestore.indexes.json` contains the composite indexes used by the implemented queries (role-scoped patients, assignments, exams, AI results/jobs, doctor reviews, diagnoses, treatment plans, final reports, deliveries, and notifications). The role-scoped additions are `patients.user_id + created_at`, `patients.active_doctor_ids CONTAINS + created_at`, and `final_reports.patient_id + status + created_at`. Single-field equality/order queries use Firestore automatic indexes. Deploy the file together with `firestore.rules`.
