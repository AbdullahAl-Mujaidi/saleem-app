# SALEEM | سليم

Flutter client for the SALEEM brain-MRI workflow. The app is backed by
**Firebase Authentication** and **Cloud Firestore**, with **Cloudinary**
(unsigned upload preset) used during the development/testing phase for MRI
examination image uploads.

## Run

Firebase configuration is provided via `lib/firebase_options.dart` and
`android/app/google-services.json`. No `--dart-define` flags are required to
start the app:

```bash
flutter pub get
flutter run
```

## Backend Services

- **Authentication:** Firebase Authentication (Email/Password), with email
  verification enforcement, password reset deep links (`app_links`), and an
  isolated secondary Firebase app (`saleem-provisioning`) for staff/patient
  account creation without replacing the active session.
- **Database:** Cloud Firestore (`firestore.rules`, `firestore.indexes.json`).
  Collection names and helpers are defined in
  `lib/core/firebase/firestore_paths.dart` and
  `lib/core/firebase/firestore_backend.dart`.
- **MRI Image Storage (Testing Phase):** Cloudinary unsigned image upload via
  `lib/core/storage/cloudinary_service.dart` and
  `lib/core/config/cloudinary_config.dart`, storing `secure_url` and metadata in
  Firestore `mri_files`. See `Documentation/CLOUDINARY_TESTING_INTEGRATION.md`.

## Security & Rules

Deploy Firestore security rules and composite indexes with Firebase CLI:

```bash
firebase deploy --only firestore:rules,firestore:indexes --project saleem-57f1e
```

See `Documentation/FIREBASE_SECURITY.md` and `Documentation/FIRESTORE_SCHEMA.md`
for details on roles, permissions, and collection schemas.

## Known prototype area

The optional radiologist report screen (screen 9, OD-02) remains an explicitly
labelled prototype because that role is not approved in the use-case
specification. PDF generation/printing is reported as unavailable rather than
mocked.

## Verification

```bash
flutter analyze
flutter test
flutter build apk --debug
```
