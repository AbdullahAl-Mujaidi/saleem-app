import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/mri_sample_view.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../patients/domain/entities/patient.dart';

class MriViewerPage extends ConsumerStatefulWidget {
  const MriViewerPage({super.key, this.examId});

  final String? examId;

  @override
  ConsumerState<MriViewerPage> createState() => _MriViewerPageState();
}

class _ViewerData {
  const _ViewerData(this.exam, this.patient, this.imageUrl);

  final Examination? exam;
  final Patient? patient;
  final String? imageUrl;
}

class _MriViewerPageState extends ConsumerState<MriViewerPage> {
  final TransformationController _transformCtrl = TransformationController();
  double zoom = 1;
  bool overlay = true;
  bool _predicting = false;
  String? _loadedExamId;
  Future<_ViewerData>? _viewerFuture;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _setZoom(double next) {
    setState(() => zoom = next);
    _transformCtrl.value = Matrix4.diagonal3Values(next, next, 1);
  }

  Future<_ViewerData> _loadViewerData(String examId) async {
    final exam = await ref.read(examinationRepositoryProvider).getById(examId);
    if (exam == null) return const _ViewerData(null, null, null);
    final cloudinaryUrl = exam.mriFile?.imageUrl;
    final storagePath = exam.mriFile?.storagePath;
    final results = await Future.wait<Object?>([
      ref.read(patientRepositoryProvider).getById(exam.patientId),
      if (cloudinaryUrl != null)
        Future<String?>.value(cloudinaryUrl)
      else if (storagePath != null)
        ref.read(examinationRepositoryProvider).signedUrl(storagePath)
      else
        Future<String?>.value(null),
    ]);
    return _ViewerData(exam, results[0] as Patient?, results[1] as String?);
  }

  Future<void> _refresh() async {
    final id = widget.examId ?? ref.read(selectionProvider).examId;
    if (id == null) return;
    ref.read(firestoreCacheProvider).invalidateTags(const [
      CacheTags.exams,
      CacheTags.patients,
    ]);
    final future = _loadViewerData(id);
    setState(() {
      _loadedExamId = id;
      _viewerFuture = future;
    });
    await future;
  }

  Future<void> _startAi(Examination exam) async {
    if (_predicting) return;
    setState(() => _predicting = true);
    try {
      final result = await ref
          .read(aiAnalysisRepositoryProvider)
          .predictLive(examId: exam.id);
      if (!mounted) return;
      if (result case Success(:final value)) {
        ref.read(selectionProvider.notifier).selectJob(value.id);
        context.push('/app/ai-result/${value.id}');
      } else if (result case Err(:final failure)) {
        showToast(context, failure.message, color: AppColors.danger);
      }
    } finally {
      if (mounted) setState(() => _predicting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider).valueOrNull?.role;
    final isPatient = role == UserRole.patient;
    final canChangeImage = role == UserRole.radiology;
    final id = widget.examId ?? ref.watch(selectionProvider).examId;
    ref.listen<int>(clinicTickProvider, (_, _) {
      if (mounted && id != null) {
        setState(() {
          _loadedExamId = id;
          _viewerFuture = _loadViewerData(id);
        });
      }
    });
    if (id == null) {
      return const SaleemPage(
        title: 'عارض الرنين',
        children: [
          EmptyState(
            title: 'لم يتم اختيار فحص',
            subtitle: 'اختر فحصاً من قائمة الفحوصات لعرض صورته.',
          ),
        ],
      );
    }
    if (_viewerFuture == null || _loadedExamId != id) {
      _loadedExamId = id;
      _viewerFuture = _loadViewerData(id);
    }

    return FutureBuilder<_ViewerData>(
      future: _viewerFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'عارض الرنين',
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
            title: 'عارض الرنين',
            children: [
              ErrorState(
                message: 'تعذر تحميل بيانات الفحص.',
                onRetry: _refresh,
              ),
            ],
          );
        }
        final data = snapshot.data!;
        final exam = data.exam;
        final patient = data.patient;
        if (exam == null) {
          return const SaleemPage(
            title: 'عارض الرنين',
            children: [EmptyState(title: 'لم يتم العثور على الفحص')],
          );
        }
        final storagePath = exam.mriFile?.storagePath;
        final cloudinaryUrl = exam.mriFile?.imageUrl;
        final url = data.imageUrl;

        final imageCanvas = Container(
          height: isPatient ? 360 : 320,
          decoration: BoxDecoration(
            color: AppColors.mriBg,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  transformationController: _transformCtrl,
                  minScale: 1.0,
                  maxScale: 4.0,
                  onInteractionEnd: (_) {
                    final scale = _transformCtrl.value.getMaxScaleOnAxis();
                    if ((scale - zoom).abs() > 0.05) {
                      setState(() => zoom = scale.clamp(1.0, 4.0));
                    }
                  },
                  child: url != null
                      ? Image.network(
                          url,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: double.infinity,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            );
                          },
                          errorBuilder: (_, _, _) => const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white54,
                                  size: 44,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'تعذر تحميل صورة الفحص من الخادم',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : MriSampleView(
                          height: isPatient ? 360 : 320,
                          scale: 1,
                          showOverlay: overlay,
                        ),
                ),
              ),
              if (!isPatient)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${zoom.toStringAsFixed(1)}x · اسحب للتحريك والتكبير',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

