import 'dart:io';

import 'package:bdd_flutter/src/domain/e2e_config.dart';
import 'package:bdd_flutter/src/domain/test_harness.dart';
import 'package:bdd_flutter/src/presentation/controllers/e2e_directory_check.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() => tempDir = Directory.systemTemp.createTempSync('bdd_e2e_check_test_'));
  tearDown(() => tempDir.deleteSync(recursive: true));

  List<String> check(String? preset, String dir, {String? pubspec}) {
    final path = '${tempDir.path}/$dir';
    Directory(path).createSync(recursive: true);
    if (pubspec != null) File('${tempDir.path}/pubspec.yaml').writeAsStringSync(pubspec);
    final harness = E2EConfig.presets[preset]?.harness ?? TestHarness.patrol;
    return E2EDirectoryCheck(
      projectDir: tempDir.path,
    ).warnings([E2EConfig(dir: path, harness: harness, preset: preset)]);
  }

  group('E2EDirectoryCheck', () {
    test('accepts integration_test/ and its subdirectories', () {
      expect(check('integration_test', 'integration_test/'), isEmpty);
      expect(check('integration_test', 'integration_test/flows/'), isEmpty);
    });

    test('warns when integration_test features are elsewhere', () {
      expect(check('integration_test', 'e2e/'), [contains('outside integration_test/')]);
      expect(check('integration_test', 'integration_test_old/'), [contains('outside integration_test/')]);
    });

    test('compares a patrol dir with the default without test_directory', () {
      expect(check('patrol', 'patrol_test/', pubspec: 'name: app\n'), isEmpty);
      expect(check('patrol', 'e2e/', pubspec: 'name: app\n'), [contains('outside "patrol_test"')]);
    });

    test('compares a patrol dir with test_directory', () {
      const pubspec = 'name: app\npatrol:\n  test_directory: e2e\n';
      expect(check('patrol', 'e2e/', pubspec: pubspec), isEmpty);
      expect(check('patrol', 'e2e/login/', pubspec: pubspec), isEmpty);
      expect(check('patrol', 'patrol_test/', pubspec: pubspec), [contains('outside "e2e"')]);
    });

    test('says nothing about patrol without a pubspec, or about a custom harness', () {
      expect(check('patrol', 'e2e/'), isEmpty);
      expect(check(null, 'e2e/', pubspec: 'name: app\n'), isEmpty);
    });
  });
}
