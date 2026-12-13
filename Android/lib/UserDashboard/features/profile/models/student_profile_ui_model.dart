/// Presentation data; account identity is supplied by the authenticated host.
class StudentProfileUiModel {
  const StudentProfileUiModel({
    required this.displayName,
    required this.studentId,
    this.email = '',
    this.phone = '',
    this.programme = '',
  });
  final String displayName;
  final String studentId;
  final String email;
  final String phone;
  final String programme;

  StudentProfileUiModel copyWith({
    String? displayName,
    String? phone,
    String? programme,
  }) => StudentProfileUiModel(
    displayName: displayName ?? this.displayName,
    studentId: studentId,
    email: email,
    phone: phone ?? this.phone,
    programme: programme ?? this.programme,
  );

  // Only editable preferences are stored. Account ID/email are never changed here.
  Map<String, String> toPreferences() => {
    'displayName': displayName,
    'phone': phone,
    'programme': programme,
  };
}
