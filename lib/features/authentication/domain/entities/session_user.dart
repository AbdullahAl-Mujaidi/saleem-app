import 'user_role.dart';

class SessionUser {
  const SessionUser({
    required this.username,
    required this.name,
    required this.role,
    required this.initials,
    this.linkedPatientId,
  });

  final String username;
  final String name;
  final UserRole role;
  final String initials;
  final String? linkedPatientId;
}
