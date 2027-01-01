import 'dart:io';

import 'package:yaml/yaml.dart';

import '../../domain/config.dart';
import '../../domain/e2e_config.dart';
import '../../domain/steps_mode.dart';
import '../../domain/test_harness.dart';

/// Reads configuration from `.bdd_flutter/config.yaml`.
///
/// Returns [BDDConfig] with defaults for any missing options.
/// If the config file does not exist, all defaults are used.
class ConfigParser {
  static const String defaultConfigDir = '.bdd_flutter';
  static const String defaultConfigFile = '$defaultConfigDir/config.yaml';

  final String configFile;

  ConfigParser({String? configFile}) : configFile = configFile ?? defaultConfigFile;

  /// Loads the config file and returns a [BDDConfig].
  ///
  /// Throws [FormatException] for an unknown `steps_mode` or an invalid
  /// `e2e` section.
  Future<BDDConfig> loadConfig() async {
    final file = File(configFile);

    if (!file.existsSync()) {
      return const BDDConfig();
    }

    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      return const BDDConfig();
    }

    final yaml = loadYaml(content);
    if (yaml is! YamlMap) {
      return const BDDConfig();
    }

    final stepsMode = StepsMode.parse(yaml['steps_mode']?.toString());
    final e2e = _parseE2E(yaml['e2e']);
    if (e2e != null && stepsMode == StepsMode.contract) {
      throw const FormatException('e2e tests need steps_mode: expressions.');
    }
    final testDir = yaml['test_dir'] as String? ?? 'test/';
    if (e2e != null && e2e.covers(testDir)) {
      throw FormatException(
        'e2e.dir "${e2e.dir}" contains test_dir "$testDir", so every test would be end-to-end; use another directory.',
      );
    }
    return BDDConfig(
      e2e: e2e,
      testDir: testDir,
      generateWidgetTests: yaml['generate_widget_tests'] as bool? ?? true,
      ignoreFeatures: _parseStringList(yaml['ignore_features']),
      additionalImports: _parseStringList(yaml['additional_imports']),
      stepsSuffix: yaml['steps_suffix'] as String? ?? 'Steps',
      legacyScenarioSuffix: yaml['scenario_suffix'] as String? ?? 'Scenario',
      stepsMode: stepsMode,
    );
  }

  /// The `e2e` section: a `dir` and either a `preset` or the harness keys
  /// (`test_function`, `tester_type`, `tester_field`, `import`,
  /// `widget_tester`, `main_setup`, `main_imports`); keys given next to a
  /// preset override it.
  E2EConfig? _parseE2E(dynamic value) {
    if (value == null) return null;
    if (value is! YamlMap) throw const FormatException('e2e must be a map with dir and preset.');
    final presetName = value['preset']?.toString();
    final presetConfig = presetName == null ? null : E2EConfig.presets[presetName];
    if (presetName != null && presetConfig == null) {
      throw FormatException('Unknown e2e preset "$presetName"; known: ${E2EConfig.presets.keys.join(', ')}.');
    }
    final preset = presetConfig?.harness;
    String? read(String key, String? fallback) => _e2eString(key, value[key]) ?? fallback;
    final dir = read('dir', presetConfig?.dir);
    final testFunction = read('test_function', preset?.testFunction);
    final testerType = read('tester_type', preset?.testerType);
    final testerField = read('tester_field', preset?.testerField);
    final importUri = read('import', preset?.importUri);
    if (dir == null || testFunction == null || testerType == null || testerField == null || importUri == null) {
      throw const FormatException(
        'e2e needs dir and a preset, or dir, test_function, tester_type, tester_field and import.',
      );
    }
    final harness = TestHarness(
      testFunction: testFunction,
      testerType: testerType,
      testerField: testerField,
      importUri: importUri,
      widgetTesterExpression: read('widget_tester', preset?.widgetTesterExpression),
      mainSetUp: value.containsKey('main_setup')
          ? _e2eStringList('main_setup', value['main_setup'])
          : preset?.mainSetUp ?? const [],
      mainImports: value.containsKey('main_imports')
          ? _e2eStringList('main_imports', value['main_imports'])
          : preset?.mainImports ?? const [],
    );
    return E2EConfig(dir: dir, harness: harness);
  }

  /// [value] as text, or null when it is not set; anything else would end up
  /// in generated code or match no directory.
  String? _e2eString(String key, dynamic value) {
    if (value == null) return null;
    if (value is String && value.trim().isNotEmpty) return value.trim();
    throw FormatException('e2e.$key must be non-empty text, not "$value".');
  }

  List<String> _e2eStringList(String key, dynamic value) {
    if (value == null) return const [];
    if (value is! YamlList) throw FormatException('e2e.$key must be a list.');
    return [for (final item in value) _e2eString(key, item) ?? (throw FormatException('e2e.$key has an empty item.'))];
  }

  List<String> _parseStringList(dynamic value) {
    if (value is YamlList) {
      return value.map((e) => e.toString()).toList();
    }
    return [];
  }
}
