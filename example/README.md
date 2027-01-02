# example

Example project for bdd_flutter, with every kind of test it generates:

- `test/` holds unit and widget tests: each `.feature` file sits next to its `_steps.dart` and the generated `.bdd_test.dart`. `test/login` tests the login screen with a mock repository.
- `integration_test/` holds end-to-end tests for Flutter's `integration_test`. `integration_test/login_journey` starts the real app (`lib/main.dart`) and logs in with the real repository.
- `patrol_test/` holds end-to-end tests for [Patrol](https://pub.dev/packages/patrol), which can also leave the app. `patrol_test/login_session` goes to the home screen and back.

`.bdd_flutter/config.yaml` turns on the last two with a list under `e2e`.

```bash
dart run bdd_flutter build                          # regenerate the tests of all three directories
flutter test                                        # unit and widget tests
flutter test integration_test -d <device>           # integration_test, on a device or simulator
dart run patrol_cli:main test -d <android-device>   # Patrol, on an Android device or emulator
```

`patrol_cli` is a dev dependency here, so its version is fixed with the project's. With a global install (`dart pub global activate patrol_cli`), the command is `patrol test -d <android-device>`.

Patrol needs native setup, done here for Android only: see [`android/app/build.gradle.kts`](https://github.com/samderlust/bdd_flutter/blob/v3.1.0-dev.1/example/android/app/build.gradle.kts) and [`android/app/src/androidTest`](https://github.com/samderlust/bdd_flutter/tree/v3.1.0-dev.1/example/android/app/src/androidTest). For iOS, see [Patrol's docs](https://patrol.leancode.co).
