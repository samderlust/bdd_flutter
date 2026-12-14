import '../../domain/feature.dart';
import '../../domain/feature_files.dart';
import '../../domain/test_harness.dart';
import '../migration/steps_source_rewriter.dart';

/// Generates a new `_steps.dart` file for `steps_mode: expressions`: the
/// steps class with no steps yet, ready for `@Given`/`@When`/`@Then` methods. It is created
/// once, when the feature has no steps file, and never touched again.
class ExpressionStepsFileBuilder {
  const ExpressionStepsFileBuilder();

  /// The steps file for [files]'s feature.
  ///
  /// [sharedMixin] and [sharedImport] make the class mix in the shared
  /// steps; [needsTester] adds the field [harness] sets (`tester` for
  /// widget tests). When [mixinDeclaresTester], that field overrides the
  /// mixin's `tester`, or, for another harness, a getter gives the mixin its
  /// `WidgetTester` from the harness's tester.
  String build(
    FeatureFiles files, {
    required bool needsTester,
    String? sharedMixin,
    String? sharedImport,
    bool mixinDeclaresTester = false,
    TestHarness harness = TestHarness.widget,
    List<String> additionalImports = const [],
  }) {
    final getter = needsTester && mixinDeclaresTester ? harness.widgetTesterGetter : null;
    final buffer = StringBuffer("import 'package:bdd_flutter/bdd_flutter.dart';\n");
    final testerImports = {
      if (getter != null) TestHarness.flutterTestImport,
      if (needsTester) harness.importUri,
    }.toList()..sort();
    for (final uri in testerImports) {
      buffer.writeln("import '$uri';");
    }
    for (final path in additionalImports) {
      final hidden = StepsSourceRewriter.clashingNames[path];
      buffer.writeln("import '$path'${hidden == null ? '' : ' hide ${hidden.join(', ')}'};");
    }
    if (sharedImport != null) buffer.writeln("\nimport '$sharedImport';");
    buffer
      ..writeln('\n/// The steps of the feature "${files.feature.name}".')
      ..writeln('///')
      ..writeln('/// Write one method per step, annotated with `@Given`, `@When`, `@Then` or')
      ..writeln('/// `@StepDefinition` and a Cucumber Expression, e.g.')
      ..writeln("/// `@When('I add {int} {string}')`. `build` matches every step of")
      ..writeln('/// ${files.feature.fileName}.feature against them.')
      ..writeln('class ${files.stepsClass}${sharedMixin == null ? '' : ' with $sharedMixin'} {');
    if (needsTester) {
      final overrides = mixinDeclaresTester && harness.isWidgetTester;
      buffer.writeln('  ${overrides ? '@override\n  ' : ''}${harness.fieldDeclaration}');
    }
    if (getter != null) buffer.writeln('\n  @override\n  $getter');
    buffer.writeln('}');
    return buffer.toString();
  }
}
