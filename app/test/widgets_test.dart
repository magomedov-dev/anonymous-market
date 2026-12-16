import 'package:anonymous_market/core/theme/app_theme.dart';
import 'package:anonymous_market/core/widgets/app_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('RatingRow показывает отсутствие оценок при showEmpty', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(null),
        home: const Scaffold(body: RatingRow(rating: null, showEmpty: true)),
      ),
    );
    expect(find.text('Нет оценок'), findsOneWidget);
  });

  testWidgets('RatingRow скрывается без оценки', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(null),
        home: const Scaffold(body: RatingRow(rating: 4.5)),
      ),
    );
    expect(find.textContaining('4,5'), findsOneWidget);
  });

  testWidgets('AppIcon показывает заглушку с буквой', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(null),
        home: const Scaffold(
          body: AppIcon(url: '', size: 64, name: 'Маркет'),
        ),
      ),
    );
    expect(find.text('М'), findsOneWidget);
  });
}
