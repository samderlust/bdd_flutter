import 'dart:io';

import '../../domain/e2e_config.dart';
import '../../domain/normalize_path.dart';
import '../../infrastructure/parsers/patrol_pubspec.dart';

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

  /// Only a `dir` in the config can differ: without one, the preset uses
  /// `test_directory` itself.
  String? _patrolWarning(String dir) {
    final pubspec = PatrolPubspec('$_root/pubspec.yaml');
    final testDirectory = pubspec.testDirectory ?? 'patrol_test';
    if (!pubspec.exists || _isWithin(dir, testDirectory)) return null;
    return 'e2e directory "$dir" is outside "$testDirectory", where `patrol test` looks for tests; '
        'set `test_directory: ${normalizePath(dir)}` under `patrol:` in pubspec.yaml and leave out `dir`.';
  }

  bool _isWithin(String dir, String parent) => '${_absolute(dir)}/'.startsWith('${_absolute(parent)}/');

  String get _root => projectDir ?? Directory.current.path;

  String _absolute(String path) => normalizePath(Directory(path).isAbsolute ? path : '$_root/$path');
}
