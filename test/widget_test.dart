import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:saleem_app/app/app.dart';
import 'package:saleem_app/core/widgets/saleem_fields.dart';
import 'package:saleem_app/features/authentication/presentation/pages/login_page.dart';
import 'package:saleem_app/features/dashboards/presentation/pages/dashboard_page.dart';

void main() {
  testWidgets('signed-out app opens login after the splash', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SaleemApp()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    // Let the 320ms fade transition finish.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(DashboardPage), findsNothing);
    expect(find.text('مرحباً بك في سليم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login screen remains available for explicit sign-in',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginPage())),
    );
    await tester.pump();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(SaleemTextField), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
