import 'dart:io';

import '../../domain/config.dart';
import '../../domain/feature.dart';
import '../../domain/feature_files.dart';
import '../../domain/shared_files.dart';
import '../../domain/step_definition.dart';
import '../../domain/steps_class.dart';
import '../../domain/test_harness.dart';
import '../../domain/unresolved_reason.dart';
import '../../domain/unresolved_step.dart';
import '../../infrastructure/builders/expression_step_calls.dart';
import '../../infrastructure/builders/expression_steps_file_builder.dart';
import '../../infrastructure/builders/test_file_builder.dart';
import '../../infrastructure/steps/steps_file_reader.dart';
import 'build_file_writer.dart';
import 'build_report.dart';
import 'undefined_steps.dart';

/// `build` for `steps_mode: expressions`: matches every step with the
/// Cucumber Expressions of the feature's steps class and the shared steps
/// mixin, writes the tests, and reports what the user has to fix.
///
/// It creates a steps file only when a feature has none, and never edits
/// one that exists: for undefined steps it prints snippets, as Cucumber
/// does, with the class each one belongs in.
class ExpressionsBuild {
  final StepsFileReader _reader;
  final ExpressionStepsFileBuilder _stepsFileBuilder;

  const ExpressionsBuild({
    StepsFileReader reader = const StepsFileReader(),
    ExpressionStepsFileBuilder stepsFileBuilder = const ExpressionStepsFileBuilder(),
  }) : _reader = reader,
       _stepsFileBuilder = stepsFileBuilder;

  /// Builds every feature in [features].
  Future<void> run(List<Feature> features, BDDConfig config, BuildReport report, BuildFileWriter write) async {
    final shared = _SharedContext.read(SharedFiles(config.testDir, stepsSuffix: config.stepsSuffix), _reader);
    final reported = <String>{};
    _warnOnce(report, reported, shared.problems);
    final sharedUsed = <StepDefinition>{};
    final undefined = UndefinedSteps(shared.files, shared.mixin);
    var unmigrated2x = 0;
    for (final feature in features) {
      final files = FeatureFiles(feature, stepsSuffix: config.stepsSuffix);
      if (_isUnmigrated1x(files)) {
        report.skip('Skipped (1.x scenarios file): ${feature.path}. Run `dart run bdd_flutter migrate` first.');
        continue;
      }
      if (_isUnmigrated2x(files)) {
        report.skip('Skipped (2.x steps contract): ${feature.path}.');
        unmigrated2x++;
        continue;
      }
      final used = await _buildFeature(files, config, shared, report, reported, write, undefined);
      sharedUsed.addAll(used.where((d) => d.ownerName == shared.mixin?.name));
    }
    _warnUnmigrated2x(report, unmigrated2x);
    _warnUnused(report, shared.mixin, sharedUsed, shared.files.stepsPath);
    undefined.hints().forEach(report.addUndefinedStep);
  }

  bool _isUnmigrated1x(FeatureFiles files) {
    return File(files.legacyScenariosPath).existsSync() && !File(files.stepsPath).existsSync();
  }

  /// Whether [files] still has its 2.x contract and a steps class without a
  /// single annotated step: building it would replace working 2.x tests with
  /// failing ones. A class with annotations builds, contract or not.
  bool _isUnmigrated2x(FeatureFiles files) {
    if (!File(files.contractPath).existsSync() || !File(files.stepsPath).existsSync()) return false;
    final own = _reader.read(files.stepsPath).classNamed(files.stepsClass);
    return own != null && own.steps.isEmpty;
  }

  void _warnUnmigrated2x(BuildReport report, int count) {
    if (count == 0) return;
    final features = count == 1 ? '1 feature still uses' : '$count features still use';
    final were = count == 1 ? 'was skipped; its tests were' : 'were skipped; their tests were';
    report.addWarnings([
      '$features a 2.x steps contract (.bdd_steps.dart) and $were left as they are. '
          'Run `dart run bdd_flutter migrate`, or add `steps_mode: contract` to .bdd_flutter/config.yaml '
          'to keep the 2.x behaviour.',
    ]);
  }

  /// Builds one feature; returns the definitions its steps used.
  Future<Set<StepDefinition>> _buildFeature(
    FeatureFiles files,
    BDDConfig config,
    _SharedContext shared,
    BuildReport report,
    Set<String> reported,
    BuildFileWriter write,
    UndefinedSteps undefined,
  ) async {
    final testBuilder = _testBuilder(files, config);
    if (!File(files.stepsPath).existsSync()) {
      await write(files.stepsPath, _newStepsFile(files, config, shared, testBuilder), created: true);
    }
    final stepsFile = _reader.read(files.stepsPath);
    final own = stepsFile.classNamed(files.stepsClass);
    final calls = ExpressionStepCalls(
      stepsClassName: files.stepsClass,
      own: own,
      shared: shared.mixin,
      sharedImport: SharedFiles.relativeImport(files.testPath, shared.files.stepsPath),
    );
    await write(files.testPath, testBuilder.build(files, calls));
    report.addTags(files.feature);
    _warnOnce(report, reported, [...stepsFile.problems, ...calls.problems].map((p) => '$p'));
    _reportFeature(report, files, own, calls, testBuilder, shared);
    undefined.add(files, own, calls.unresolved);
    return calls.usedDefinitions;
  }

