import 'dart:io';

import 'package:bdd_flutter/src/infrastructure/formatting/code_formatter.dart';
import 'package:bdd_flutter/src/infrastructure/parsers/config_parser.dart';
import 'package:bdd_flutter/src/presentation/controllers/bdd_controller.dart';
import 'package:test/test.dart';

/// Collects what the build prints.
class _RecordingStdout implements Stdout {
  final StringBuffer buffer = StringBuffer();

  @override
  void writeln([Object? object = '']) => buffer.writeln(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tempDir;

  setUp(() => tempDir = Directory.systemTemp.createTempSync('bdd_e2e_dirs_test_'));
  tearDown(() => tempDir.deleteSync(recursive: true));

  void writeFeature(String relative, String name) {
    File('${tempDir.path}/$relative')
      ..createSync(recursive: true)
      ..writeAsStringSync('Feature: $name\n  Scenario: First\n    Given a step\n');
  }

  Future<String> build(String e2eDir) async {
    final configFile = File('${tempDir.path}/config.yaml')
      ..writeAsStringSync('test_dir: "${tempDir.path}/test/"\ne2e:\n  preset: patrol\n  dir: "$e2eDir"\n');
    final output = _RecordingStdout();
    await IOOverrides.runZoned(
      () => BDDController(
        configParser: ConfigParser(configFile: configFile.path),
        formatter: const NoFormatting(),
      ).generateFeatureTestCases(),
      stdout: () => output,
    );
    return output.buffer.toString();
  }

  group('e2e directories', () {
    for (final spelling in ['test/e2e/', './test/e2e', 'test//e2e/']) {
      test('builds a feature once when e2e.dir is $spelling, inside test_dir', () async {
        // Arrange
        writeFeature('test/cart/cart.feature', 'Cart');
        writeFeature('test/e2e/login/login.feature', 'Login');

        // Act
        final output = await build('${tempDir.path}/$spelling');

        // Assert
        expect(output, contains('Found 2 feature file(s).'));
        expect(output, contains('Generated: 2'));
        expect(File('${tempDir.path}/test/cart/cart.bdd_test.dart').readAsStringSync(), contains('testWidgets('));
        expect(File('${tempDir.path}/test/e2e/login/login.bdd_test.dart').readAsStringSync(), contains('patrolTest('));
      });
    }

    test('warns when e2e.dir does not exist', () async {
      // Arrange
      writeFeature('test/cart/cart.feature', 'Cart');

      // Act
      final output = await build('${tempDir.path}/patrol_tset/');

      // Assert
      expect(output, contains('Warning: e2e directory "${tempDir.path}/patrol_tset/" not found'));
      expect(output, contains('Generated: 1'));
    });
  });
}