        if (isPatient) {
          return SaleemPage(
            title: 'صورة الفحص',
            onRefresh: _refresh,
            children: [
              InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exam.type,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'تاريخ الفحص: ${formatDateAr(exam.date)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              imageCanvas,
            ],
          );
        }

        return SaleemPage(
          title: 'عارض صور الرنين',
          onRefresh: _refresh,
          children: [
            imageCanvas,
            if (storagePath == null && cloudinaryUrl == null)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.sm),
                child: AlertBanner(
                  type: AlertType.info,
                  message: 'لم تُرفع صورة لهذا الفحص بعد؛ يُعرض نموذج توضيحي لأدوات الفحص.',
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            InfoCard(
              title: 'أدوات العرض',
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'التكبير',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: zoom.clamp(1.0, 2.5),
                          min: 1,
                          max: 2.5,
                          divisions: 15,
                          label: '${zoom.toStringAsFixed(1)}x',
                          onChanged: _setZoom,
                        ),
                      ),
                      Text(
                        '${zoom.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: overlay,
                      title: const Text(
                        'إظهار مناطق الاهتمام',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        url != null
                            ? 'تتوفر طبقة مناطق الاهتمام للصور المدعومة فقط'
                            : 'إبراز المنطقة المشتبه بها على المعاينة',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      onChanged: (v) => setState(() => overlay = v),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: GhostButton(
                          label: 'إعادة الضبط',
                          icon: Icons.refresh,
                          onPressed: () {
                            _setZoom(1);
                            setState(() => overlay = true);
                          },
                        ),
                      ),
                      if (canChangeImage) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            label: 'تغيير الصورة',
                            icon: Icons.cloud_upload_outlined,
                            onPressed: () => context.push('/app/mri-upload'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            InfoCard(
              title: 'معلومات الفحص والصورة',
              child: Column(
                children: [
                  ReportRow(
                    label: 'المريض',
                    value: patient?.name ?? 'غير معروف',
                  ),
                  ReportRow(label: 'نوع الفحص', value: exam.type),
                  ReportRow(
                    label: 'تاريخ الفحص',
                    value: formatDateAr(exam.date),
                  ),
                  ReportRow(
                    label: 'اسم الملف',
                    value: exam.mriFile?.name ?? 'غير مرفق',
                  ),
                  ReportRow(
                    label: 'الحجم',
                    value: exam.mriFile?.sizeLabel ?? '—',
                  ),
                  ReportRow(
                    label: 'النوع',
                    value: exam.mriFile?.typeLabel ?? 'نموذج معاينة',
                  ),
                ],
              ),
            ),
            const AlertBanner(
              type: AlertType.ai,
              message: AppConstants.researchAiDisclaimerAr,
            ),
            const SizedBox(height: AppSpacing.md),
            if (exam.aiJobId != null)
              PrimaryButton(
                label: 'عرض نتيجة الذكاء الاصطناعي',
                icon: Icons.auto_awesome,
                onPressed: () {
                  ref.read(selectionProvider.notifier).selectJob(exam.aiJobId!);
                  context.push('/app/ai-result/${exam.aiJobId}');
                },
              )
            else
              PrimaryButton(
                label: 'بدء تحليل الذكاء الاصطناعي',
                icon: Icons.auto_awesome,
                loading: _predicting,
                onPressed: _predicting ? null : () => _startAi(exam),
              ),
          ],
        );
      },
    );
  }
}
