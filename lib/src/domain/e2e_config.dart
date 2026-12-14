import 'test_harness.dart';

/// End-to-end tests: features in [dir] are generated with [harness]
/// instead of `testWidgets`/`test`, e.g. as Patrol tests.
///
/// Every scenario of such a feature uses [harness]; `@unitTest` and
/// `@widgetTest` are ignored there.
class E2EConfig {
  /// Directory to scan for end-to-end `.feature` files, e.g. `patrol_test/`.
  final String dir;

  /// How each end-to-end test is declared.
  final TestHarness harness;

  const E2EConfig({required this.dir, required this.harness});

  /// Known setups by name, for the config's `e2e: preset:`; `dir` and the
  /// harness keys given next to a preset override it.
  static const Map<String, E2EConfig> presets = {
    'patrol': E2EConfig(dir: 'patrol_test/', harness: TestHarness.patrol),
    'integration_test': E2EConfig(dir: 'integration_test/', harness: TestHarness.integrationTest),
  };

  String get _directory => _normalize(dir).replaceFirst(RegExp(r'/+$'), '');

  /// Whether the feature at [path] lies in [dir].
  bool contains(String path) => _normalize(path).startsWith('$_directory/');

  static String _normalize(String path) => path.replaceAll(r'\', '/').replaceFirst(RegExp(r'^\./'), '');
}
