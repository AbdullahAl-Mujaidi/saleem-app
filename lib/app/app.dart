import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/app_locale.dart';
import '../features/authentication/presentation/providers/auth_controller.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget: wires localization, the SALEEM theme and GoRouter together.
class SaleemApp extends ConsumerWidget {
  const SaleemApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeControllerProvider);
    final router = ref.watch(appRouterProvider);
    ref.listen(authFlowProvider, (previous, next) {
      if (next.passwordRecovery && previous?.passwordRecovery != true) {
        router.go('/reset-password');
      }
    });

    return MaterialApp.router(
      title: 'SALEEM | سليم',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
