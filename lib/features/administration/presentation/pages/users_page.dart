import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/system_user.dart';

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  String _roleFilter = 'all';
  String _query = '';
  late Future<List<SystemUser>> _usersFuture;

  @override
  void initState() {
    super.initState();
    _usersFuture = ref.read(adminRepositoryProvider).getUsers();
  }

  Future<void> _refresh() async {
    ref
        .read(firestoreCacheProvider)
        .invalidateTags(const [CacheTags.users, CacheTags.doctors]);
    final future = ref.read(adminRepositoryProvider).getUsers();
    setState(() => _usersFuture = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(clinicTickProvider, (_, _) {
      if (mounted) {
        setState(() {
          _usersFuture = ref.read(adminRepositoryProvider).getUsers();
        });
      }
    });
    return FutureBuilder<List<SystemUser>>(
      future: _usersFuture,
      builder: (context, snapshot) {
        final loading =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final hasError = snapshot.hasError;
        final allUsers = snapshot.data ?? <SystemUser>[];
        final q = _query.trim().toLowerCase();
        final users = allUsers.where((u) {
          final matchRole = _roleFilter == 'all' || u.role.name == _roleFilter;
          final matchQ = q.isEmpty ||
              u.name.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q);
          return matchRole && matchQ;
        }).toList();

        const filterLabels = <String, String>{
          'all': 'الكل',
          'patient': 'المرضى',
          'receptionist': 'الاستقبال',
          'radiology': 'موظفو الأشعة',
          'doctor': 'الأطباء',
          'admin': 'المديرون',
        };

        return SaleemPage(
          title: 'مستخدمو النظام (${users.length})',
          onRefresh: _refresh,
          floatingActionButton: FloatingActionButton(
            heroTag: 'addUserFab',
            tooltip: 'إضافة مستخدم',
            onPressed: () => _openAddUser(context),
            child: const Icon(Icons.person_add_alt_1),
          ),
          children: [
            SearchField(
              hint: 'بحث بالاسم أو البريد الإلكتروني...',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: AppSpacing.xs),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in filterLabels.entries)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: AppSpacing.sm,
                      ),
                      child: FilterChip(
                        label: Text(entry.value),
                        selected: _roleFilter == entry.key,
                        onSelected: (_) {
                          setState(() => _roleFilter = entry.key);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (hasError)
              ErrorState(
                message: 'تعذر تحميل المستخدمين. تحقق من الاتصال بالخادم.',
                onRetry: _refresh,
              )
            else if (users.isEmpty)
              const EmptyState(
                title: 'لا يوجد مستخدمون',
                subtitle: 'جرّب تغيير تصفية الدور أو البحث.',
              )
            else
              ...users.map((u) => _UserCard(
                user: u,
                onEdit: () => _openEditUser(context, u),
                onToggle: () => _toggleUser(context, u),
                onDelete: () => _deleteUser(context, u),
              )),
          ],
        );
      },
    );
  }

  Future<void> _openAddUser(BuildContext context) async {
    ({
      String name,
      String roleLabel,
      String email,
      String password,
    })? created;
    await showSaleemSheet(
      context,
      title: 'إضافة مستخدم جديد',
      child: AddUserSheet(
        onCreate: (name, role, phone, email, password) async {
          final parsedRole = UserRole.values.byName(role);
          final result = await ref
              .read(adminRepositoryProvider)
              .addUser(
                name: name,
                role: parsedRole,
                phone: phone,
                email: email,
                password: password,
              );
          switch (result) {
            case Success():
              created = (
                name: name.trim(),
                roleLabel: parsedRole.labelAr(),
                email: email.trim().toLowerCase(),
                password: password,
              );
              ref.read(clinicTickProvider.notifier).state++;
              if (context.mounted) {
                showToast(
                  context,
                  'تم حفظ المستخدم. إذا لم يكن بريده مفعّلًا، فستصله رسالة تحقق قبل أول تسجيل دخول.',
                  color: AppColors.success,
                );
              }
              return null;
            case Err(:final failure):
              return failure.message;
          }
        },
      ),
    );
    if (created != null && context.mounted) {
      await showNotifyUserEmailDialog(
        context,
        title: 'تم إنشاء حساب المستخدم',
        recipientName: created!.name,
        email: created!.email,
        password: created!.password,
        roleLabel: created!.roleLabel,
      );
    }
  }

  Future<void> _openEditUser(BuildContext context, SystemUser u) async {
    await showSaleemSheet(
      context,
      title: 'تعديل المستخدم: ${u.name}',
      child: EditUserSheet(
        name: u.name,
        role: u.role.name,
        email: u.email,
        isPatient: u.role == UserRole.patient,
        onSave: (name, role, email, newPassword) async {
          final result = await ref
              .read(adminRepositoryProvider)
              .updateUser(
                userId: u.id,
                name: name,
                role: UserRole.values.byName(role),
                email: email,
                newPassword: newPassword,
              );
          switch (result) {
            case Success():
              ref.read(clinicTickProvider.notifier).state++;
              if (context.mounted) {
                showToast(
                  context,
                  'تم تحديث بيانات المستخدم.',
                  color: AppColors.success,
                );
              }
              return null;
            case Err(:final failure):
              return failure.message;
          }
        },
      ),
    );
  }

  Future<void> _toggleUser(BuildContext context, SystemUser u) async {
    final ok = await confirmDialog(
      context,
      title: u.status == 'active' ? 'إيقاف المستخدم' : 'تفعيل المستخدم',
      body: 'هل تريد تغيير حالة ${u.name}؟',
      confirmLabel: 'تأكيد',
    );
    if (!ok || !context.mounted) return;
    final result = await ref.read(adminRepositoryProvider).toggleStatus(u.id);
    if (!context.mounted) return;
    switch (result) {
      case Success():
        ref.read(clinicTickProvider.notifier).state++;
        showToast(
          context,
          'تم تحديث حالة المستخدم.',
          color: AppColors.success,
        );
      case Err(:final failure):
        showToast(context, failure.message, color: AppColors.danger);
    }
  }

  Future<void> _deleteUser(BuildContext context, SystemUser u) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف المستخدم',
      body: 'سيتم تعطيل حساب ${u.name} نهائياً '
          'ولن يتمكن من تسجيل الدخول. هل تريد المتابعة؟',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final result = await ref.read(adminRepositoryProvider).deleteUser(u.id);
    if (!context.mounted) return;
    switch (result) {
      case Success():
        ref.read(clinicTickProvider.notifier).state++;
        showToast(
          context,
          'تم حذف المستخدم.',
          color: AppColors.success,
        );
      case Err(:final failure):
        showToast(context, failure.message, color: AppColors.danger);
    }
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final SystemUser user;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final active = user.status == 'active';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
        boxShadow: AppElevation.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onEdit,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: Icon(Icons.person_outline, color: AppColors.primary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email.isNotEmpty
                            ? '${user.role.labelAr()} · ${user.email}'
                            : user.role.labelAr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'آخر دخول: ${user.lastLogin}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                StatusBadge(
                  label: active ? 'نشط' : 'غير نشط',
                  color: active ? AppColors.success : AppColors.danger,
                  background: active ? AppColors.successBg : AppColors.dangerBg,
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(height: 1, color: AppColors.borderLight),
          ),
          Row(
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('تعديل'),
              ),
              TextButton.icon(
                onPressed: onToggle,
                icon: Icon(
                  active ? Icons.pause_circle_outline : Icons.play_circle_outline,
                  size: 17,
                  color: active ? AppColors.warning : AppColors.success,
                ),
                label: Text(
                  active ? 'إيقاف' : 'تفعيل',
                  style: TextStyle(
                    color: active ? AppColors.warning : AppColors.success,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'حذف المستخدم',
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                  size: 20,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
