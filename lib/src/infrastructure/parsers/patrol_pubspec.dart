import 'dart:io';

import 'package:yaml/yaml.dart';

/// The `patrol:` section of a project's `pubspec.yaml`, which the Patrol CLI
/// reads too.
class PatrolPubspec {
  final String path;

  const PatrolPubspec([this.path = 'pubspec.yaml']);

  bool get exists => File(path).existsSync();

  /// Where `patrol test` looks for tests, or `null` when it is not set and
  /// Patrol uses its default, `patrol_test/`.
  String? get testDirectory {
    if (!exists) return null;
    final patrol = _patrolSection();
    final directory = patrol is YamlMap ? patrol['test_directory'] : null;
    return directory is String && directory.trim().isNotEmpty ? directory.trim() : null;
  }

  dynamic _patrolSection() {
    try {
      final yaml = loadYaml(File(path).readAsStringSync());
      return yaml is YamlMap ? yaml['patrol'] : null;
    } on YamlException {
      return null; // pub reports a broken pubspec better than we can
    }
  }
}
