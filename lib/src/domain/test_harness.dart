/// The test function a non-unit test is generated with, and the tester it
/// hands to the steps class.
///
/// Widget tests use [widget]: `testWidgets(name, (tester) async {...})`
/// with `late WidgetTester tester;` on the steps class. End-to-end tests use
/// another harness, such as [patrol]:
///
/// ```dart
/// patrolTest('Log in', ($) async {
///   final steps = LoginSteps()..$ = $;
///   ...
/// });
/// ```
class TestHarness {
  /// The function each test is declared with, e.g. `patrolTest`.
  final String testFunction;

  /// The type of the tester the function passes, e.g. `PatrolIntegrationTester`.
  final String testerType;

  /// The steps class field the tester is stored in, also used as the name
  /// of the test callback's parameter, e.g. `$`.
  final String testerField;

  /// The import that declares [testFunction] and [testerType].
  final String importUri;

  /// A Dart expression on [testerField] that gives a `WidgetTester`, e.g.
  /// `$.tester`, so a steps class can provide `tester` to shared steps
  /// written for widget tests; `null` when the tester has none.
  final String? widgetTesterExpression;

  /// Statements written at the top of the generated `main()`, before any
  /// test, e.g. `IntegrationTestWidgetsFlutterBinding.ensureInitialized();`.
  final List<String> mainSetUp;

  /// Imports the [mainSetUp] statements need.
  final List<String> mainImports;

  const TestHarness({
    required this.testFunction,
    required this.testerType,
    required this.testerField,
    required this.importUri,
    this.widgetTesterExpression,
    this.mainSetUp = const [],
    this.mainImports = const [],
  });

  /// `testWidgets` from `flutter_test`, for widget tests.
  static const TestHarness widget = TestHarness(
    testFunction: 'testWidgets',
    testerType: 'WidgetTester',
    testerField: 'tester',
    importUri: flutterTestImport,
    widgetTesterExpression: 'tester',
  );

  /// `patrolTest` from `package:patrol`.
  static const TestHarness patrol = TestHarness(
    testFunction: 'patrolTest',
    testerType: 'PatrolIntegrationTester',
    testerField: r'$',
    importUri: 'package:patrol/patrol.dart',
    widgetTesterExpression: r'$.tester',
  );

  /// `testWidgets` run on a device by Flutter's `integration_test`, which
  /// needs its binding set up before the tests.
  static const TestHarness integrationTest = TestHarness(
    testFunction: 'testWidgets',
    testerType: 'WidgetTester',
    testerField: 'tester',
    importUri: flutterTestImport,
    widgetTesterExpression: 'tester',
    mainSetUp: ['IntegrationTestWidgetsFlutterBinding.ensureInitialized();'],
    mainImports: ['package:integration_test/integration_test.dart'],
  );

  /// The import of `flutter_test`, which every generated test file uses.
  static const String flutterTestImport = 'package:flutter_test/flutter_test.dart';

  /// Whether the tester is a `WidgetTester` named `tester`, so a mixin's
  /// `tester` is overridden by the field itself.
  bool get isWidgetTester => testerField == 'tester' && testerType == 'WidgetTester';

  /// The field declaration a steps class needs, e.g. `late WidgetTester tester;`.
  String get fieldDeclaration => 'late $testerType $testerField;';

  /// The getter that gives shared steps their `tester`, or `null` when this
  /// harness has no [widgetTesterExpression] or stores a `WidgetTester` itself.
  String? get widgetTesterGetter {
    if (isWidgetTester || widgetTesterExpression == null) return null;
    return 'WidgetTester get tester => $widgetTesterExpression;';
  }
}
