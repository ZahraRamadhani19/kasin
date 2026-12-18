import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../config.dart';

/// Penghubung ke database online (Firebase: Authentication + Cloud Firestore).
///
/// Data satu kas disimpan sebagai satu dokumen (`funds/{id}`).
/// Setiap perubahan dikirim dengan nomor versi; kalau ada orang lain yang
/// mengubah di saat bersamaan, kedua perubahan digabung per-item (merge 3 arah).
class Cloud {
  Cloud._();
  static final instance = Cloud._();

  static String get _appId => kIsWeb ? kFirebaseWebAppId : (defaultTargetPlatform == TargetPlatform.android ? kFirebaseAndroidAppId : '');

  static bool get enabled => kFirebaseApiKey.isNotEmpty && kFirebaseProjectId.isNotEmpty && _appId.isNotEmpty;

  bool _ready = false;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _fs => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _funds => _fs.collection('funds');

  Future<void> init() async {
    if (_ready || !enabled) return;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: kFirebaseApiKey,
        appId: _appId,
        messagingSenderId: kFirebaseMessagingSenderId,
        projectId: kFirebaseProjectId,
        authDomain: kIsWeb && kFirebaseAuthDomain.isNotEmpty ? kFirebaseAuthDomain : null,
      ),
    );
    _ready = true;
    // tunggu sesi login lama dipulihkan (penting di web)
    await _auth.authStateChanges().first;
  }

  String? get uid => _ready ? _auth.currentUser?.uid : null;
  String? get email => _ready ? _auth.currentUser?.email : null;
  Map<String, dynamic> get userMeta => {'name': _ready ? (_auth.currentUser?.displayName ?? '') : ''};

  // ---------------------------------------------------------------- auth

  Future<String?> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } catch (e) {
      return 'Tidak bisa terhubung ke server. Cek internet kamu. ($e)';
    }
  }

  /// Mengembalikan (pesan error, perlu konfirmasi email?). Firebase tidak butuh konfirmasi.
  Future<(String?, bool)> signUp({required String email, required String password, required String name, required String phone}) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      await cred.user?.updateDisplayName(name.trim());
      await upsertProfile(name: name, email: email, phone: phone);
      return (null, false);
    } on FirebaseAuthException catch (e) {
      return (_authMessage(e), false);
    } catch (e) {
      return ('Tidak bisa terhubung ke server. Cek internet kamu. ($e)', false);
    }
  }

  Future<void> signOut() async {
    await stopRealtime();
    try {
      await _auth.signOut();
    } catch (_) {}
  }

  String _authMessage(FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-login-credentials' => 'Email atau kata sandi salah.',
        'email-already-in-use' => 'Email sudah terdaftar. Silakan masuk.',
        'weak-password' => 'Kata sandi terlalu lemah, minimal 6 karakter.',
        'invalid-email' => 'Format email tidak valid.',
        'too-many-requests' => 'Terlalu sering mencoba. Tunggu sebentar lalu coba lagi.',
        'network-request-failed' => 'Tidak ada koneksi internet.',
        'operation-not-allowed' => 'Login email belum diaktifkan di Firebase (Authentication → Sign-in method → Email/Password).',
        _ => e.message ?? e.code,
      };

  // ---------------------------------------------------------------- profiles

  Future<void> upsertProfile({required String name, required String email, required String phone}) async {
    final id = uid;
    if (id == null) return;
    await _fs.collection('profiles').doc(id).set({'name': name.trim(), 'email': email.trim(), 'phone': phone.trim()});
  }

  Future<List<Map<String, dynamic>>> profiles(Iterable<String> ids) async {
    final list = ids.toSet().toList();
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < list.length; i += 30) {
      final chunk = list.sublist(i, i + 30 > list.length ? list.length : i + 30);
      final snap = await _fs.collection('profiles').where(FieldPath.documentId, whereIn: chunk).get();
      for (final d in snap.docs) {
        out.add({'id': d.id, ...d.data()});
      }
    }
    return out;
  }

  // ---------------------------------------------------------------- fund docs

  Map<String, dynamic> _row(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return {'id': d.id, 'version': (m['version'] as num?)?.toInt() ?? 1, 'data': m['data'] ?? const {}};
  }

  Future<List<Map<String, dynamic>>> fetchDocs() async {
    final id = uid;
    if (id == null) return [];
    final snap = await _funds.where('member_ids', arrayContains: id).get(const GetOptions(source: Source.server));
    return [for (final d in snap.docs) _row(d)];
  }

  Future<Map<String, dynamic>?> fetchDoc(String id) async {
    final d = await _funds.doc(id).get(const GetOptions(source: Source.server));
    return d.exists ? _row(d) : null;
  }

  Future<void> insertDoc(String id, String inviteCode, Map<String, dynamic> data) async {
    await _funds.doc(id).set({
      'invite_code': inviteCode,
      'member_ids': [uid],
      'data': data,
      'version': 1,
      'updated_at': FieldValue.serverTimestamp(),
    });
    await _fs.collection('invites').doc(inviteCode.toUpperCase()).set({'fundId': id});
  }

  /// true kalau berhasil; false kalau versi di server sudah berubah (bentrok).
  Future<bool> updateDoc(String id, int version, String inviteCode, Map<String, dynamic> data) async {
    final ref = _funds.doc(id);
    String? oldCode;
    final ok = await _fs.runTransaction<bool>((tx) async {
      final snap = await tx.get(ref);
      final m = snap.data();
      if (m == null || ((m['version'] as num?)?.toInt() ?? 1) != version) return false;
      oldCode = m['invite_code'] as String?;
      tx.update(ref, {
        'data': data,
        'version': version + 1,
        'invite_code': inviteCode,
        'updated_at': FieldValue.serverTimestamp(),
      });
      return true;
    });
    // kode undangan diganti: daftarkan kode baru, hapus yang lama
    if (ok && oldCode != null && oldCode != inviteCode) {
      try {
        await _fs.collection('invites').doc(inviteCode.toUpperCase()).set({'fundId': id});
        await _fs.collection('invites').doc(oldCode!.toUpperCase()).delete();
      } catch (_) {}
    }
    return ok;
  }

  /// Gabung kas lewat kode undangan. Mengembalikan id kas, atau null kalau kode salah.
  Future<String?> joinFund(String code) async {
    final id = uid;
    if (id == null) return null;
    final c = code.trim().toUpperCase();
    if (c.isEmpty || c.contains('/')) return null;
    final inv = await _fs.collection('invites').doc(c).get();
    final fid = inv.data()?['fundId'] as String?;
    if (fid == null) return null;
    await _funds.doc(fid).update({
      'member_ids': FieldValue.arrayUnion([id]),
      'last_join_code': c,
    });
    return fid;
  }

  /// Cabut akses baca/tulis seseorang ke kas (dikeluarkan / keluar sendiri).
  Future<void> removeMemberUid(String fundId, String userId) =>
      _funds.doc(fundId).update({'member_ids': FieldValue.arrayRemove([userId])});

  // ---------------------------------------------------------------- notifs

  Future<List<Map<String, dynamic>>> fetchNotifs() async {
    final id = uid;
    if (id == null) return [];
    final snap = await _fs.collection('notifs').where('user_id', isEqualTo: id).get();
    return [for (final d in snap.docs) Map<String, dynamic>.from(d.data()['data'] as Map)];
  }

  Future<void> deleteNotifs(List<String> ids) async {
    for (var i = 0; i < ids.length; i += 400) {
      final batch = _fs.batch();
      for (final id in ids.skip(i).take(400)) {
        batch.delete(_fs.collection('notifs').doc(id));
      }
      await batch.commit();
    }
  }

  Future<void> upsertNotifs(List<Map<String, dynamic>> notifs) async {
    for (final n in notifs) {
      try {
        await _fs.collection('notifs').doc(n['id'] as String).set({
          'user_id': n['userId'],
          'data': n,
          'created_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------- foto bukti

  static const proofPrefix = 'fsproof:';
  final Map<String, Future<Uint8List?>> _proofCache = {};

  /// Simpan foto sebagai teks base64 di Firestore (tanpa perlu Firebase Storage berbayar).
  Future<String?> uploadProof(Uint8List bytes, String ext) async {
    final id = uid;
    if (id == null) return null;
    if (bytes.length > 700 * 1024) {
      throw Exception('Foto terlalu besar (maks 700 KB). Coba foto ulang dengan resolusi lebih kecil.');
    }
    final ref = _fs.collection('proofs').doc();
    await ref.set({'owner': id, 'mime': ext == 'png' ? 'image/png' : 'image/jpeg', 'data': base64Encode(bytes)});
    _proofCache[ref.id] = Future.value(bytes);
    return '$proofPrefix${ref.id}';
  }

  Future<Uint8List?> proofBytes(String path) {
    final id = path.substring(proofPrefix.length);
    return _proofCache.putIfAbsent(id, () async {
      try {
        final d = await _fs.collection('proofs').doc(id).get();
        final data = d.data()?['data'] as String?;
        return data == null ? null : base64Decode(data);
      } catch (_) {
        return null;
      }
    });
  }

  /// Hapus kas permanen beserta kode undangannya (hanya pembuat kas, lihat rules).
  Future<void> deleteFund(String id, String inviteCode) async {
    try {
      await _fs.collection('invites').doc(inviteCode.toUpperCase()).delete();
    } catch (_) {}
    await _funds.doc(id).delete();
  }

  // ---------------------------------------------------------------- realtime

  final List<StreamSubscription<dynamic>> _subs = [];

  void startRealtime({required void Function(String fundId) onDoc, required void Function(Map<String, dynamic> notif) onNotif, void Function(String fundId)? onRemoved}) {
    final me = uid;
    if (_subs.isNotEmpty || me == null) return;
    _subs.add(_funds.where('member_ids', arrayContains: me).snapshots().listen((snap) {
      for (final ch in snap.docChanges) {
        if (ch.type == DocumentChangeType.removed) {
          // kas dihapus pemiliknya (atau kita bukan anggota lagi)
          onRemoved?.call(ch.doc.id);
          continue;
        }
        if (ch.doc.metadata.hasPendingWrites) continue;
        onDoc(ch.doc.id);
      }
    }, onError: (_) {}));
    _subs.add(_fs.collection('notifs').where('user_id', isEqualTo: me).snapshots().listen((snap) {
      for (final ch in snap.docChanges) {
        if (ch.type != DocumentChangeType.added) continue;
        final data = ch.doc.data()?['data'];
        if (data is Map) onNotif(Map<String, dynamic>.from(data));
      }
    }, onError: (_) {}));
  }

  Future<void> stopRealtime() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }
}

// ================================================================== merge

const docListKeys = ['memberships', 'plans', 'bills', 'payments', 'txns', 'requests', 'logs'];

/// JSON dengan kunci terurut, supaya data yang sama selalu menghasilkan teks yang sama
/// (database mengubah urutan kunci).
String canonJson(Object? o) => jsonEncode(_canon(o));

Object? _canon(Object? o) {
  if (o is Map) {
    final keys = o.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _canon(o[k])};
  }
  if (o is List) return [for (final e in o) _canon(e)];
  return o;
}

String _enc(Object? o) => canonJson(o);

/// Gabungkan perubahan lokal dan perubahan orang lain terhadap versi dasar yang sama.
/// Item yang kita ubah menang; item lain mengikuti versi server.
Map<String, dynamic> merge3(Map<String, dynamic> base, Map<String, dynamic> local, Map<String, dynamic> remote) {
  final out = <String, dynamic>{};
  out['fund'] = _enc(local['fund']) != _enc(base['fund']) ? local['fund'] : remote['fund'];
  for (final key in docListKeys) {
    Map<String, dynamic> byId(Map<String, dynamic> m) => {
          for (final e in (m[key] as List? ?? const [])) (e as Map)['id'] as String: e,
        };
    final b = byId(base), l = byId(local), r = byId(remote);
    final res = Map<String, dynamic>.of(r);
    l.forEach((id, le) {
      final be = b[id];
      if (be == null) {
        res.putIfAbsent(id, () => le);
      } else if (_enc(le) != _enc(be)) {
        res[id] = le;
      }
    });
    final ids = res.keys.toList()..sort();
    out[key] = [for (final id in ids) res[id]];
  }
  return out;
}
