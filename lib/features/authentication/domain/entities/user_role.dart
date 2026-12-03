enum UserRole {
  admin,
  receptionist,
  radiology,
  radiologist,
  doctor,
  patient;

  bool get isStaff => this != UserRole.patient;
}

extension UserRoleX on UserRole {
  String labelAr() {
    switch (this) {
      case UserRole.admin:
        return 'مدير النظام';
      case UserRole.receptionist:
        return 'الاستقبال';
      case UserRole.radiology:
        return 'موظف الأشعة';
      case UserRole.radiologist:
        return 'أخصائي الأشعة (غير معتمد)';
      case UserRole.doctor:
        return 'الطبيب المعالج';
      case UserRole.patient:
        return 'المريض';
    }
  }

  String labelEn() {
    switch (this) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.receptionist:
        return 'Receptionist';
      case UserRole.radiology:
        return 'Radiology staff';
      case UserRole.radiologist:
        return 'Radiologist (pending)';
      case UserRole.doctor:
        return 'Treating doctor';
      case UserRole.patient:
        return 'Patient';
    }
  }
}
