/// Metadata belongs to the account that performed the read, never a global flag.
class StudentReadStatus {
  const StudentReadStatus({
    this.offline = false,
    this.syncedAt,
    this.partial = false,
  });
  final bool offline;
  final DateTime? syncedAt;
  final bool partial;
}

abstract interface class StudentCachedReads {
  StudentReadStatus readStatusFor(String studentId);
}
