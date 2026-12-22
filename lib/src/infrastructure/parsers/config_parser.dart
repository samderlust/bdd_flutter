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
    return BDDConfig(
      e2e: e2e,
      testDir: yaml['test_dir'] as String? ?? 'test/',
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
    String? read(String key, String? fallback) => value[key]?.toString() ?? fallback;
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
          ? _parseStringList(value['main_setup'])
          : preset?.mainSetUp ?? const [],
      mainImports: value.containsKey('main_imports')
          ? _parseStringList(value['main_imports'])
          : preset?.mainImports ?? const [],
    );
    return E2EConfig(dir: dir, harness: harness);
  }

  List<String> _parseStringList(dynamic value) {
    if (value is YamlList) {
      return value.map((e) => e.toString()).toList();
    }
    return [];
  }
}
