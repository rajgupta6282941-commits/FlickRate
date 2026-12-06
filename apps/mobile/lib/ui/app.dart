import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/app_controller.dart';
import '../state/auth_controller.dart';
import 'screens/app_shell.dart';
import 'screens/login_screen.dart';
import 'theme.dart';

class FlickRateApp extends ConsumerWidget {
  const FlickRateApp({super.key});

  static final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    ref.listen<String?>(
      appControllerProvider.select((state) => state.syncError),
      (previous, error) {
        if (error == null) return;
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(error)),
        );
      },
    );
    ref.listen<List<String>>(
      appControllerProvider.select((state) => state.unattributedLegacyKeys),
      (previous, keys) {
        if (keys.isEmpty || previous?.isNotEmpty == true) return;
        _messengerKey.currentState?.showSnackBar(
          const SnackBar(
            content: Text(
              'Some older local data was preserved because its account could not be verified.',
            ),
          ),
        );
      },
    );

    return MaterialApp(
      scaffoldMessengerKey: _messengerKey,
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
