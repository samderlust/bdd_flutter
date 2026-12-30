import '../../domain/background.dart';
import '../../domain/examples_table.dart';
import '../../domain/feature.dart';
import '../../domain/feature_files.dart';
import '../../domain/rule.dart';
import '../../domain/scenario.dart';
import '../../domain/step.dart';
import '../../domain/test_harness.dart';
import '../../domain/value_type.dart';
import '../../extensions/string_x.dart';
import '../steps/column_types.dart';
import 'generated_header.dart';
import 'scenario_settings.dart';
import 'step_calls.dart';

/// Generates `.bdd_test.dart` files: one test per scenario, and one test
/// per example row of a Scenario Outline.
///
/// Every test creates a fresh steps object, runs its set-up (hooks), the
/// Background, then the scenario's steps. How each step is called comes from
/// [StepCalls]. This file is rewritten on every build.
class TestFileBuilder {
  /// When a scenario has no `@unitTest`/`@widgetTest`, generate `testWidgets`.
  final bool widgetTestsByDefault;

  /// How non-unit tests are declared: `testWidgets` by default.
  final TestHarness harness;

  /// Whether every scenario uses [harness], ignoring `@unitTest`, as
  /// end-to-end features do.
  final bool harnessOnly;

  const TestFileBuilder({this.widgetTestsByDefault = true}) : harness = TestHarness.widget, harnessOnly = false;

  /// For end-to-end features: every scenario is a [harness] test.
  const TestFileBuilder.e2e(this.harness) : widgetTestsByDefault = true, harnessOnly = true;

  /// Builds the test file for [files]'s feature, calling steps with [calls].
  String build(FeatureFiles files, StepCalls calls) {
    final body = _body(files, calls);
    final buffer = StringBuffer(generatedHeader('${files.feature.fileName}.feature'))
      ..writeln("import '${TestHarness.flutterTestImport}';");
    final harnessImports = {
      if (needsTester(files.feature)) harness.importUri,
      ...harness.mainImports,
    }.where((uri) => uri != TestHarness.flutterTestImport).toList()..sort();
    for (final uri in harnessImports) {
      buffer.writeln("import '$uri';");
    }
    buffer
      ..writeln()
      ..writeln("import '${files.stepsFileName}';");
    for (final path in calls.imports) {
      buffer.writeln("import '$path';");
    }
    buffer
      ..writeln()
      ..write(body);
    return buffer.toString();
  }

  /// `main()`, written first because [StepCalls.imports] depends on it.
  String _body(FeatureFiles files, StepCalls calls) {
    final writer = _TestWriter(files, calls, this);
    final feature = files.feature;
    final buffer = StringBuffer()..writeln('void main() {');
    for (final statement in harness.mainSetUp) {
      buffer.writeln('  $statement');
    }
    if (harness.mainSetUp.isNotEmpty) buffer.writeln();
    buffer.writeln('  group(${nameLiteral(feature.name)}, () {');
    for (final scenario in feature.scenarios) {
      writer.writeScenario(buffer, scenario);
    }
    for (final rule in feature.rules) {
      buffer.writeln('  group(${nameLiteral('Rule: ${rule.name}')}, () {');
      for (final scenario in rule.scenarios) {
        writer.writeScenario(buffer, scenario, rule: rule);
      }
      buffer.writeln('  });');
    }
    buffer
      ..writeln('  });')
      ..writeln('}');
    return buffer.toString();
  }

  /// Whether any scenario of [feature] becomes a [harness] test, so the
  /// steps class needs the harness's tester field.
  bool needsTester(Feature feature) => _scenarios(feature).any((s) => !isUnitTest(feature, s.rule, s.scenario));

  /// Whether [feature] asks for unit tests that [harnessOnly] turns into
  /// [harness] tests.
  bool ignoresUnitTests(Feature feature) {
    if (!harnessOnly) return false;
    return _scenarios(feature).any((s) => ScenarioSettings.of(feature, s.rule, s.scenario).isUnitTest);
  }

  /// Whether [scenario] becomes a `test()` instead of a [harness] test.
  bool isUnitTest(Feature feature, Rule? rule, Scenario scenario) {
    if (harnessOnly) return false;
    return ScenarioSettings.of(feature, rule, scenario, widgetTestsByDefault: widgetTestsByDefault).isUnitTest;
  }

