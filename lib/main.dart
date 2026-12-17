import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/auth_screens.dart';
import 'screens/home_shell.dart';
import 'screens/splash_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'utils/web_splash_stub.dart' if (dart.library.js_interop) 'utils/web_splash_web.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  // Data dimuat sambil layar pembuka beranimasi.
  state.init();
  runApp(ChangeNotifierProvider.value(value: state, child: const KasinApp()));
  // Di web: tutup layar loading HTML begitu tampilan Flutter pertama muncul.
  WidgetsBinding.instance.addPostFrameCallback((_) => removeWebSplash());
}

class KasinApp extends StatefulWidget {
  const KasinApp({super.key});

  @override
  State<KasinApp> createState() => _KasinAppState();
}

class _KasinAppState extends State<KasinApp> with WidgetsBindingObserver {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Saat aplikasi dibuka lagi: buat tagihan periode baru dan cek keterlambatan.
    final s = context.read<AppState>();
    if (state == AppLifecycleState.resumed && s.ready) s.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.select<AppState, bool>((s) => s.currentUser != null);
    final dark = context.select<AppState, bool>((s) => s.darkMode);
    final ready = context.select<AppState, bool>((s) => s.ready);
    final Widget home = !_splashDone
        ? SplashScreen(ready: ready, onDone: () => setState(() => _splashDone = true))
        : (loggedIn ? const HomeShell() : const LoginScreen());
    return MaterialApp(
      title: 'KASIN',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(dark: false),
      darkTheme: buildTheme(dark: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      // Ukuran huruf mengikuti pengaturan HP, tapi dibatasi supaya tata letak tidak rusak.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2)),
          child: child ?? const SizedBox(),
        );
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 650),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(anim), child: child),
        ),
        // kunci hanya splash: pindah login ↔ beranda langsung, tanpa dua layar hidup bersamaan
        child: KeyedSubtree(key: ValueKey('splash-$_splashDone'), child: KeyedSubtree(key: ValueKey('in-$loggedIn'), child: home)),
      ),
    );
  }
}
