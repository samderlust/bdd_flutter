import 'hook_definition.dart';
import 'parameter_type_definition.dart';
import 'step_definition.dart';
import 'test_harness.dart';

/// A class or mixin in a steps file, with what it declares for `build`.
class StepsClass {
  /// The class or mixin name.
  final String name;

  /// The file that declares it.
  final String path;

  /// Whether it is a mixin (it cannot be created on its own).
  final bool isMixin;

  /// The mixins it uses in its `with` clause, e.g. `['SharedSteps']`.
  final List<String> mixins;

  /// The declared type of each typed field and getter, by name, e.g.
  /// `{'tester': 'WidgetTester'}`; tells which testers it can receive.
  final Map<String, String> memberTypes;

  /// Its step methods, one per annotation.
  final List<StepDefinition> steps;

  /// Its custom parameter types.
  final List<ParameterTypeDefinition> parameterTypes;

  /// Its scenario hooks.
  final List<HookDefinition> hooks;

  const StepsClass({
    required this.name,
    required this.path,
    this.isMixin = false,
    this.mixins = const [],
    this.memberTypes = const {},
    this.steps = const [],
    this.parameterTypes = const [],
    this.hooks = const [],
  });

  /// Whether it declares `tester` (a `WidgetTester` field or getter), which
  /// widget tests set.
  bool get declaresTester => declares(TestHarness.widget);

  /// Whether it declares the field [harness] stores its tester in.
  bool declares(TestHarness harness) => memberTypes[harness.testerField] == harness.testerType;
}
