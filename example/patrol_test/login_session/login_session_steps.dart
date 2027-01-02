import 'package:bdd_flutter/bdd_flutter.dart';
import 'package:example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

/// The steps of the feature "Login session".
///
/// Patrol's tester `$` taps and types like `integration_test` does, and also
/// reaches outside the app.
class LoginSessionSteps {
  late PatrolIntegrationTester $;

  @Given('I am logged in as {string} with password {string}')
  Future<void> iAmLoggedInAs(String email, String password) async {
    await $.pumpWidgetAndSettle(const MainApp());
    await $(find.widgetWithText(TextField, 'Email')).enterText(email);
    await $(find.widgetWithText(TextField, 'Password')).enterText(password);
    await $(find.widgetWithText(ElevatedButton, 'Login')).tap();
    await iSee('Welcome');
  }

  @When('I leave the app and come back')
  Future<void> iLeaveTheAppAndComeBack() async {
    await $.platform.mobile.pressHome();
    await $.platform.mobile.openApp();
  }

  @Then('I see {string}')
  Future<void> iSee(String text) =>
      $(find.textContaining(text)).waitUntilVisible();
}
