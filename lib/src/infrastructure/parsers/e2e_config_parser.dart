import 'package:yaml/yaml.dart';

import '../../domain/e2e_config.dart';
import '../../domain/test_harness.dart';
import 'patrol_pubspec.dart';

/// Reads the `e2e` section of the config: one setup, or a list of them.
///
/// A setup is a `dir` and either a `preset` or the harness keys
/// (`test_function`, `tester_type`, `tester_field`, `import`,
/// `widget_tester`, `main_setup`, `main_imports`); keys given next to a
/// preset override it. Without a `dir`, the `patrol` preset uses Patrol's own
/// `test_directory` from `pubspec.yaml`, so it is not repeated.
class E2EConfigParser {
  final PatrolPubspec patrolPubspec;

  const E2EConfigParser({this.patrolPubspec = const PatrolPubspec()});

  /// Parses [value], the YAML under `e2e`.
  ///
  /// Throws [FormatException] for an invalid setup, or when directories
  /// overlap so that a feature would have two kinds of test.
  List<E2EConfig> parse(dynamic value, {required String testDir}) {
    if (value == null) return const [];
    final setups = [
      for (final item in value is YamlList ? value : [value]) _parseSetup(item),
    ];
    _checkDirectories(setups, testDir);
    return setups;
  }

  void _checkDirectories(List<E2EConfig> setups, String testDir) {
    for (final (index, setup) in setups.indexed) {
      if (setup.covers(testDir)) {
        throw FormatException(
          'e2e.dir "${setup.dir}" contains test_dir "$testDir", so every test would be end-to-end; '
          'use another directory.${_origin([setup])}',
        );
      }
      for (final other in setups.skip(index + 1).where(setup.overlaps)) {
        throw FormatException(
          'e2e directories "${setup.dir}" and "${other.dir}" overlap; use separate directories.'
          '${_origin([setup, other])}',
        );
      }
    }
  }

  /// Where a Patrol directory the user did not write in the config is from.
  String _origin(List<E2EConfig> setups) {
    final directory = patrolPubspec.testDirectory;
    final isUsed = setups.any((s) => s.preset == E2EConfig.patrolPreset && s.dir == directory);
    return isUsed ? ' "$directory" is the `test_directory` under `patrol:` in pubspec.yaml.' : '';
  }

  String? _defaultDir(E2EConfig? preset) {
    final patrolDir = preset?.preset == E2EConfig.patrolPreset ? patrolPubspec.testDirectory : null;
    return patrolDir ?? preset?.dir;
  }

  E2EConfig _parseSetup(dynamic value) {
    if (value is! YamlMap) {
      throw const FormatException('e2e must be a map with dir and preset, or a list of such maps.');
    }
    final preset = _preset(value['preset']);
    final dir = _string(value, 'dir') ?? _defaultDir(preset);
    final harness = _harness(value, preset?.harness);
    if (dir == null || harness == null) {
      throw const FormatException(
        'e2e needs dir and a preset, or dir, test_function, tester_type, tester_field and import.',
      );
    }
    return E2EConfig(dir: dir, harness: harness, preset: preset?.preset);
  }

  E2EConfig? _preset(dynamic name) {
    if (name == null) return null;
    final preset = E2EConfig.presets[name.toString()];
    if (preset != null) return preset;
    throw FormatException('Unknown e2e preset "$name"; known: ${E2EConfig.presets.keys.join(', ')}.');
  }

  /// The harness, or `null` when a key it needs is missing.
  TestHarness? _harness(YamlMap value, TestHarness? preset) {
    final testFunction = _string(value, 'test_function') ?? preset?.testFunction;
    final testerType = _string(value, 'tester_type') ?? preset?.testerType;
    final testerField = _string(value, 'tester_field') ?? preset?.testerField;
    final importUri = _string(value, 'import') ?? preset?.importUri;
    if (testFunction == null || testerType == null || testerField == null || importUri == null) return null;
    return TestHarness(
      testFunction: testFunction,
      testerType: testerType,
      testerField: testerField,
      importUri: importUri,
      widgetTesterExpression: _string(value, 'widget_tester') ?? preset?.widgetTesterExpression,
      mainSetUp: _stringList(value, 'main_setup', preset?.mainSetUp),
      mainImports: _stringList(value, 'main_imports', preset?.mainImports),
    );
  }

  /// The text under [key], or `null` when it is not set; anything else would
  /// end up in generated code or match no directory.
  String? _string(YamlMap map, String key) => map[key] == null ? null : _text(key, map[key]);

  List<String> _stringList(YamlMap map, String key, List<String>? fallback) {
    if (!map.containsKey(key)) return fallback ?? const [];
    final value = map[key];
    if (value == null) return const [];
    if (value is! YamlList) throw FormatException('e2e.$key must be a list.');
    return [for (final item in value) _text(key, item)];
  }

  String _text(String key, dynamic value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    throw FormatException('e2e.$key must be non-empty text, not "$value".');
  }
}
