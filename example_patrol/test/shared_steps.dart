import 'package:bdd_flutter/bdd_flutter.dart';
import 'package:example_patrol/main.dart';
import 'package:flutter_test/flutter_test.dart';

/// Steps used by the widget tests in `test/` and the Patrol tests in
/// `patrol_test/`. They only need a [WidgetTester], which both provide.
mixin SharedSteps {
  WidgetTester get tester;

  @Given('the app is running')
  Future<void> theAppIsRunning() async {
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
  }

  @Then('I see {string}')
  Future<void> iSee(String text) async {
    await tester.pumpAndSettle();
    expect(find.text(text), findsOneWidget);
  }
}
