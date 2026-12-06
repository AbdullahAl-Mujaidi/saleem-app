import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/storage/cloudinary_service.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../patients/domain/entities/patient.dart';

class MriUploadPage extends ConsumerStatefulWidget {
  const MriUploadPage({super.key});

  @override
  ConsumerState<MriUploadPage> createState() => _MriUploadPageState();
}

class _UploadPageData {
  const _UploadPageData(this.exams, this.patientNames, this.patientsById);
  final List<Examination> exams;
  final Map<String, String> patientNames;
  final Map<String, Patient> patientsById;
}

class _MriUploadPageState extends ConsumerState<MriUploadPage> {
  String? examId;
  XFile? picked;
  Uint8List? bytes;
  String? error;
  bool uploading = false;
  bool uploaded = false;
  bool predicting = false;
  String? uploadedImageUrl;
  final ageController = TextEditingController();
  String sex = 'UNKNOWN';
  late Future<_UploadPageData> _dataFuture;

  CloudinaryService get _cloudinary => ref.read(cloudinaryServiceProvider);

  @override
  void initState() {
    super.initState();
    examId = ref.read(selectionProvider).examId;
    _dataFuture = _load();
  }

  @override
  void dispose() {
    ageController.dispose();
    super.dispose();
  }

  Future<_UploadPageData> _load() async {
    final results = await Future.wait([
      ref.read(examinationRepositoryProvider).getAll(),
      ref.read(patientRepositoryProvider).getPatients(),
    ]);
    final exams = results[0] as List<Examination>;
    final patients = results[1] as List<Patient>;
    final names = <String, String>{for (final p in patients) p.id: p.name};
    final patientsById = <String, Patient>{for (final p in patients) p.id: p};
    final data = _UploadPageData(exams, names, patientsById);

    final available = _activeExams(exams);
    Examination? selected;
    for (final exam in available) {
      if (exam.id == examId) {
        selected = exam;
        break;
      }
    }
    selected ??= available.isEmpty ? null : available.first;
    if (selected != null) {
      examId ??= selected.id;
      if (ageController.text.trim().isEmpty) {
        _applyPatientDefaults(selected, patientsById);
      }
    }
    return data;
  }

  List<Examination> _activeExams(List<Examination> exams) => exams
      .where(
        (e) =>
            e.status == ExamStatus.pendingUpload ||
            e.status == ExamStatus.uploaded ||
            e.status == ExamStatus.processing,
      )
      .toList();

  void _applyPatientDefaults(
    Examination exam,
    Map<String, Patient> patientsById,
  ) {
    final patient = patientsById[exam.patientId];
    if (patient == null) {
      ageController.text = '';
      sex = 'UNKNOWN';
      return;
    }
    ageController.text = patient.age > 0 ? patient.age.toString() : '';
    sex = _sexCode(patient.gender);
  }

  String _sexCode(String value) {
    switch (value.trim().toUpperCase()) {
      case 'F':
      case 'FEMALE':
      case 'أنثى':
        return 'F';
      case 'M':
      case 'MALE':
      case 'ذكر':
        return 'M';
      default:
        return 'UNKNOWN';
    }
  }

  Future<void> _refresh() async {
    ref.read(firestoreCacheProvider).invalidateTags(const [
      CacheTags.exams,
      CacheTags.patients,
    ]);
    final future = _load();
    setState(() => _dataFuture = future);
    await future;
  }

  Future<void> _pick() async {
    setState(() => error = null);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final data = await file.readAsBytes();
      if (!mounted) return;
      final validation = _cloudinary.validate(bytes: data, fileName: file.name);
      if (validation != null) {
        setState(() => error = validation.message);
        return;
      }
      setState(() {
        picked = file;
        bytes = data;
        uploaded = false;
        uploadedImageUrl = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = 'تعذر اختيار الصورة: $e');
    }
  }

  Future<void> _upload() async {
    if (picked == null || bytes == null || examId == null) {
      setState(() => error = 'اختر فحصاً وصورة أولاً.');
      return;
    }
    setState(() {
      uploading = true;
      error = null;
    });
    try {
      final sizeMb = bytes!.lengthInBytes / (1024 * 1024);
      final result = await ref
          .read(examinationRepositoryProvider)
          .attachMri(
            examId: examId!,
            file: MriFileInfo(
              name: picked!.name,
              sizeLabel: '${sizeMb.toStringAsFixed(1)} ميجابايت',
              typeLabel: picked!.name.split('.').last.toUpperCase(),
              localPath: picked!.path,
              bytes: bytes,
              mimeType: picked!.mimeType,
            ),
          );
      if (!mounted) return;
      switch (result) {
        case Success(:final value):
          ref.read(clinicTickProvider.notifier).state++;
          setState(() {
            uploaded = true;
            uploading = false;
            uploadedImageUrl = value.mriFile?.imageUrl;
          });
          showToast(
            context,
            'تم رفع صورة الفحص وحفظها بنجاح.',
            color: AppColors.success,
          );
        case Err(:final failure):
          setState(() {
            uploading = false;
            error = failure.message;
          });
      }
    } on UploadFailure catch (e) {
      if (!mounted) return;
      setState(() {
        uploading = false;
        error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        uploading = false;
        error = 'حدث خطأ غير متوقع أثناء الرفع: $e';
      });
    }
  }

