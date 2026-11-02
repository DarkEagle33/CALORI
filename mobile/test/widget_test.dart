import 'package:calori_mobile/app/calori_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CaloriApp renders English and Turkish localizations in Light Mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: CaloriApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CALORI'), findsOneWidget);
    expect(find.text('CALORI Foundation Ready'), findsOneWidget);

    // Switch locale to Turkish via Riverpod state provider
    final element = tester.element(find.byType(CaloriApp));
    final container = ProviderScope.containerOf(element);
    container.read(appLocaleProvider.notifier).state = const Locale('tr');
    await tester.pumpAndSettle();

    expect(find.text('CALORI Altyapısı Hazır'), findsOneWidget);
  });
}