  /// The Dart literal for the test or group called [name].
  ///
  /// End-to-end names lose their `#`: Android identifies a test as
  /// `class#method`, so Gradle cuts the name there, merges the rows of an
  /// outline into one test and reports success when one of them fails.
  String nameLiteral(String name) => (harnessOnly ? name.replaceAll('#', '') : name).toDartStringLiteral;

  Iterable<({Rule? rule, Scenario scenario})> _scenarios(Feature feature) => [
    for (final s in feature.scenarios) (rule: null, scenario: s),
    for (final r in feature.rules)
      for (final s in r.scenarios) (rule: r, scenario: s),
  ];
}

/// Writes the tests of one feature.
class _TestWriter {
  final FeatureFiles files;
  final StepCalls calls;
  final TestFileBuilder builder;

  _TestWriter(this.files, this.calls, this.builder);

  void writeScenario(StringBuffer buffer, Scenario scenario, {Rule? rule}) {
    final settings = ScenarioSettings.of(files.feature, rule, scenario);
    final unitTest = builder.isUnitTest(files.feature, rule, scenario);
    if (!scenario.isOutline) {
      _writeTest(buffer, scenario.name, unitTest, settings.tagsFor(), settings.skip, () {
        _writeSteps(buffer, scenario, rule, const {}, const {});
      });
      return;
    }
    final columns = columnTypes(scenario.examples);
    buffer.writeln('  group(${builder.nameLiteral(scenario.name)}, () {');
    for (final table in scenario.examples) {
      for (var i = 0; i < table.rows.length; i++) {
        final row = table.rows[i];
        _writeTest(buffer, _rowName(table, i), unitTest, settings.tagsFor(table), settings.skipFor(table), () {
          _writeSteps(buffer, scenario, rule, row, columns);
        });
      }
    }
    buffer.writeln('  });');
  }

  /// `Small orders #1 (item: apple, quantity: 1)`; end-to-end tests drop the `#`.
  String _rowName(ExamplesTable table, int index) {
    final label = table.name.isEmpty ? 'Example' : table.name;
    final values = table.rows[index].entries.map((e) => '${e.key}: ${e.value}').join(', ');
    return '$label #${index + 1} ($values)';
  }

  void _writeTest(
    StringBuffer buffer,
    String name,
    bool unitTest,
    List<String> tags,
    bool skip,
    void Function() writeBody,
  ) {
    final literal = builder.nameLiteral(name);
    final harness = builder.harness;
    final field = harness.testerField;
    if (unitTest) {
      buffer
        ..writeln('  test($literal, () async {')
        ..writeln('    final steps = ${files.stepsClass}();');
    } else {
      buffer
        ..writeln('  ${harness.testFunction}($literal, ($field) async {')
        ..writeln('    final steps = ${files.stepsClass}()..$field = $field;');
    }
    for (final statement in calls.setUpStatements) {
      buffer.writeln('    $statement');
    }
    writeBody();
    buffer.writeln('  }${_options(tags, skip)});');
  }

  String _options(List<String> tags, bool skip) {
    final options = [
      if (tags.isNotEmpty) 'tags: [${tags.map((t) => t.toDartStringLiteral).join(', ')}]',
      if (skip) 'skip: true',
    ];
    return options.isEmpty ? '' : ', ${options.join(', ')}';
  }

  void _writeSteps(
    StringBuffer buffer,
    Scenario scenario,
    Rule? rule,
    Map<String, String> row,
    Map<String, ValueType> columns,
  ) {
    _writeBackground(buffer, files.feature.background, 'Background');
    _writeBackground(buffer, rule?.background, 'Rule background');
    if (files.feature.background != null || rule?.background != null) {
      buffer.writeln('    // Scenario');
    }
    for (final step in scenario.steps) {
      _writeStep(buffer, step, row: row, columns: columns);
    }
  }

  void _writeBackground(StringBuffer buffer, Background? background, String label) {
    if (background == null) return;
    final description = background.description.isEmpty ? '' : ': ${background.description}';
    buffer.writeln('    // $label$description');
    for (final step in background.steps) {
      _writeStep(buffer, step);
    }
  }

  void _writeStep(
    StringBuffer buffer,
    Step step, {
    Map<String, String> row = const {},
    Map<String, ValueType> columns = const {},
  }) {
    buffer
      ..writeln('    // ${step.message}')
      ..writeln('    ${calls.statementFor(step, row: row, columns: columns)}');
  }
}
