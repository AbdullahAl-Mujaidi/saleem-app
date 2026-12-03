# SALEEM Firebase Security Architecture

## 1. Authentication

- Provider: Firebase Authentication, email/password only.
- Application identity: Firebase UID = `users/{uid}` document ID.
- Email verification: required before a session is treated as signed in.
- Password reset: Firebase email; in-app `confirmPasswordReset` when an OOB code is present.
- Session persistence: Firebase Auth default persistence on Android.
- Staff/patient provisioning: secondary Firebase app `saleem-provisioning` so `createUserWithEmailAndPassword` never replaces the administrator or receptionist session.

Self-service registration may create only:

- `users/{uid}` with `account_type=HUMAN`, `status=ACTIVE`
- `user_roles/{uid}.codes = ['PATIENT']`

No client can assign `ADMIN`, `TREATING_DOCTOR`, `RECEPTIONIST`, `RADIOLOGY_STAFF`, `RADIOLOGIST`, or `AI_SERVICE` to itself.

## 2. First administrator (Spark, no Cloud Functions)

1. Create the Auth user in Firebase Console (Authentication).
2. Create `system/bootstrap` with `{ "firstAdminEmail": "you@domain", "consumed": false }`.
3. Sign in once in the app. The client writes `users/{uid}` and `user_roles/{uid}` with `ADMIN` only when the email matches and `consumed` is false, then sets `consumed: true`.
4. Remove or leave `consumed: true`. Do not leave `consumed: false` in production.

Alternatively, create `users/{uid}` and `user_roles/{uid}` (`codes: ["ADMIN"]`) directly in Firestore Console.

## 3. Role model (same codes as PostgreSQL)

`ADMIN`, `RECEPTIONIST`, `RADIOLOGY_STAFF`, `RADIOLOGIST` (inactive), `TREATING_DOCTOR`, `PATIENT`, `AI_SERVICE`.

Effective role for the UI is still chosen with the existing priority in `AuthRepositoryImpl.pickRole`.

## 4. Firestore rules (least privilege)

Deploy `firestore.rules`. Summary:

| Collection | Read | Write |
|---|---|---|
| `roles`, `permissions`, `role_permissions`, `system_settings` | Authenticated active human | Admin (seed) |
| `users` | Staff: all; patient: own | Create: self (email must match Auth token) or admin/bootstrap. Update: admin, or self limited to `full_name`, `phone`, `last_login_at`, `updated_at`. No client delete |
| `user_roles` | Signed-in (own + staff lists) | Admin; self create exactly `['PATIENT']` only after own profile exists; bootstrap `['ADMIN']` once |
| `doctor_profiles` | Reception/admin/doctor/radiology | Admin |
| `email_lookup` | Admin, receptionist | Admin, receptionist, or self only on the document whose ID is the Auth email |
| `patients` | Admin/reception/radiology; doctor if `active_doctor_ids`; patient if `user_id==uid` | Create/update: reception/admin. No delete |
| `medical_records`, `medical_history_entries` | Same as parent patient | Reception/admin/doctor (history) |
| `doctor_patient_assignments` | Staff as for patients | Reception/admin |
| `mri_examinations` | Via parent patient | Create: reception/admin/radiology. Status updates: authorised staff. No delete |
| `mri_files` | Via exam | Radiology/admin create metadata after storage upload |
| `examination_status_history` | Via exam | Create by staff performing the change |
| `ai_models`, `ai_model_versions` | Staff | Admin |
| `ai_analysis_requests`, `ai_request_files` | Staff who can view exam | Radiology/admin create QUEUED only; request updates denied to clients |
| `ai_results`, regions, artifacts | Staff who can view exam | **Denied to normal clients** (AI service / Console until Blaze Functions) |
| `doctor_reviews`, diagnoses, plans, items, clinical notes | Doctor assigned or admin | Treating doctor; `reviewer_id` / `authored_by` must be uid |
| `final_reports` | Doctor/admin/reception; patient only for an APPROVED report linked to their own patient file | Doctor create/update; no client delete |
| `report_deliveries` | Owner patient, delivering staff | Staff deliver; patient may only set own row to VIEWED and update view counters |
| `notifications` | Recipient only | Create: staff workflows; recipient may only set `status=READ` and `read_at` |
| `audit_logs` | Admin | Create authenticated (actor must be uid); no update/delete |
| `number_sequences` | Staff who register | Transactional update by those roles |
| `system/bootstrap` | Authenticated (email compare) | Bootstrap user may set `consumed` |

### Query scopes (rules are not filters)

List screens must send the same constraints as the rules:

| Collection | Client query |
|---|---|
| `patients` | Staff roles: no extra filter. Doctor: `where('active_doctor_ids', arrayContains: uid)`. Patient: `where('user_id', isEqualTo: uid)`. |
| `mri_examinations` | Staff roles: no extra filter. Patient/doctor: resolve accessible patient IDs first, then `where('patient_id', whereIn: ids)`. |
| `final_reports` | Doctor/receptionist/admin: no extra filter. Patient: `where('status', isEqualTo: 'APPROVED')` plus `where('patient_id', whereIn: ownIds)`. |
| `ai_analysis_requests` | Staff only; patient screens return an empty list without querying. |
| `users` | Staff list; patient reads only `users/{uid}`. |
| `report_deliveries` / `notifications` | `where('patient_id', isEqualTo: ownPatientId)` / `where('recipient_user_id', isEqualTo: uid)`. |

`firestore.indexes.json` adds the composite indexes required by the role-scoped `patients` and `final_reports` queries.

Clients cannot:

- Change their own `status` or `account_type`
- Change another user's Firebase Auth email from the admin screen (Admin SDK required; the app returns a clear error)
- Set another user's password directly (admin input triggers a Firebase reset email)
- Expand `user_roles.codes` beyond PATIENT (except bootstrap)
- Hard-delete clinical rows
- Write AI result documents
- Store binaries

## 5. Storage

MRI objects would remain in the existing Supabase Storage bucket, but its object policies require a Supabase Auth session. Firebase Auth is now the only application identity, so `MriObjectStorage` is a disabled boundary: upload and signed-URL methods return `AuthMessages.storageUnavailable` / `null` and no binary is written to Firestore. Enabling uploads requires either Firebase Storage on Blaze (or an otherwise Firebase-Auth-compatible bucket) or a trusted signed-upload backend. Firebase Storage is not enabled on Spark.

## 6. Testing rules

Use the Firestore emulator when the Firebase CLI is available:

```text
firebase emulators:start --only firestore,auth
```

The rules file was syntax-checked with:

```text
firebase deploy --only firestore:rules,firestore:indexes --dry-run --project saleem-57f1e
```

That command is a validation only; it does not publish rules. The same rules file was also loaded into a local Firestore emulator and exercised with 19 query cases covering admin/patient/doctor scopes: unfiltered staff queries succeed, unfiltered patient/doctor queries fail, role-scoped patient/exam/report queries succeed, AI jobs remain staff-only, and patient-owned user/report/delivery/notification reads succeed. All 19 cases passed. Deploy rules and indexes explicitly when you are ready; Console rule playground and role-by-role app runs remain the production gate.