  Future<void> _startAi() async {
    if (predicting) return;
    if (examId == null) {
      setState(() => error = 'اختر فحصاً أولاً.');
      return;
    }

    final age = int.tryParse(ageController.text.trim());
    if (age == null || age < 0 || age > 130) {
      setState(() => error = 'أدخل عمراً صالحاً بين 0 و130 سنة.');
      return;
    }
    if (!const <String>{'M', 'F', 'UNKNOWN'}.contains(sex)) {
      setState(() => error = 'اختر جنس المريض أولاً.');
      return;
    }

    setState(() {
      predicting = true;
      error = null;
    });

    try {
      final result = await ref
          .read(aiAnalysisRepositoryProvider)
          .predictLive(
            examId: examId!,
            imageBytes: bytes,
            imageName: picked?.name,
            age: age,
            sex: sex,
          );
      if (!mounted) return;
      switch (result) {
        case Success(:final value):
          ref.read(selectionProvider.notifier).selectJob(value.id);
          setState(() => predicting = false);
          context.push('/app/ai-result/${value.id}');
        case Err(:final failure):
          setState(() {
            predicting = false;
            error = failure.message;
          });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        predicting = false;
        error = 'حدث خطأ غير متوقع أثناء التحليل. حاول مجددًا.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(clinicTickProvider, (_, _) {
      if (mounted) {
        setState(() => _dataFuture = _load());
      }
    });
    return FutureBuilder<_UploadPageData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'رفع صورة الرنين',
            children: [
              Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          );
        }
        if (snapshot.hasError) {
          return SaleemPage(
            title: 'رفع صورة الرنين',
            children: [
              ErrorState(message: 'تعذر تحميل الفحوصات.', onRetry: _refresh),
            ],
          );
        }

        final data = snapshot.data!;
        final exams = data.exams
            .where(
              (e) =>
                  e.status == ExamStatus.pendingUpload ||
                  e.status == ExamStatus.uploaded ||
                  e.status == ExamStatus.processing,
            )
            .toList();

        if (exams.isEmpty) {
          return SaleemPage(
            title: 'رفع صورة الرنين',
            onRefresh: _refresh,
            children: [
              const EmptyState(
                title: 'لا توجد فحوصات بانتظار الرفع',
                subtitle: 'سجّل فحصاً جديداً أولاً لرفع صورته.',
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'تسجيل فحص جديد',
                icon: Icons.add,
                onPressed: () => context.go('/app/register-exam'),
              ),
            ],
          );
        }

        final examIds = exams.map((e) => e.id).toSet();
        if (examId == null || !examIds.contains(examId)) {
          examId = exams.first.id;
        }
        final dropdownValue = examIds.contains(examId) ? examId : null;

        Examination? selectedExam;
        for (final exam in exams) {
          if (exam.id == dropdownValue) {
            selectedExam = exam;
            break;
          }
        }
        final storedImageUrl =
            picked == null && bytes == null && uploadedImageUrl == null
            ? selectedExam?.mriFile?.imageUrl
            : null;
        final displayUrl = uploadedImageUrl ?? storedImageUrl;
        final storedFile = picked == null ? selectedExam?.mriFile : null;
        final hasUploadedImage =
            uploaded || (picked == null && selectedExam?.mriFile != null);

