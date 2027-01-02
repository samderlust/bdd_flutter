import 'dart:io';

import 'package:bdd_flutter/src/domain/steps_mode.dart';
import 'package:bdd_flutter/src/domain/test_harness.dart';
import 'package:bdd_flutter/src/infrastructure/parsers/config_parser.dart';
import 'package:bdd_flutter/src/infrastructure/parsers/patrol_pubspec.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('bdd_config_test_');
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  ConfigParser parserInDir() {
    return ConfigParser(
      configFile: '${tempDir.path}/.bdd_flutter/config.yaml',
      patrolPubspec: PatrolPubspec('${tempDir.path}/pubspec.yaml'),
    );
  }

  group('ConfigParser', () {
    test('returns defaults when config file does not exist', () async {
      final config = await parserInDir().loadConfig();

      expect(config.testDir, equals('test/'));
      expect(config.generateWidgetTests, isTrue);
      expect(config.ignoreFeatures, isEmpty);
      expect(config.additionalImports, isEmpty);
      expect(config.stepsSuffix, equals('Steps'));
      expect(config.stepsMode, StepsMode.expressions);
    });

    test('reads steps_mode, keeping 2.x behaviour with contract', () async {
      // Arrange
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('steps_mode: contract\n');

      // Act
      final config = await parserInDir().loadConfig();

      // Assert
      expect(config.stepsMode, StepsMode.contract);
    });

    test('rejects an unknown steps_mode', () async {
      // Arrange
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('steps_mode: v2\n');

      // Act & Assert
      await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
    });

    test('parses config file with all options', () async {
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('''
generate_widget_tests: false
ignore_features:
  - test/features/login.feature
  - test/features/signup.feature
''');

      final config = await parserInDir().loadConfig();

      expect(config.generateWidgetTests, isFalse);
      expect(config.ignoreFeatures, hasLength(2));
      expect(config.ignoreFeatures, contains('test/features/login.feature'));
      expect(config.ignoreFeatures, contains('test/features/signup.feature'));
    });

    test('returns defaults for empty config file', () async {
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('');

      final config = await parserInDir().loadConfig();

      expect(config.generateWidgetTests, isTrue);
    });

    test('handles partial config', () async {
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('''
generate_widget_tests: false
''');

      final config = await parserInDir().loadConfig();

      expect(config.generateWidgetTests, isFalse);
      expect(config.ignoreFeatures, isEmpty);
      expect(config.testDir, equals('test/'));
      expect(config.stepsSuffix, equals('Steps'));
    });

    test('parses test_dir option', () async {
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('''
test_dir: "integration_test/"
''');

      final config = await parserInDir().loadConfig();

      expect(config.testDir, equals('integration_test/'));
    });

    test('parses additional_imports option', () async {
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('''
additional_imports:
  - "package:mocktail/mocktail.dart"
  - "test/helpers/test_helpers.dart"
''');

      final config = await parserInDir().loadConfig();

      expect(config.additionalImports, hasLength(2));
      expect(config.additionalImports, contains('package:mocktail/mocktail.dart'));
      expect(config.additionalImports, contains('test/helpers/test_helpers.dart'));
    });

    test('parses steps_suffix and keeps scenario_suffix for migrate', () async {
      Directory('${tempDir.path}/.bdd_flutter').createSync();
      File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync('''
steps_suffix: "Definitions"
scenario_suffix: "Steps"
''');

      final config = await parserInDir().loadConfig();

      expect(config.stepsSuffix, equals('Definitions'));
      expect(config.legacyScenarioSuffix, equals('Steps'));
    });

    group('e2e', () {
      Future<void> writeConfig(String yaml) async {
        Directory('${tempDir.path}/.bdd_flutter').createSync();
        File('${tempDir.path}/.bdd_flutter/config.yaml').writeAsStringSync(yaml);
      }

      test('is empty when absent', () async {
        expect((await parserInDir().loadConfig()).e2e, isEmpty);
      });

      test('reads the patrol preset with its default dir', () async {
        // Arrange
        await writeConfig('e2e:\n  preset: patrol\n');

        // Act
        final config = await parserInDir().loadConfig();

        // Assert
        expect(config.e2e.single.dir, 'patrol_test/');
        expect(config.e2e.single.harness.testFunction, 'patrolTest');
        expect(config.e2e.single.harness.testerField, r'$');
        expect(config.featureDirs, ['test/', 'patrol_test/']);
      });

      group('with test_directory in pubspec.yaml', () {
        void writePubspec(String directory) {
          File(
            '${tempDir.path}/pubspec.yaml',
          ).writeAsStringSync('name: app\npatrol:\n  app_name: App\n  test_directory: $directory\n');
        }

        test('uses it for the patrol preset', () async {
          writePubspec('e2e');
          await writeConfig('e2e:\n  preset: patrol\n');
          expect((await parserInDir().loadConfig()).e2e.single.dir, 'e2e');
        });

        test('prefers dir from the config', () async {
          writePubspec('e2e');
          await writeConfig('e2e:\n  preset: patrol\n  dir: e2e/features/\n');
          expect((await parserInDir().loadConfig()).e2e.single.dir, 'e2e/features/');
        });

        test('leaves the integration_test preset alone', () async {
          writePubspec('e2e');
          await writeConfig('e2e:\n  preset: integration_test\n');
          expect((await parserInDir().loadConfig()).e2e.single.dir, 'integration_test/');
        });

        test('says where the directory is from when it overlaps another setup', () async {
          writePubspec('integration_test');
          await writeConfig('e2e:\n  - preset: integration_test\n  - preset: patrol\n');
          await expectLater(
            parserInDir().loadConfig(),
            throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('in pubspec.yaml'))),
          );
        });

        test('falls back to patrol_test/ when it is blank or the pubspec is broken', () async {
          await writeConfig('e2e:\n  preset: patrol\n');
          writePubspec('""');
          expect((await parserInDir().loadConfig()).e2e.single.dir, 'patrol_test/');
          File('${tempDir.path}/pubspec.yaml').writeAsStringSync('patrol: [');
          expect((await parserInDir().loadConfig()).e2e.single.dir, 'patrol_test/');
        });
      });

      test('reads the integration_test preset', () async {
        // Arrange
        await writeConfig('e2e:\n  preset: integration_test\n');

        // Act
        final e2e = (await parserInDir().loadConfig()).e2e.single;

        // Assert
        expect(e2e.dir, 'integration_test/');
        expect(e2e.harness.testFunction, 'testWidgets');
        expect(e2e.harness.isWidgetTester, isTrue);
        expect(e2e.harness.mainSetUp, ['IntegrationTestWidgetsFlutterBinding.ensureInitialized();']);
        expect(e2e.harness.mainImports, ['package:integration_test/integration_test.dart']);
      });

      test('lets keys next to a preset override it', () async {
        // Arrange
        await writeConfig('''
e2e:
  preset: integration_test
  dir: e2e/
  main_setup:
    - setUpE2e();
  main_imports:
    - package:my_app/e2e_setup.dart
''');

        // Act
        final e2e = (await parserInDir().loadConfig()).e2e.single;

        // Assert
        expect(e2e.dir, 'e2e/');
        expect(e2e.harness.mainSetUp, ['setUpE2e();']);
        expect(e2e.harness.mainImports, ['package:my_app/e2e_setup.dart']);
      });

      test('reads a custom harness', () async {
        // Arrange
        await writeConfig('''
e2e:
  dir: integration_test/
  test_function: myE2eTest
  tester_type: MyTester
  tester_field: app
  import: package:my_e2e/my_e2e.dart
''');

        // Act
        final harness = (await parserInDir().loadConfig()).e2e.single.harness;

        // Assert
        expect(harness.testFunction, 'myE2eTest');
        expect(harness.fieldDeclaration, 'late MyTester app;');
        expect(harness.importUri, 'package:my_e2e/my_e2e.dart');
        expect(harness.widgetTesterGetter, isNull);
      });

      test('rejects an unknown preset', () async {
        await writeConfig('e2e:\n  preset: maestro\n');
        await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
      });

      test('rejects a custom harness with missing keys', () async {
        await writeConfig('e2e:\n  dir: e2e/\n  test_function: myE2eTest\n');
        await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
      });

      for (final (name, line) in [
        ('an empty dir', 'dir: ""'),
        ('a blank test_function', 'test_function: "  "'),
        ('a list as dir', 'dir: [patrol_test, other]'),
        ('a map as import', 'import: {a: b}'),
        ('main_setup that is not a list', 'main_setup: init();'),
        ('an empty main_imports item', 'main_imports: [""]'),
        ('a missing main_imports item', 'main_imports: [~]'),
      ]) {
        test('rejects $name', () async {
          await writeConfig('e2e:\n  preset: patrol\n  $line\n');
          await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
        });
      }

      for (final (testDir, e2eDir) in [
        ('test/', 'test/'),
        ('test/', './test'),
        ('test/unit/', 'test/'),
        ('test/', '.'),
      ]) {
        test('rejects dir $e2eDir, which contains test_dir $testDir', () async {
          await writeConfig('test_dir: $testDir\ne2e:\n  preset: patrol\n  dir: $e2eDir\n');
          await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
        });
      }

      test('reads a list of setups, each with its own dir', () async {
        // Arrange
        await writeConfig('e2e:\n  - preset: integration_test\n  - preset: patrol\n    dir: e2e/\n');

        // Act
        final config = await parserInDir().loadConfig();

        // Assert
        expect(config.featureDirs, ['test/', 'integration_test/', 'e2e/']);
        expect(config.e2eFor('integration_test/a.feature')!.harness.testFunction, 'testWidgets');
        expect(config.e2eFor('e2e/a.feature')!.harness.testFunction, 'patrolTest');
        expect(config.e2eFor('test/a.feature'), isNull);
      });

      for (final (name, yaml) in [
        ('the same dir twice', 'e2e:\n  - preset: patrol\n  - preset: patrol\n'),
        (
          'a dir inside another',
          'e2e:\n  - preset: patrol\n    dir: e2e/native\n  - preset: integration_test\n    dir: e2e/\n',
        ),
        ('a list item that is not a map', 'e2e:\n  - patrol\n'),
        ('a list with steps_mode: contract', 'steps_mode: contract\ne2e:\n  - preset: patrol\n'),
      ]) {
        test('rejects $name', () async {
          await writeConfig(yaml);
          await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
        });
      }

      test('accepts a dir inside test_dir', () async {
        await writeConfig('e2e:\n  preset: patrol\n  dir: test/e2e/\n');
        expect((await parserInDir().loadConfig()).e2e.single.dir, 'test/e2e/');
      });

      test('rejects e2e with steps_mode: contract', () async {
        await writeConfig('steps_mode: contract\ne2e:\n  preset: patrol\n');
        await expectLater(parserInDir().loadConfig(), throwsA(isA<FormatException>()));
      });
    });

    test('patrol preset gives shared steps a WidgetTester', () {
      expect(TestHarness.patrol.widgetTesterGetter, r'WidgetTester get tester => $.tester;');
      expect(TestHarness.widget.widgetTesterGetter, isNull);
    });
  });
}
