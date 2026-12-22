import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/audio/narration_service.dart';
import 'presentation/ativacao/activation_screen.dart';
import 'presentation/onboarding/onboarding_screen.dart';
import 'presentation/shared/app_shell.dart';
import 'presentation/state/app_state.dart';

class VersiculoNaTelaApp extends StatefulWidget {
  const VersiculoNaTelaApp({super.key});

  @override
  State<VersiculoNaTelaApp> createState() => _VersiculoNaTelaAppState();
}

class _VersiculoNaTelaAppState extends State<VersiculoNaTelaApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    NarrationService.instance.problem.addListener(_showProblem);
  }

  @override
  void dispose() {
    NarrationService.instance.problem.removeListener(_showProblem);
    super.dispose();
  }

  /// Avisos de áudio aparecem em qualquer tela do app.
  void _showProblem() {
    final text = NarrationService.instance.problem.value;
    if (text == null) return;
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bíblia e Oração',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      scaffoldMessengerKey: _messenger,
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!app.activated) return const ActivationScreen();
    return app.settings.onboarded ? const AppShell() : const OnboardingScreen();
  }
}
