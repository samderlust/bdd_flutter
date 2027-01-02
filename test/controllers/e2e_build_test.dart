import 'dart:io';

import 'package:bdd_flutter/src/domain/config.dart';
import 'package:bdd_flutter/src/domain/e2e_config.dart';
import 'package:bdd_flutter/src/domain/feature.dart';
import 'package:bdd_flutter/src/domain/test_harness.dart';
import 'package:bdd_flutter/src/infrastructure/parsers/feature_parser.dart';
import 'package:bdd_flutter/src/presentation/controllers/build_report.dart';
import 'package:bdd_flutter/src/presentation/controllers/expressions_build.dart';
import 'package:test/test.dart';

const String _loginFeature = '''
Feature: Login
  Scenario: Valid user
    When I log in as "ann"
''';

const String _cartFeature = '''
Feature: Shopping cart
  Scenario: Add
    When I log in as "bob"
''';

const String _sharedSteps = '''
import 'package:bdd_flutter/bdd_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

mixin SharedSteps {
  WidgetTester get tester;

  @When('I log in as {string}')
  Future<void> iLogInAs(String user) async {}
}
''';

void main() {
  late Directory tempDir;

  setUp(() => tempDir = Directory.systemTemp.createTempSync('bdd_e2e_build_test_'));
  tearDown(() => tempDir.deleteSync(recursive: true));

  String path(String relative) => '${tempDir.path}/$relative';

  void write(String relative, String content) {
    File(path(relative))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  String read(String relative) => File(path(relative)).readAsStringSync();

  Future<BuildReport> build(
    List<String> featurePaths, {
    String e2eDir = 'patrol_test/',
    TestHarness harness = TestHarness.patrol,
  }) async {
    final features = <Feature>[for (final p in featurePaths) await const FeatureParser().parseFeature(path(p))];
    final config = BDDConfig(
      testDir: path('test/'),
      e2e: [E2EConfig(dir: path(e2eDir), harness: harness)],
    );
    final report = BuildReport();
    await const ExpressionsBuild().run(features, config, report, (filePath, content, {created = false}) async {
      File(filePath).writeAsStringSync(content);
      report.written(filePath, created: created);
    });
    return report;
  }

  group('ExpressionsBuild with e2e', () {
    test('generates patrolTest and a steps class holding \$', () async {
      // Arrange
      write('patrol_test/login/login.feature', _loginFeature);

      // Act
      await build(['patrol_test/login/login.feature']);

      // Assert
      final testFile = read('patrol_test/login/login.bdd_test.dart');
      expect(testFile, contains("import 'package:patrol/patrol.dart';"));
      expect(testFile, contains(r"patrolTest('Valid user', ($) async {"));
      expect(testFile, contains(r'final steps = LoginSteps()..$ = $;'));
      final steps = read('patrol_test/login/login_steps.dart');
      expect(steps, contains("import 'package:patrol/patrol.dart';"));
      expect(steps, contains(r'late PatrolIntegrationTester $;'));
    });

    test('keeps testWidgets for features in the test directory', () async {
      // Arrange
      write('test/cart/cart.feature', _cartFeature);

      // Act
      await build(['test/cart/cart.feature']);

      // Assert
      expect(read('test/cart/cart.bdd_test.dart'), contains("testWidgets('Add', (tester) async {"));
    });

    test('gives shared steps their tester from the patrol tester', () async {
      // Arrange
      write('test/shared_steps.dart', _sharedSteps);
      write('test/cart/cart.feature', _cartFeature);
      write('patrol_test/login/login.feature', _loginFeature);

      // Act
      final report = await build(['test/cart/cart.feature', 'patrol_test/login/login.feature']);

      // Assert
      final steps = read('patrol_test/login/login_steps.dart');
      expect(steps, contains("import '../../test/shared_steps.dart';"));
      expect(steps, contains('class LoginSteps with SharedSteps {'));
      expect(steps, contains(r'WidgetTester get tester => $.tester;'));
      expect(read('patrol_test/login/login.bdd_test.dart'), contains("await steps.iLogInAs('ann');"));
      expect(report.warnings, isEmpty);
    });

    test('warns when a steps class lacks the patrol tester or the shared tester', () async {
      // Arrange
      write('test/shared_steps.dart', _sharedSteps);
      write('patrol_test/login/login.feature', _loginFeature);
      write('patrol_test/login/login_steps.dart', '''
import '../../test/shared_steps.dart';

class LoginSteps with SharedSteps {}
''');

      // Act
      final report = await build(['patrol_test/login/login.feature']);

      // Assert
      expect(report.warnings, contains(contains(r'add `late PatrolIntegrationTester $;` to LoginSteps')));
      expect(report.warnings, contains(contains(r'add `@override WidgetTester get tester => $.tester;`')));
    });

    test('leaves # out of end-to-end test names, which Android cuts there', () async {
      // Arrange
      const feature = '''
Feature: Issue #7
  Rule: Rule #8
    Scenario: Plain #9
      When I log in as "#ann"

    Scenario Outline: Outline #10
      When I log in as "<user>"

      Examples: Users #11
        | user |
        | #bob |
''';
      write('patrol_test/login/login.feature', feature);
      write('test/login/login.feature', feature);

      // Act
      await build(['patrol_test/login/login.feature', 'test/login/login.feature']);

      // Assert
      final names = RegExp(r"(?:group|patrolTest|testWidgets)\(\s*'([^']*)'");
      List<String> namesIn(String file) => [for (final m in names.allMatches(read(file))) m.group(1)!];
      expect(namesIn('patrol_test/login/login.bdd_test.dart'), [
        'Issue 7',
        'Rule: Rule 8',
        'Plain 9',
        'Outline 10',
        'Users 11 1 (user: bob)',
      ]);
      expect(namesIn('test/login/login.bdd_test.dart'), [
        'Issue #7',
        'Rule: Rule #8',
        'Plain #9',
        'Outline #10',
        'Users #11 #1 (user: #bob)',
      ]);
      expect(read('patrol_test/login/login.bdd_test.dart'), contains('When I log in as "#ann"'));
    });

    test('ignores @unitTest in an end-to-end feature, with a warning', () async {
      // Arrange
      write('patrol_test/login/login.feature', '@unitTest\n$_loginFeature');

      // Act
      final report = await build(['patrol_test/login/login.feature']);

      // Assert
      expect(read('patrol_test/login/login.bdd_test.dart'), contains('patrolTest('));
      expect(report.warnings, contains(contains('@unitTest is ignored')));
    });

    test('generates integration_test tests with the binding set up', () async {
      // Arrange
      write('test/shared_steps.dart', _sharedSteps);
      write('integration_test/login/login.feature', _loginFeature);

      // Act
      final report = await build(
        ['integration_test/login/login.feature'],
        e2eDir: 'integration_test/',
        harness: TestHarness.integrationTest,
      );

      // Assert
      final testFile = read('integration_test/login/login.bdd_test.dart');
      expect(testFile, contains("import 'package:integration_test/integration_test.dart';"));
      expect(testFile, contains('void main() {\n  IntegrationTestWidgetsFlutterBinding.ensureInitialized();\n'));
      expect(testFile, contains("testWidgets('Valid user', (tester) async {"));
      expect(testFile, contains('final steps = LoginSteps()..tester = tester;'));
      final steps = read('integration_test/login/login_steps.dart');
      expect(steps, contains('@override\n  late WidgetTester tester;'));
      expect(steps, isNot(contains('get tester')));
      expect(report.warnings, isEmpty);
    });

    test('writes no binding set-up for widget tests in the test directory', () async {
      // Arrange
      write('test/cart/cart.feature', _cartFeature);

      // Act
      await build(['test/cart/cart.feature'], e2eDir: 'integration_test/', harness: TestHarness.integrationTest);

      // Assert
      final testFile = read('test/cart/cart.bdd_test.dart');
      expect(testFile, isNot(contains('IntegrationTestWidgetsFlutterBinding')));
      expect(testFile, isNot(contains('integration_test.dart')));
    });
  });
}
