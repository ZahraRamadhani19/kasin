import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/auth_screens.dart';
import 'screens/home_shell.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.init();
  runApp(ChangeNotifierProvider.value(value: state, child: const KasinApp()));
}

class KasinApp extends StatefulWidget {
  const KasinApp({super.key});

  @override
  State<KasinApp> createState() => _KasinAppState();
}

class _KasinAppState extends State<KasinApp> with WidgetsBindingObserver {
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
    if (state == AppLifecycleState.resumed) context.read<AppState>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.select<AppState, bool>((s) => s.currentUser != null);
    return MaterialApp(
      title: 'KASIN',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: loggedIn ? const HomeShell() : const LoginScreen(),
    );
  }
}
