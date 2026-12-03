import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_tokens.dart';
import '../utils/email_launcher.dart';
import 'saleem_buttons.dart';

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = 'تأكيد',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(body, style: const TextStyle(height: 1.6)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: danger ? AppColors.danger : AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<void> showSaleemSheet(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.base,
        right: AppSpacing.base,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(child: SingleChildScrollView(child: child)),
        ],
      ),
    ),
  );
}

void showToast(BuildContext context, String message, {Color? color}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: color ?? AppColors.primary,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        0,
        AppSpacing.base,
        84,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    ),
  );
}

Future<void> showNotifyUserEmailDialog(
  BuildContext context, {
  required String title,
  required String recipientName,
  required String email,
  required String password,
  String? roleLabel,
}) async {
  final msg = buildAccountCredentialsEmail(
    recipientName: recipientName,
    email: email,
    password: password,
    roleLabel: roleLabel,
  );
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'يمكنك إرسال رسالة بالبريد الإلكتروني إلى المستخدم تحتوي على بيانات الدخول:',
            style: TextStyle(height: 1.5, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Text(
            'البريد الإلكتروني: $email',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'كلمة المرور: $password',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إغلاق'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
          icon: const Icon(Icons.email_outlined, size: 18),
          label: const Text('إخبار المستخدم'),
          onPressed: () async {
            final opened = await openEmailComposer(
              to: email,
              subject: msg.subject,
              body: msg.body,
            );
            if (!ctx.mounted) return;
            if (!opened) {
              showToast(
                ctx,
                'تعذر فتح تطبيق البريد الإلكتروني على هذا الجهاز.',
                color: AppColors.warning,
              );
              return;
            }
            Navigator.pop(ctx);
          },
        ),
      ],
    ),
  );
}

class AddUserSheet extends StatefulWidget {
  const AddUserSheet({super.key, required this.onCreate});
  final Future<String?> Function(
    String name,
    String role,
    String phone,
    String email,
    String password,
  )
  onCreate;

  @override
  State<AddUserSheet> createState() => _AddUserSheetState();
}

class _AddUserSheetState extends State<AddUserSheet> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  String role = 'receptionist';
  bool _saving = false;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    final err = await widget.onCreate(
      name.text,
      role,
      phone.text,
      email.text,
      password.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      showToast(context, err, color: AppColors.danger);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'الاسم الكامل *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<String>(
          initialValue: role,
          items: const [
            DropdownMenuItem(value: 'receptionist', child: Text('الاستقبال')),
            DropdownMenuItem(value: 'radiology', child: Text('موظف الأشعة')),
            DropdownMenuItem(value: 'doctor', child: Text('الطبيب المعالج')),
            DropdownMenuItem(value: 'admin', child: Text('مدير النظام')),
          ],
          onChanged: _saving ? null : (v) => setState(() => role = v ?? role),
          decoration: const InputDecoration(labelText: 'الدور *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'رقم الهاتف *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'البريد الإلكتروني *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'كلمة المرور *'),
        ),
        const SizedBox(height: AppSpacing.base),
        PrimaryButton(
          label: 'إنشاء مستخدم',
          loading: _saving,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class EditUserSheet extends StatefulWidget {
  const EditUserSheet({
    super.key,
    required this.name,
    required this.role,
    required this.email,
    required this.onSave,
    this.isPatient = false,
  });

  final String name;
  final String role;
  final String email;
  final bool isPatient;
  final Future<String?> Function(
    String name,
    String role,
    String email,
    String? newPassword,
  )
  onSave;

  @override
  State<EditUserSheet> createState() => _EditUserSheetState();
}

class _EditUserSheetState extends State<EditUserSheet> {
  late final TextEditingController name;
  late final TextEditingController email;
  late final TextEditingController password;
  late String role;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.name);
    email = TextEditingController(text: widget.email);
    password = TextEditingController();
    role = widget.role;
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    final newPassword = password.text.isEmpty ? null : password.text;
    final err = await widget.onSave(
      name.text,
      role,
      email.text,
      newPassword,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      showToast(context, err, color: AppColors.danger);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'الاسم الكامل *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<String>(
          initialValue: role,
          items: [
            if (widget.isPatient)
              const DropdownMenuItem(
                value: 'patient',
                enabled: false,
                child: Text('مريض (لا يمكن تغيير الدور)'),
              )
            else ...[
              const DropdownMenuItem(
                value: 'receptionist',
                child: Text('الاستقبال'),
              ),
              const DropdownMenuItem(
                value: 'radiology',
                child: Text('موظف الأشعة'),
              ),
              const DropdownMenuItem(
                value: 'doctor',
                child: Text('الطبيب المعالج'),
              ),
              const DropdownMenuItem(
                value: 'admin',
                child: Text('مدير النظام'),
              ),
            ],
          ],
          onChanged: (widget.isPatient || _saving)
              ? null
              : (v) => setState(() => role = v ?? role),
          decoration: const InputDecoration(labelText: 'الدور *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'البريد الإلكتروني *'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'كلمة المرور',
            hintText: 'اتركها فارغة للإبقاء على كلمة المرور الحالية',
          ),
        ),
        const SizedBox(height: AppSpacing.base),
        PrimaryButton(
          label: 'حفظ التعديلات',
          loading: _saving,
          onPressed: _submit,
        ),
      ],
    );
  }
}
