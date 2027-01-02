import 'e2e_config.dart';
import 'steps_mode.dart';

/// Configuration loaded from `.bdd_flutter/config.yaml`.
///
/// Controls how the generator finds feature files, generates test code,
/// and names steps classes.
class BDDConfig {
  /// Directory to scan for `.feature` files.
  final String testDir;

  /// For scenarios without `@unitTest` or `@widgetTest`: when true,
  /// generates `testWidgets`; when false, generates `test`.
  final bool generateWidgetTests;

  /// Feature file paths to skip during generation.
  final List<String> ignoreFeatures;

  /// Imports added to each new `_steps.dart` file when it is created.
  ///
  /// Useful for shared test helpers, mock packages, etc.
  final List<String> additionalImports;

  /// Suffix appended to the steps class name.
  ///
  /// Default is `Steps` (e.g. `CounterSteps`, implementing
  /// `CounterStepsContract`).
  final String stepsSuffix;

  /// The 1.x `scenario_suffix`, read only by `migrate` to find 1.x classes.
  final String legacyScenarioSuffix;

  /// How steps are connected to code: Cucumber Expressions (default) or
  /// the 2.x generated contract.
  final StepsMode stepsMode;

  /// End-to-end test setups (e.g. Patrol), each with its own directory;
  /// empty when the project has none.
  final List<E2EConfig> e2e;

  const BDDConfig({
    this.e2e = const [],
    this.testDir = 'test/',
    this.generateWidgetTests = true,
    this.ignoreFeatures = const [],
    this.additionalImports = const [],
    this.stepsSuffix = 'Steps',
    this.legacyScenarioSuffix = 'Scenario',
    this.stepsMode = StepsMode.expressions,
  });

  /// The directories to scan for `.feature` files: [testDir], then the
  /// end-to-end directories.
  List<String> get featureDirs => [testDir, for (final setup in e2e) setup.dir];

  /// The end-to-end setup for the feature at [path], or `null` when it is a
  /// unit or widget feature.
  E2EConfig? e2eFor(String path) {
    for (final setup in e2e) {
      if (setup.contains(path)) return setup;
    }
    return null;
  }
}