  /// End-to-end features get their harness for every scenario; the others
  /// get `testWidgets` or `test`.
  TestFileBuilder _testBuilder(FeatureFiles files, BDDConfig config) {
    final e2e = config.e2e;
    if (e2e != null && e2e.contains(files.feature.path)) return TestFileBuilder.e2e(e2e.harness);
    return TestFileBuilder(widgetTestsByDefault: config.generateWidgetTests);
  }

  String _newStepsFile(FeatureFiles files, BDDConfig config, _SharedContext shared, TestFileBuilder testBuilder) {
    return _stepsFileBuilder.build(
      files,
      needsTester: testBuilder.needsTester(files.feature),
      harness: testBuilder.harness,
      sharedMixin: shared.mixin?.name,
      sharedImport: shared.mixin == null ? null : SharedFiles.relativeImport(files.stepsPath, shared.files.stepsPath),
      mixinDeclaresTester: shared.declaresTester,
      additionalImports: config.additionalImports,
    );
  }

  void _reportFeature(
    BuildReport report,
    FeatureFiles files,
    StepsClass? own,
    ExpressionStepCalls calls,
    TestFileBuilder testBuilder,
    _SharedContext shared,
  ) {
    final featureFile = '${files.feature.fileName}.feature';
    final harness = testBuilder.harness;
    final needsTester = testBuilder.needsTester(files.feature);
    report.addWarnings([
      if (own == null) '${files.stepsPath} has no class ${files.stepsClass}; every step of $featureFile is undefined.',
      for (final step in calls.unresolved)
        if (step.reason != UnresolvedReason.undefined) '$featureFile: ${_describe(step)}',
      ...calls.warnings,
      if (needsTester && own != null && !own.declares(harness))
        '${files.stepsPath}: $featureFile has ${_kind(harness)} tests; add `${harness.fieldDeclaration}` to ${files.stepsClass}.',
      if (testBuilder.ignoresUnitTests(files.feature))
        '$featureFile is an end-to-end feature: @unitTest is ignored, every scenario uses ${harness.testFunction}.',
      ?_sharedTesterWarning(files, own, shared, harness, needsTester: needsTester),
    ]);
    _warnUnused(report, own, calls.usedDefinitions, files.stepsPath);
  }

  String _kind(TestHarness harness) => harness.isWidgetTester ? 'widget' : harness.testFunction;

  /// When [own] mixes in a shared mixin that needs a `WidgetTester tester`
  /// but stores another harness's tester, how to give the mixin its tester.
  String? _sharedTesterWarning(
    FeatureFiles files,
    StepsClass? own,
    _SharedContext shared,
    TestHarness harness, {
    required bool needsTester,
  }) {
    final mixin = shared.mixin;
    if (!needsTester || own == null || mixin == null || harness.isWidgetTester) return null;
    if (!shared.declaresTester || !own.mixins.contains(mixin.name) || own.declaresTester) return null;
    final getter = harness.widgetTesterGetter;
    return getter == null
        ? '${files.stepsPath}: ${mixin.name} needs a WidgetTester `tester`, which ${harness.testerType} does not give; '
              'set widget_tester in the e2e config.'
        : '${files.stepsPath}: ${mixin.name} needs `tester`; add `@override $getter` to ${files.stepsClass}.';
  }

  String _describe(UnresolvedStep step) {
    final text = '`${step.step.keyword} ${step.text}`';
    String where(StepDefinition d) => '${d.ownerName}.${d.methodName} (${d.location})';
    return switch (step.reason) {
      UnresolvedReason.undefined => 'undefined step $text.', // reported by UndefinedSteps
      UnresolvedReason.ambiguous => 'ambiguous step $text matches ${step.candidates.map(where).join(', ')}.',
      UnresolvedReason.missingSharedMixin =>
        'step $text is defined in ${step.candidates.first.ownerName}; mix it in with `with ${step.candidates.first.ownerName}`.',
    };
  }

  /// Warns about methods of [owner] none of whose definitions was [used]; a
  /// method with several annotations counts as used when one of them is.
  void _warnUnused(BuildReport report, StepsClass? owner, Set<StepDefinition> used, String path) {
    final usedMethods = {for (final d in used) d.methodName};
    final unused = owner?.steps.map((d) => d.methodName).where((m) => !usedMethods.contains(m)).toSet().toList() ?? [];
    if (unused.isEmpty) return;
    unused.sort();
    report.addWarnings(['$path has steps no feature uses: ${unused.join(', ')}.']);
  }

  void _warnOnce(BuildReport report, Set<String> reported, Iterable<String> messages) {
    report.addWarnings([
      for (final message in messages)
        if (reported.add(message)) message,
    ]);
  }
}

/// The shared steps mixin, if the project has one.
class _SharedContext {
  final SharedFiles files;
  final StepsClass? mixin;
  final bool declaresTester;
  final List<String> problems;

  const _SharedContext(this.files, this.mixin, {required this.declaresTester, required this.problems});

  factory _SharedContext.read(SharedFiles files, StepsFileReader reader) {
    final stepsFile = reader.read(files.stepsPath);
    final mixin = stepsFile.classNamed(files.mixinName);
    return _SharedContext(
      files,
      mixin,
      declaresTester: mixin?.declaresTester ?? false,
      problems: [for (final problem in stepsFile.problems) '$problem'],
    );
  }
}
