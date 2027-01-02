import 'dart:io';

import 'package:yaml/yaml.dart';

import '../../domain/e2e_config.dart';
import '../../domain/normalize_path.dart';

/// Finds end-to-end directories whose tests would silently not run as meant:
/// `flutter test` and `patrol test` each have their own rule for where
/// end-to-end tests live, which bdd_flutter's config does not change.
class E2EDirectoryCheck {
  /// Where `pubspec.yaml` is; the current directory when null.
  final String? projectDir;

  const E2EDirectoryCheck({this.projectDir});

  /// A warning for each problem in [setups].
  List<String> warnings(List<E2EConfig> setups) => [
    for (final setup in setups) ...[
      if (!Directory(setup.dir).existsSync())
        'e2e directory "${setup.dir}" not found, so no end-to-end tests were generated for it.',
      ?_runnerWarning(setup),
    ],
  ];

  String? _runnerWarning(E2EConfig setup) => switch (setup.preset) {
    E2EConfig.integrationTestPreset when !_isWithin(setup.dir, 'integration_test') =>
      'e2e directory "${setup.dir}" is outside integration_test/. `flutter test` runs tests there as widget tests '
          'on this computer, not on a device; move them into integration_test/.',
    E2EConfig.patrolPreset => _patrolWarning(setup.dir),
    _ => null,
  };

  String? _patrolWarning(String dir) {
    final testDirectory = _patrolTestDirectory();
    if (testDirectory == null || _isWithin(dir, testDirectory)) return null;
    return 'e2e directory "$dir" is outside "$testDirectory", where `patrol test` looks for tests; '
        'set `test_directory: ${normalizePath(dir)}` under `patrol:` in pubspec.yaml.';
  }

  /// Patrol's `test_directory`, or its default; `null` without a readable
  /// `pubspec.yaml`.
  String? _patrolTestDirectory() {
    final pubspec = File('$_root/pubspec.yaml');
    if (!pubspec.existsSync()) return null;
    try {
      final yaml = loadYaml(pubspec.readAsStringSync());
      final patrol = yaml is YamlMap ? yaml['patrol'] : null;
      final directory = patrol is YamlMap ? patrol['test_directory'] : null;
      return directory is String ? directory : 'patrol_test';
    } on YamlException {
      return null;
    }
  }

  bool _isWithin(String dir, String parent) => '${_absolute(dir)}/'.startsWith('${_absolute(parent)}/');

  String get _root => projectDir ?? Directory.current.path;

  String _absolute(String path) => normalizePath(Directory(path).isAbsolute ? path : '$_root/$path');
}
