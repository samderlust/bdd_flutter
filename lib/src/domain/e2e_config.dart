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

  /// The key in [presets] this setup started from, or `null` for a harness
  /// described key by key.
  final String? preset;

  const E2EConfig({required this.dir, required this.harness, this.preset});

  static const String patrolPreset = 'patrol';
  static const String integrationTestPreset = 'integration_test';

  /// Known setups by name, for the config's `e2e: preset:`; `dir` and the
  /// harness keys given next to a preset override it.
  static const Map<String, E2EConfig> presets = {
    patrolPreset: E2EConfig(dir: 'patrol_test/', harness: TestHarness.patrol, preset: patrolPreset),
    integrationTestPreset: E2EConfig(
      dir: 'integration_test/',
      harness: TestHarness.integrationTest,
      preset: integrationTestPreset,
    ),
  };

  /// Whether [path] lies in [dir].
  bool contains(String path) {
    final directory = normalizePath(dir);
    return directory.isEmpty || normalizePath(path).startsWith('$directory/');
  }

  /// Whether [other] and this setup would both claim some feature.
  bool overlaps(E2EConfig other) => covers(other.dir) || other.covers(dir);

  /// Whether every feature in [testDir] would be an end-to-end test, because
  /// [dir] is that directory or a parent of it.
  bool covers(String testDir) => normalizePath(testDir) == normalizePath(dir) || contains(testDir);
}
