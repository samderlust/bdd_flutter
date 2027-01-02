import 'package:bdd_flutter/bdd_flutter.dart';
import 'package:example/main.dart' as app;
import 'package:flutter/material.dart' hide Step;
import 'package:flutter_test/flutter_test.dart';

import '../../test/shared_steps.dart';

/// The steps of the feature "Login journey".
///
/// End to end: these steps start the real app and log in with the real
/// [AuthRepositoryImpl], unlike `test/login`, which pumps the login screen
/// with a mock repository.
class LoginJourneySteps with SharedSteps {
  late WidgetTester tester;

  @Given('the app is running')
  Future<void> theAppIsRunning() async {
    app.main();
    await tester.pumpAndSettle();
  }

  @When('I log in as {string} with password {string}')
  Future<void> iLogInAsWithPassword(String email, String password) async {
    await tester.enterText(find.widgetWithText(TextField, 'Email'), email);
    await tester.enterText(find.widgetWithText(TextField, 'Password'), password);
    await iTap('Login');
  }

  @When('I tap {string}')
  Future<void> iTap(String label) async {
    await tester.tap(find.widgetWithText(ElevatedButton, label));
    // The real repository answers after a delay of up to a second. Logging out
    // shows no animation meanwhile, so pumpAndSettle alone would return early.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  @Then('I see {string}')
  Future<void> iSee(String text) async {
    expect(find.textContaining(text), findsOneWidget);
  }

  @Then('I see the login form')
  Future<void> iSeeTheLoginForm() async {
    expect(find.widgetWithText(TextField, 'Email'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);
  }
}
