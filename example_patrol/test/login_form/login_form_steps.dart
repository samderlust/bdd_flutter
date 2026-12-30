import 'package:flutter_test/flutter_test.dart';

import '../shared_steps.dart';

/// The steps of the feature "Login form".
///
/// Write one method per step, annotated with `@Given`, `@When`, `@Then` or
/// `@StepDefinition` and a Cucumber Expression, e.g.
/// `@When('I add {int} {string}')`. `build` matches every step of
/// login_form.feature against them.
class LoginFormSteps with SharedSteps {
  @override
  late WidgetTester tester;
}
