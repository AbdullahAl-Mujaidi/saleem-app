import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../patients/domain/entities/patient.dart';

class RegisterExaminationPage extends ConsumerStatefulWidget {
  const RegisterExaminationPage({super.key, this.patientId});

  final String? patientId;

  @override
  ConsumerState<RegisterExaminationPage> createState() =>
      _RegisterExaminationPageState();
}

class _RegisterExaminationPageState
    extends ConsumerState<RegisterExaminationPage> {
  String? selectedPatientId;
  String type = 'رنين الدماغ';
  final date = TextEditingController();
  final notes = TextEditingController();
  String? error;
  bool loading = false;

  static const _examTypes = [
    'رنين الدماغ',
    'رنين النخاع',
    'رنين المفاصل',
    'رنين الركبة',
  ];

  @override
  void initState() {
    super.initState();
    selectedPatientId =
        widget.patientId ?? ref.read(selectionProvider).patientId;
    date.text = DateTime.now().toIso8601String().split('T').first;
  }

  @override
  void dispose() {
    date.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(date.text) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      helpText: 'تاريخ الفحص',
    );
    if (picked != null && mounted) {
      setState(() => date.text = picked.toIso8601String().split('T').first);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (selectedPatientId == null || date.text.isEmpty) {
      setState(() => error = 'يرجى اختيار المريض وتاريخ الفحص.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });

    final result = await ref
        .read(examinationRepositoryProvider)
        .register(
          patientId: selectedPatientId!,
          type: type,
          date: date.text,
          technician:
              ref.read(authControllerProvider).valueOrNull?.name ?? 'الأشعة',
          notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
        );

    if (!mounted) return;
    setState(() => loading = false);
    switch (result) {
      case Success(:final value):
        ref.read(selectionProvider.notifier)
          ..selectExam(value.id)
          ..selectPatient(selectedPatientId!);
        ref.read(clinicTickProvider.notifier).state++;
        showToast(
          context,
          'تم تسجيل الفحص بنجاح.',
          color: AppColors.success,
        );
        context.go('/app/mri-upload');
      case Err(:final failure):
        setState(() => error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Patient>>(
      future: ref.watch(patientRepositoryProvider).getPatients(),
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final patients = snapshot.data ?? <Patient>[];
        if (selectedPatientId == null && patients.isNotEmpty) {
          selectedPatientId = patients.first.id;
        }
        return SaleemPage(
          title: 'تسجيل فحص جديد',
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                'سجّل بيانات الفحص للمتابعة إلى رفع صور الرنين المغناطيسي.',
                style: TextStyle(color: AppColors.textSecondary, height: 1.5),
              ),
            ),
            if (waiting)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              InfoCard(
                title: 'بيانات الفحص',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (patients.isEmpty)
                      const AlertBanner(
                        type: AlertType.warning,
                        message: 'لا يوجد مرضى مسجلون. يرجى تسجيل مريض أولاً.',
                      )
                    else
                      SaleemDropdownField<String>(
                        label: 'المريض *',
                        value: patients.any((p) => p.id == selectedPatientId)
                            ? selectedPatientId
                            : patients.first.id,
                        items: [
                          for (final p in patients)
                            DropdownMenuItem(
                              value: p.id,
                              child: Text('${p.name} — ${p.mrn}'),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => selectedPatientId = v),
                      ),
                    SaleemDropdownField<String>(
                      label: 'نوع الفحص *',
                      value: type,
                      items: [
                        for (final item in _examTypes)
                          DropdownMenuItem(value: item, child: Text(item)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => type = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.base),
                    SaleemTextField(
                      label: 'تاريخ الفحص *',
                      controller: date,
                      hint: 'اضغط لاختيار التاريخ',
                      readOnly: true,
                      onTap: _pickDate,
                      prefixIcon: Icons.calendar_today_outlined,
                      suffix: IconButton(
                        onPressed: _pickDate,
                        tooltip: 'اختيار التاريخ',
                        icon: const Icon(
                          Icons.date_range,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    SaleemTextField(
                      label: 'ملاحظات',
                      controller: notes,
                      hint: 'أعراض أو تعليمات خاصة بالفحص',
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              if (error != null) ...[
                AlertBanner(type: AlertType.error, message: error!),
                const SizedBox(height: AppSpacing.md),
              ],
              PrimaryButton(
                label: 'تسجيل الفحص والمتابعة للرفع',
                icon: Icons.add,
                loading: loading,
                onPressed: patients.isEmpty ? null : _save,
              ),
              const SizedBox(height: 10),
              GhostButton(label: 'إلغاء', onPressed: () => context.pop()),
            ],
          ],
        );
      },
    );
  }
}
