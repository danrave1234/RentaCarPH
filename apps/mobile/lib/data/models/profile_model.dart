typedef Json = Map<String, dynamic>;

class Profile {
  final String id, name, email, phone, address, status;
  final String? avatar, rejection;
  Profile.fromJson(Json row)
    : id = row['id'],
      name = row['full_name'],
      email = row['email'],
      phone = row['phone'] ?? '',
      address = row['address'] ?? '',
      status = row['kyc_status'],
      avatar = row['avatar_url'],
      rejection = row['kyc_rejection_reason'];
}

class VerificationDocument {
  final String name, path, type, status;
  final String? reason;
  VerificationDocument.fromJson(Json row)
    : name = row['file_name'],
      path = row['file_path'],
      type = row['doc_type'],
      status = row['status'],
      reason = row['rejection_reason'];
}
