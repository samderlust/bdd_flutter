import 'package:bdd_flutter/bdd_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import '../../test/shared_steps.dart';

/// The steps of the feature "Login".
///
/// Write one method per step, annotated with `@Given`, `@When`, `@Then` or
/// `@StepDefinition` and a Cucumber Expression, e.g.
/// `@When('I add {int} {string}')`. `build` matches every step of
/// login.feature against them.
class LoginSteps with SharedSteps {
  late PatrolIntegrationTester $;

  @override
  WidgetTester get tester => $.tester;

  @When('I log in as {string}')
  Future<void> iLogInAs(String user) async {
    await $(#email).enterText(user);
    await $(#login).tap();
  }

  /// Outside the app, so only a native test can do it.
  @When('I leave the app and come back')
  Future<void> iLeaveTheAppAndComeBack() async {
    await $.platform.mobile.pressHome();
    await $.platform.mobile.openApp();
  }
}
