# example

Example project for bdd_flutter.

- `test/` holds unit and widget tests: each `.feature` file sits next to its `_steps.dart` and the generated `.bdd_test.dart`. `test/login` tests the login screen with a mock repository.
- `integration_test/` holds end-to-end tests, set up in `.bdd_flutter/config.yaml` with `e2e: preset: integration_test`. `integration_test/login_journey` starts the real app (`lib/main.dart`) and logs in with the real repository. For Patrol, see `../example_patrol`.

```bash
dart run bdd_flutter build           # regenerate tests for both directories
flutter test                         # unit and widget tests
flutter test integration_test -d <device>   # end-to-end tests on a device or simulator
```
