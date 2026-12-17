import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config.dart';

class GoogleProfile {
  final String email;
  final String name;
  const GoogleProfile(this.email, this.name);
}

/// Pembungkus kecil untuk package google_sign_in (versi 7).
class GoogleAuth {
  GoogleAuth._();
  static final instance = GoogleAuth._();

  final _profiles = StreamController<GoogleProfile>.broadcast();
  Future<void>? _init;
  bool ready = false;
  String? error;

  bool get configured => kGoogleClientId.isNotEmpty;

  /// Profil yang berhasil masuk (dari tombol web maupun dari [signIn]).
  Stream<GoogleProfile> get profiles => _profiles.stream;

  bool get canAuthenticate {
    try {
      return GoogleSignIn.instance.supportsAuthenticate();
    } catch (_) {
      return false;
    }
  }

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    if (!configured) return;
    try {
      final gs = GoogleSignIn.instance;
      await gs.initialize(
        clientId: kIsWeb ? kGoogleClientId : null,
        serverClientId: kIsWeb ? null : kGoogleClientId,
      );
      gs.authenticationEvents.listen((event) {
        if (event is GoogleSignInAuthenticationEventSignIn) {
          final u = event.user;
          final name = u.displayName;
          _profiles.add(GoogleProfile(u.email, (name == null || name.isEmpty) ? u.email.split('@').first : name));
        }
      }, onError: (Object e) {
        final m = e.toString();
        if (!m.toLowerCase().contains('cancel')) error = 'Gagal masuk dengan Google: $m';
      });
      ready = true;
    } catch (e) {
      error = 'Login Google belum bisa dipakai: $e';
    }
  }

  /// Untuk Android/iOS: membuka pemilih akun Google. Mengembalikan pesan
  /// kesalahan, atau null kalau berhasil / dibatalkan.
  Future<String?> signIn() async {
    await init();
    if (!ready) return error ?? 'Login Google belum diaktifkan.';
    try {
      await GoogleSignIn.instance.authenticate();
      return null;
    } catch (e) {
      final m = e.toString();
      if (m.toLowerCase().contains('cancel')) return null;
      return 'Gagal masuk dengan Google: $m';
    }
  }

  Future<void> signOut() async {
    if (!ready) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
