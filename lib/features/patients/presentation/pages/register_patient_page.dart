import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/patient.dart';

class RegisterPatientPage extends ConsumerStatefulWidget {
  const RegisterPatientPage({super.key, this.patientId});

  final String? patientId;

  @override
  ConsumerState<RegisterPatientPage> createState() =>
      _RegisterPatientPageState();
}

class _RegisterPatientPageState extends ConsumerState<RegisterPatientPage> {
  final name = TextEditingController();
  final dob = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  String gender = 'ذكر';
  String? selectedDoctorId;
  String? originalDoctorId;
  List<DoctorOption> doctors = const [];
  String? error;
  bool loading = false;
  bool _submitting = false;
  bool preparing = false;
  Patient? original;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(patientRepositoryProvider);
    repo.getDoctors().then((list) {
      if (!mounted) return;
      setState(() {
        final enriched = <DoctorOption>[...list];
        if (originalDoctorId != null &&
            !enriched.any((d) => d.id == originalDoctorId)) {
          enriched.add(
            DoctorOption(id: originalDoctorId!, name: 'الطبيب الحالي'),
          );
        }
        doctors = enriched;
        if (selectedDoctorId == null && enriched.isNotEmpty) {
          selectedDoctorId = enriched.first.id;
        }
      });
    });
    if (widget.patientId != null) {
      preparing = true;
      repo.getById(widget.patientId!).then((p) {
        if (!mounted) return;
        setState(() {
          original = p;
          if (p != null) {
            name.text = p.name;
            dob.text = p.dob;
            phone.text = p.phone;
            email.text = p.email ?? '';
            gender = p.gender;
          }
          preparing = false;
        });
      });
      repo.getAssignedDoctor(widget.patientId!).then((doctorId) {
        if (!mounted) return;
        setState(() {
          originalDoctorId = doctorId;
          if (doctorId != null) {
            selectedDoctorId = doctorId;
            if (!doctors.any((d) => d.id == doctorId)) {
              doctors = [
                ...doctors,
                DoctorOption(id: doctorId, name: 'الطبيب الحالي'),
              ];
            }
          }
        });
      });
    }
  }

  @override
  void dispose() {
    name.dispose();
    dob.dispose();
    phone.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(dob.text) ?? DateTime(now.year - 30),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'تاريخ الميلاد',
    );
    if (picked != null && mounted) {
      setState(() {
        dob.text = picked.toIso8601String().split('T').first;
        error = null;
      });
    }
  }

  Future<void> _save() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (name.text.trim().isEmpty ||
        dob.text.isEmpty ||
        phone.text.trim().isEmpty) {
      setState(() => error = 'يرجى تعبئة الاسم وتاريخ الميلاد ورقم الجوال.');
      return;
    }
    final patientEmail = email.text.trim();
    if (original == null && patientEmail.isEmpty) {
      setState(
        () => error = 'يرجى إدخال البريد الإلكتروني لإنشاء حساب المريض.',
      );
      return;
    }
    if (patientEmail.isNotEmpty &&
        (!patientEmail.contains('@') || !patientEmail.contains('.'))) {
      setState(() => error = 'يرجى إدخال بريد إلكتروني صالح.');
      return;
    }
    // The portal password is the email address itself, and Firebase requires
    // at least 6 characters. Reject short addresses before creating the patient
    // so the two records are never left half-created.
    if (patientEmail.isNotEmpty && patientEmail.length < 6) {
      setState(
        () => error =
            'البريد الإلكتروني يُستخدم كلمة مرور أيضًا، يجب ألا يقل طوله عن 6 أحرف.',
      );
      return;
    }
    final born = DateTime.tryParse(dob.text);
    if (born == null) {
      setState(() => error = 'يرجى اختيار تاريخ ميلاد صالح.');
      return;
    }
    setState(() {
      _submitting = true;
      loading = true;
      error = null;
    });

    try {
      final repo = ref.read(patientRepositoryProvider);
      final user = ref.read(authControllerProvider).valueOrNull;
      final Result<Patient> result;
      if (original != null) {
        final updated = Patient(
          id: original!.id,
          mrn: original!.mrn,
          name: name.text.trim(),
          dob: dob.text,
          age: DateTime.now().difference(born).inDays ~/ 365,
          gender: gender,
          phone: phone.text.trim(),
          email: patientEmail.isEmpty ? null : patientEmail,
          userId: original!.userId,
          registeredBy: original!.registeredBy,
          registeredDate: original!.registeredDate,
          examinations: original!.examinations,
          lastExam: original!.lastExam,
        );
        result = await repo.updateBasic(updated);
      } else {
        result = await repo.register(
          name: name.text.trim(),
          dob: dob.text,
          gender: gender,
          phone: phone.text.trim(),
          email: patientEmail.isEmpty ? null : patientEmail,
          registeredBy: user?.name ?? 'الاستقبال',
        );
      }

      if (!mounted) return;
      switch (result) {
        case Success(:final value):
          var message = original == null
              ? 'تم تسجيل المريض بنجاح.'
              : 'تم حفظ بيانات المريض.';
          var toastColor = AppColors.success;
          final doctorChanged = selectedDoctorId != null &&
              selectedDoctorId != originalDoctorId;
          if (doctorChanged) {
            final assignment = await repo.assignDoctor(
              patientId: value.id,
              doctorId: selectedDoctorId!,
            );
            if (!mounted) return;
            if (assignment case Err(:final failure)) {
              message = original == null
                  ? 'تم تسجيل المريض ولكن تعذر إسناد الطبيب: ${failure.message}'
                  : 'تم حفظ البيانات ولكن تعذر تغيير الطبيب: ${failure.message}';
              toastColor = AppColors.warning;
            }
          }
          var accountCreated = false;
          if (patientEmail.isNotEmpty && widget.patientId == null) {
            final account = await repo.ensurePatientAccount(
              patientId: value.id,
              email: patientEmail,
              fullName: name.text.trim(),
            );
            if (!mounted) return;
            if (account case Err(:final failure)) {
              message = '$message تعذر إنشاء حساب الدخول: ${failure.message}';
              toastColor = AppColors.warning;
            } else {
              accountCreated = true;
              if (toastColor == AppColors.success) {
                message = original == null
                    ? 'تم تسجيل المريض وإنشاء حساب البوابة بنجاح.'
                    : 'تم حفظ بيانات المريض وحساب الدخول.';
              }
            }
          }
          ref.read(clinicTickProvider.notifier).state++;
          showToast(context, message, color: toastColor);
          if (accountCreated) {
            await showNotifyUserEmailDialog(
              context,
              title: 'تم تسجيل المريض وإنشاء الحساب',
              recipientName: value.name,
              email: patientEmail,
              password: patientEmail,
              roleLabel: 'مريض',
            );
            if (!mounted) return;
          }
          context.go('/app/patient/${value.id}');
        case Err(:final failure):
          setState(() => error = failure.message);
      }
    } catch (e, stack) {
      debugBackend(
        'patient_register_save',
        e,
        context: stack.toString(),
      );
      if (!mounted) return;
      setState(() => error = 'حدث خطأ أثناء الحفظ. حاول مرة أخرى.');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = original != null || widget.patientId != null;
    return SaleemPage(
      title: editing ? 'تعديل بيانات مريض' : 'تسجيل مريض جديد',
      children: [
        if (preparing)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              'أدخل بيانات المريض الأساسية. الحقول المميزة بـ * مطلوبة.',
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
          ),
          InfoCard(
            title: 'البيانات الأساسية',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SaleemTextField(
                  label: 'الاسم الكامل *',
                  controller: name,
                  hint: 'مثال: نور السيد',
                  prefixIcon: Icons.person_outline,
                ),
                SaleemTextField(
                  label: 'تاريخ الميلاد *',
                  controller: dob,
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
                Text('الجنس *', style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ذكر', label: Text('ذكر')),
                    ButtonSegment(value: 'أنثى', label: Text('أنثى')),
                  ],
                  selected: {gender},
                  onSelectionChanged: (set) {
                    if (set.isNotEmpty) setState(() => gender = set.first);
                  },
                ),
              ],
            ),
          ),
          InfoCard(
            title: 'التواصل وإسناد الطبيب',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SaleemTextField(
                  label: 'رقم الجوال *',
                  controller: phone,
                  hint: '+966 50 000 0000',
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined,
                ),
                SaleemTextField(
                  label: editing ? 'البريد الإلكتروني' : 'البريد الإلكتروني *',
                  controller: email,
                  hint: editing
                      ? 'اتركه فارغاً للإبقاء على الحساب الحالي'
                      : 'مثال: patient@example.com',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.base),
                  child: Text(
                    'يُستخدم البريد الإلكتروني لتفعيل بوابة المريض وإرسال بيانات الدخول.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                if (doctors.isEmpty)
                  const AlertBanner(
                    type: AlertType.info,
                    message:
                        'لا يوجد أطباء معالجون مسجلون حالياً. سيُحفظ المريض دون إسناد.',
                  )
                else
                  SaleemDropdownField<String>(
                    label: 'الطبيب المعالج *',
                    value: selectedDoctorId,
                    items: [
                      for (final d in doctors)
                        DropdownMenuItem(value: d.id, child: Text(d.name)),
                    ],
                    onChanged: (v) => setState(() => selectedDoctorId = v),
                  ),
              ],
            ),
          ),
          if (error != null) ...[
            AlertBanner(type: AlertType.error, message: error!),
            const SizedBox(height: AppSpacing.md),
          ],
          PrimaryButton(
            label: editing ? 'حفظ التعديلات' : 'تسجيل المريض',
            icon: Icons.save_outlined,
            loading: loading,
            onPressed: _save,
          ),
          const SizedBox(height: 10),
          GhostButton(label: 'إلغاء', onPressed: () => context.pop()),
        ],
      ],
    );
  }
}
