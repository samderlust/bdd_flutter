import 'dart:io';

import 'package:yaml/yaml.dart';

import '../../domain/config.dart';
import '../../domain/steps_mode.dart';
import 'e2e_config_parser.dart';
import 'patrol_pubspec.dart';

/// Reads configuration from `.bdd_flutter/config.yaml`.
///
/// Returns [BDDConfig] with defaults for any missing options.
/// If the config file does not exist, all defaults are used.
class ConfigParser {
  static const String defaultConfigDir = '.bdd_flutter';
  static const String defaultConfigFile = '$defaultConfigDir/config.yaml';

  final String configFile;

  final PatrolPubspec _patrolPubspec;

  ConfigParser({String? configFile, PatrolPubspec patrolPubspec = const PatrolPubspec()})
    : configFile = configFile ?? defaultConfigFile,
      _patrolPubspec = patrolPubspec;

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
    final testDir = yaml['test_dir'] as String? ?? 'test/';
    final e2e = E2EConfigParser(patrolPubspec: _patrolPubspec).parse(yaml['e2e'], testDir: testDir);
    if (e2e.isNotEmpty && stepsMode == StepsMode.contract) {
      throw const FormatException('e2e tests need steps_mode: expressions.');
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

  List<String> _parseStringList(dynamic value) {
    if (value is YamlList) {
      return value.map((e) => e.toString()).toList();
    }
    return [];
  }
}