        return SaleemPage(
          title: 'رفع صورة الرنين المغناطيسي',
          onRefresh: _refresh,
          children: [
            const AlertBanner(
              type: AlertType.info,
              message: 'الصيغ المدعومة حالياً في هذه البيئة: PNG / JPG (بحد أقصى 50 ميجابايت).',
            ),
            const SizedBox(height: AppSpacing.sm),
            const AlertBanner(
              type: AlertType.ai,
              message: AppConstants.researchAiDisclaimerAr,
            ),
            const SizedBox(height: AppSpacing.md),
            InfoCard(
              title: 'الفحص المستهدف',
              child: SaleemDropdownField<String>(
                label: 'اختر الفحص',
                value: dropdownValue,
                items: [
                  for (final e in exams)
                    DropdownMenuItem(
                      value: e.id,
                      child: Text(
                        '${data.patientNames[e.patientId] ?? 'مريض'} — ${e.type} (${formatDateAr(e.date)})',
                      ),
                    ),
                ],
                onChanged: predicting
                    ? null
                    : (v) {
                        Examination? next;
                        for (final exam in data.exams) {
                          if (exam.id == v) {
                            next = exam;
                            break;
                          }
                        }
                        setState(() {
                          examId = v;
                          picked = null;
                          bytes = null;
                          uploaded = false;
                          uploadedImageUrl = null;
                          error = null;
                          if (next != null) {
                            _applyPatientDefaults(next, data.patientsById);
                          }
                        });
                      },
              ),
            ),
            InfoCard(
              title: 'بيانات التحليل',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SaleemTextField(
                    label: 'العمر (بالسنوات) *',
                    controller: ageController,
                    hint: 'مثال: 45',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.cake_outlined,
                  ),
                  Text('الجنس *', style: AppTextStyles.label),
                  const SizedBox(height: AppSpacing.sm),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'M', label: Text('ذكر')),
                      ButtonSegment(value: 'F', label: Text('أنثى')),
                      ButtonSegment(value: 'UNKNOWN', label: Text('غير محدد')),
                    ],
                    selected: {sex},
                    onSelectionChanged: predicting
                        ? null
                        : (selection) {
                            if (selection.isNotEmpty) {
                              setState(() => sex = selection.first);
                            }
                          },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'تُرسل هذه القيم مع صورة الرنين إلى خدمة التحليل مباشرة.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SectionTitle('معاينة الصورة'),
            InkWell(
              onTap: uploading || predicting ? null : _pick,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                height: 220,
                decoration: BoxDecoration(
                  color: displayUrl != null || bytes != null
                      ? AppColors.mriBg
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: displayUrl != null || bytes != null
                        ? AppColors.mriBg
                        : AppColors.primary.withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: displayUrl != null
                    ? Image.network(
                        displayUrl,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: 220,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          );
                        },
                        errorBuilder: (_, _, _) => const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white54,
                                size: 40,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'تعذر تحميل المعاينة',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      )
                    : bytes != null
                    ? Image.memory(
                        bytes!,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: 220,
                      )
                    : const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: AppColors.primaryLight,
                              child: Icon(
                                Icons.add_photo_alternate_outlined,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                            SizedBox(height: AppSpacing.md),
                            Text(
                              'اضغط لاختيار صورة الرنين المغناطيسي',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'PNG أو JPG · حد أقصى 50 ميجابايت',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (picked != null || storedFile != null)
              InfoCard(
                title: picked != null
                    ? 'معلومات الملف المختار'
                    : 'الصورة المحفوظة',
                child: Column(
                  children: [
                    ReportRow(
                      label: 'اسم الملف',
                      value: picked?.name ?? storedFile!.name,
                    ),
                    ReportRow(
                      label: 'الحجم',
                      value: picked != null
                          ? '${(bytes!.lengthInBytes / 1024).toStringAsFixed(0)} كيلوبايت'
                          : storedFile!.sizeLabel,
                    ),
                    ReportRow(
                      label: 'النوع',
                      value: picked != null
                          ? picked!.name.split('.').last.toUpperCase()
                          : storedFile!.typeLabel,
                    ),
                  ],
                ),
              ),
            if (uploading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.base),
                child: Column(
                  children: [
                    LinearProgressIndicator(color: AppColors.primary),
                    SizedBox(height: AppSpacing.sm),
                    Text(
                      'جارٍ رفع الصورة وحفظها…',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            if (predicting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.base),
                child: Column(
                  children: [
                    LinearProgressIndicator(color: AppColors.accent),
                    SizedBox(height: AppSpacing.sm),
                    Text(
                      'جارٍ إرسال الصورة إلى خدمة التحليل… قد يستغرق ذلك حتى دقيقتين.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            if (error != null) ...[
              AlertBanner(type: AlertType.error, message: error!),
              const SizedBox(height: AppSpacing.md),
            ],
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: picked == null ? 'اختيار صورة' : 'تغيير الصورة',
                    icon: Icons.photo_library_outlined,
                    onPressed: uploading || predicting ? null : _pick,
                  ),
                ),
                if (picked != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: GhostButton(
                      label: 'إزالة',
                      icon: Icons.close,
                      onPressed: uploading || predicting
                          ? null
                          : () => setState(() {
                              picked = null;
                              bytes = null;
                              uploaded = false;
                              uploadedImageUrl = null;
                            }),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (picked != null && !uploaded)
              PrimaryButton(
                label: 'رفع وحفظ الصورة',
                icon: Icons.cloud_upload_outlined,
                loading: uploading,
                onPressed: predicting ? null : _upload,
              )
            else if (hasUploadedImage)
              PrimaryButton(
                label: 'بدء تحليل الذكاء الاصطناعي',
                icon: Icons.auto_awesome,
                loading: predicting,
                onPressed: predicting ? null : _startAi,
              )
            else
              const PrimaryButton(
                label: 'اختر صورة للرفع أولاً',
                icon: Icons.cloud_upload_outlined,
                onPressed: null,
              ),
            if (error != null && !uploading && !predicting && picked != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: GhostButton(
                  label: 'إعادة محاولة الرفع',
                  onPressed: _upload,
                ),
              ),
          ],
        );
      },
    );
  }
}
