import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/patient_card.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/patient.dart';

class PatientsPage extends ConsumerStatefulWidget {
  const PatientsPage({super.key, this.assignedOnly = false});
  final bool assignedOnly;

  @override
  ConsumerState<PatientsPage> createState() => _PatientsPageState();
}

class _PatientsPageState extends ConsumerState<PatientsPage> {
  String query = '';
  String status = 'all';
  late Future<List<Patient>> _patientsFuture;

  @override
  void initState() {
    super.initState();
    _patientsFuture = ref.read(patientRepositoryProvider).getPatients();
  }

  Future<void> _refresh() async {
    ref.read(firestoreCacheProvider).invalidateTags(const [CacheTags.patients]);
    final future = ref.read(patientRepositoryProvider).getPatients();
    setState(() => _patientsFuture = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(clinicTickProvider, (_, _) {
      if (mounted) {
        setState(() {
          _patientsFuture = ref.read(patientRepositoryProvider).getPatients();
        });
      }
    });
    final role = ref.watch(authControllerProvider).valueOrNull?.role;
    return FutureBuilder<List<Patient>>(
      future: _patientsFuture,
      builder: (context, snap) {
        final waiting = snap.connectionState == ConnectionState.waiting &&
            !snap.hasData;
        final hasError = snap.hasError;
        var list = snap.data ?? <Patient>[];
        list = list.where((p) {
          final q = query.trim().toLowerCase();
          final matchQ =
              q.isEmpty ||
              p.name.toLowerCase().contains(q) ||
              p.id.toLowerCase().contains(q) ||
              p.mrn.toLowerCase().contains(q);
          final matchS = status == 'all' || (p.lastExam?.status == status);
          return matchQ && matchS;
        }).toList();

        return Scaffold(
          backgroundColor: AppColors.background,
          floatingActionButton: role == UserRole.receptionist
              ? FloatingActionButton(
                  heroTag: 'addPatientFab',
                  tooltip: 'إضافة مريض',
                  onPressed: () => context.push('/app/register-patient'),
                  child: const Icon(Icons.person_add_alt_1),
                )
              : null,
          body: Column(
            children: [
              SearchField(
                hint: 'بحث بالاسم أو رقم الملف الطبي...',
                onChanged: (v) => setState(() => query = v),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.base,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    _chip('الكل', 'all'),
                    _chip('بانتظار الرفع', 'pending_upload'),
                    _chip('قيد المعالجة', 'processing'),
                    _chip('بانتظار المراجعة', 'pending_review'),
                    _chip('معتمد', 'approved'),
                  ],
                ),
              ),
              if (snap.hasData)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.base,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Text(
                        'النتائج: ${list.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: waiting
                    ? const Center(child: CircularProgressIndicator())
                    : hasError
                    ? Center(
                        child: ErrorState(
                          message: 'تعذر تحميل قائمة المرضى. تحقق من الاتصال.',
                          onRetry: _refresh,
                        ),
                      )
                    : list.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          child: EmptyState(
                            title: 'لم يتم العثور على مرضى',
                            subtitle: role == UserRole.receptionist
                                ? 'جرّب بحثاً مختلفاً أو سجّل مريضاً جديداً.'
                                : 'لا توجد ملفات مرضى مطابقة للتصفية الحالية.',
                            action: role == UserRole.receptionist
                                ? TextButton(
                                    onPressed: () =>
                                        context.go('/app/register-patient'),
                                    child: const Text('تسجيل مريض جديد'),
                                  )
                                : null,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.base,
                            AppSpacing.sm,
                            AppSpacing.base,
                            90,
                          ),
                          itemCount: list.length,
                          itemBuilder: (_, i) => PatientCard(
                            patient: list[i],
                            onTap: () {
                              ref
                                  .read(selectionProvider.notifier)
                                  .selectPatient(list[i].id);
                              context.push('/app/patient/${list[i].id}');
                            },
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(String label, String value) {
    final active = status == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) => setState(() => status = value),
        selectedColor: AppColors.primaryLight,
        side: BorderSide(
          color: active ? AppColors.primary : AppColors.border,
        ),
        labelStyle: TextStyle(
          color: active ? AppColors.primary : AppColors.textSecondary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
