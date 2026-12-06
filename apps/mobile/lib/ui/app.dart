import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/auth_controller.dart';
import 'screens/app_shell.dart';
import 'screens/login_screen.dart';
import 'theme.dart';

class FlickRateApp extends ConsumerWidget {
  const FlickRateApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    return MaterialApp(
      title: 'FlickRate',
      debugShowCheckedModeBanner: false,
      theme: FlickTheme.dark,
      home: authState.isLoading
          ? const Scaffold(
              backgroundColor: FlickColors.background,
              body: Center(
                child: CircularProgressIndicator(
                  color: FlickColors.lavender,
                ),
              ),
            )
          : authState.isLoggedIn
              ? const AppShell()
              : const LoginScreen(),
    );
  }
}
