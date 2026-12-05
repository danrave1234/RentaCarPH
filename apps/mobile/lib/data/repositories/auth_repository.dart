import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cache/query_cache.dart';
import '../models/profile_model.dart';
import '../services/supabase_service.dart';

class RenterSessionStorage extends SharedPreferencesLocalStorage {
  RenterSessionStorage()
    : super(persistSessionKey: 'rentacarph.renter.session');
  bool remember = true;
  @override
  Future<void> persistSession(String persistSessionString) => remember
      ? super.persistSession(persistSessionString)
      : removePersistedSession();
}

class AuthRepository {
  final SupabaseService db;
  final QueryCache cache;
  final RenterSessionStorage storage;
  AuthRepository(this.db, this.storage, this.cache);

  Future<void> signIn(String email, String password, bool remember) async {
    storage.remember = remember;
    if (!remember) await storage.removePersistedSession();
    await db.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<bool> register(
    String name,
    String email,
    String phone,
    String address,
    String password,
  ) async {
    storage.remember = true;
    final response = await db.client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': name.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'role': 'renter',
      },
    );
    if (response.session != null) return true;
    final login = await db.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    return login.session != null;
  }

  Future<void> reset(String email) => db.client.auth.resetPasswordForEmail(
    email.trim(),
    redirectTo: 'rentacarph://auth/recovery',
  );
  Future<void> newPassword(String password) async {
    await db.client.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> signOut() => db.client.auth.signOut();
  Stream<Profile> profile() => cache.watch(
    'profile:${db.uid}',
    () => db
        .watch('profiles', 'id', db.uid)
        .where((rows) => rows.isNotEmpty)
        .map((rows) => Profile.fromJson(rows.first)),
  );
  Future<void> save(String name, String phone, String address) async {
    await db.client
        .from('profiles')
        .update({
          'full_name': name.trim(),
          'phone': phone.trim(),
          'address': address.trim(),
        })
        .eq('id', db.uid);
    cache.invalidate('profile:${db.uid}');
  }

  Future<void> avatar(Attachment image) =>
      db.uploadAndRecord('avatars', image, (path) async {
        final url = db.client.storage.from('avatars').getPublicUrl(path);
        await db.client
            .from('profiles')
            .update({'avatar_url': url})
            .eq('id', db.uid);
        cache.invalidate('profile:${db.uid}');
      });

  Stream<List<VerificationDocument>> documents() => cache.watch(
    'documents:${db.uid}',
    () => db
        .watch('verification_documents', 'user_id', db.uid)
        .map((rows) => rows.map(VerificationDocument.fromJson).toList()),
  );
  Future<void> submitDocument(String type, Attachment file) =>
      db.uploadAndRecord('kyc-documents', file, (path) async {
        await db.client.rpc(
          'submit_kyc_document',
          params: {
            'p_doc_type': type,
            'p_file_path': path,
            'p_file_name': file.name,
            'p_mime_type': file.mime,
            'p_vendor_id': null,
            'p_vehicle_id': null,
          },
        );
        cache.invalidate('documents:${db.uid}');
        cache.invalidate('profile:${db.uid}');
      });

  Future<String> documentUrl(String path) =>
      db.signedUrl('kyc-documents', path);
}
