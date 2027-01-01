import 'normalize_path.dart';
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

  /// Whether [path] lies in [dir].
  bool contains(String path) {
    final directory = normalizePath(dir);
    return directory.isEmpty || normalizePath(path).startsWith('$directory/');
  }

  /// Whether every feature in [testDir] would be an end-to-end test, because
  /// [dir] is that directory or a parent of it.
  bool covers(String testDir) => normalizePath(testDir) == normalizePath(dir) || contains(testDir);
}
