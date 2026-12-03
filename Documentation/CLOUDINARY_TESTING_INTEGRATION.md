# Cloudinary Integration (Development / Testing Only)

## Scope

Direct unsigned image uploads from Flutter to Cloudinary for examination images
during the **development and testing phase only**, using non-sensitive sample
images.

> **Not production-ready medical storage.** The upload preset is unsigned and
> therefore public. No API key or API secret is used or stored anywhere.

## Configuration

- Cloud name: `fk7eig9w`
- Upload preset: `saleem_upload`
- Upload mode: unsigned
- Resource type: `image`
- Folder: `saleem/examinations`
- Endpoint: `POST https://api.cloudinary.com/v1_1/fk7eig9w/image/upload`

Settings live in `lib/core/config/cloudinary_config.dart`.

## Workflow

1. User selects an image from the existing **MRI Upload** screen using the
   existing `image_picker` gallery flow.
2. Format (PNG/JPG/JPEG/WEBP/BMP) and size (max 50 MB) are validated.
3. Bytes are posted directly to the Cloudinary Image Upload API as multipart
   form data with `upload_preset` (no key/secret).
4. `secure_url` and `public_id` are stored as **new fields on the existing**
   `mri_files` document tied to the existing `mri_examinations` document. No new
   collection and no database architecture change.
5. The image is shown on the upload screen after success and in the existing MRI
   viewer (`/app/mri-viewer`), which reads the stored `secure_url`.
6. Loading, error (typed `UploadFailure`/`AuthFailure`) and success states reuse
   the app's existing banners, buttons and toasts; navigation is unchanged.

## Cloudinary preset requirements

In Cloudinary → Settings → Upload → Upload presets, the preset `saleem_upload`
must have **Signing Mode = Unsigned** (not Signed). There is no separate
account-level switch: signing mode is per preset.

- Use the exact lowercase name `saleem_upload` (no leading/trailing spaces).
- The preset must exist in the **same product environment** whose cloud name is
  `fk7eig9w`. Presets are not shared between product environments; if the
  account has several, the same name can exist in two environments with
  different signing modes.
- Allow the folder `saleem/examinations` (or leave folder unrestricted).
- Keep the resource type `image` (this is already in the endpoint URL
  `/image/upload`; it is deliberately **not** sent as a form field because
  unsigned uploads only allow a limited parameter set).

### Error seen during testing: `Upload preset must be whitelisted for unsigned uploads`

This means the preset is currently configured for **Signed** uploads. Fix it in
the Cloudinary Console:

1. Log in and select the product environment with cloud name `fk7eig9w`
   (check the environment selector if the account has more than one).
2. Open **Settings → Upload → Upload presets**.
3. Edit `saleem_upload` (or create it with exactly that name).
4. Set **Signing Mode** to **Unsigned** and save. Make sure the preset is not
   disabled/restricted.
5. Retry the upload in the app. No API key or secret is needed.

Verify independently with a small sample image (no key/secret):

```bash
curl -X POST https://api.cloudinary.com/v1_1/fk7eig9w/image/upload \
  -F "file=@sample.png" \
  -F "upload_preset=saleem_upload"
```

A successful response contains `secure_url` and `public_id`.

The app now detects this specific server message and shows the actionable
Arabic banner instead of a generic failure. Technical details are written only
to the debug console (`[SALEEM:cloudinary_upload_status]`).

## Manual testing instructions

1. Sign in with a Firebase Auth staff account that has radiology upload rights.
2. Register a patient and an examination, or use an existing pending exam.
3. Go to **رفع صورة الرنين المغناطيسي**, pick a small non-sensitive sample
   image (PNG/JPG, < 50 MB), then tap **رفع الصورة**.
4. Confirm the progress indicator, success toast, and that the uploaded image
   is displayed from Cloudinary.
5. Leave the upload screen and enter it again for the same exam. The image is
   now read back from the saved examination document and is displayed again
   (no need to re-select the local file). The AI button also remains available
   for an exam that already has an image.
6. Open the patient file → the exam → the MRI viewer and confirm the same image
   appears with its `public_id` in the metadata card. The treating doctor can
   open the same viewer and the AI result to verify it, but **تغيير الصورة** is
   hidden for the doctor — it only appears for the upload-permitted role.
7. Error checks: try a `.dcm` file, a file > 50 MB, and offline mode; each must
   show the existing error banner without crashing.
8. Sign in with the linked **patient** account. After login the app opens
   **بوابة تقارير المريض** directly (no blank dashboard). Under فحوصاتي, tap the
   image icon or **عرض صورة الفحص**; the viewer shows the image only — no zoom,
   metadata, upload or AI buttons. Delivered reports must show the doctor's
   medications/treatment instructions.

## Patient access note

`firestore.rules` allows a patient to read `mri_files` only through
`ownsExam(resource.data.examination_id)`, which verifies that the exam belongs
to the linked patient. No other patient's image can be read. Deploy the updated
rules before testing on a real project:

```bash
firebase deploy --only firestore:rules
```

The same rule file also lets a patient read `treatment_plans`,
`treatment_plan_items`, `diagnoses` and `doctor_reviews` for their own
examination. The last two mattered: an earlier denied read there aborted the
whole related-data load, so the treatment plan was silently skipped. The
repository now reads each related collection independently. Redeploying the
rules is required for both the image and the treatments.

The treating doctor's access to the image and AI result is unchanged.

## Automated checks run

- `flutter analyze` → no issues.
- `flutter test test/cloudinary_service_test.dart` → 9 tests passed.
- `flutter test` → 45 passed, 1 pre-existing unrelated failure in
  `auth_signup_client_test.dart` (app's reset URL is `https://`, test expects a
  custom scheme). This file was not modified.
