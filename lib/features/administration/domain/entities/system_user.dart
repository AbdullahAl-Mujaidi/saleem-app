import '../../../authentication/domain/entities/user_role.dart';

class SystemUser {
  SystemUser({
    required this.id,
    required this.name,
    required this.role,
    required this.status,
    required this.lastLogin,
    this.email = '',
    this.password = '',
  });

  final String id;
  String name;
  UserRole role;
  String status;
  String lastLogin;
  String email;
  // تجريبي فقط: في النظام الحقيقي تُخزَّن كلمة المرور كـ hash على الخادم.
  String password;
}

class AuditLog {
  const AuditLog({
    required this.id,
    required this.user,
    required this.action,
    required this.target,
    required this.time,
  });

  final String id;
  final String user;
  final String action;
  final String target;
  final String time;
}
