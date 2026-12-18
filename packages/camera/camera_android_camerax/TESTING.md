# Testing Best Practices

This document outlines testing rules and best practices for the `camera_android_camerax` package. All contributors MUST follow these guidelines to prevent CI flakiness and maintain code quality.

## Choosing a Test Type

Pick the test type based on what the test needs to observe:

| What the change affects | Test type | Location |
| --- | --- | --- |
| Dart logic that can be exercised with mocks or fakes (e.g., state handling, argument mapping, error translation, which CameraX calls are made and in what order) | Dart unit test | `test/` |
| Logic in hand-written Java or Kotlin | Native unit test | `android/src/test/` |
| Behavior that depends on the real CameraX stack (e.g., binding use cases, recorded video, image stream frames, preview, lifecycle) | Integration test | `example/integration_test/` |
| Behavior that depends on specific hardware (e.g., flash/torch output, real lens characteristics, OEM quirks) | Unit tests for the plugin's logic, plus verification on a physical device | See [run-on-emulator](.agents/skills/run-on-emulator/SKILL.md), section 1, for what an emulator cannot verify |

- **Integration Tests Must Need a Device**: An integration test MUST assert something that can only be observed by running on a device, such as the contents or duration of a recorded file, frames received from an image stream, or an error reported by CameraX. If a test only checks values that the plugin itself stores or sets in Dart (e.g., a field on `AndroidCameraCameraX`), write a Dart unit test instead.
- **Native Unit Tests**: When modifying `.java` or `.kt` files in `android/src/main/` (excluding Pigeon generated files like `.g.java` or `.g.kt`) with logic changes, you MUST add or update corresponding native unit test files in `android/src/test/`.
- **Regression Tests**: A bug fix MUST include a test that fails without the fix. Confirm this by running the new test against the code before the fix.
- **Running Integration Tests**: CI runs the integration tests on a single physical device in Firebase Test Lab, not on an emulator. Run them locally on an emulator with [run-on-emulator](.agents/skills/run-on-emulator/SKILL.md) before pushing.

## General Guidelines

- **No Magic Numbers in Assertions**: Avoid unexplained numeric literals in `expect()` (e.g., `equals(5.0)`). Use variables derived from test inputs (e.g., `final expectedOffset = index * stepSize;`) or add a brief comment explaining the calculation.
- **Reuse Test Helpers**: Before adding a helper (e.g., a function that creates and configures mocks), look for an existing one in the test file that does the same thing. If you add a new helper, design it so that the existing tests with the same setup can use it too, and switch them over in the same change when that is a small, mechanical edit. Otherwise, explain in the pull request description why they were not switched over.
- **Cross-Platform Paths**: When asserting on local file system paths or CLI arguments representing them in tests, always construct them using `package:path` (`p.join` / `p.joinAll`) rather than hardcoded `/` to avoid false failures on Windows CI bots. Note that Flutter asset paths, package URIs, and URLs must still use hardcoded `/` on all platforms.

## Integration Tests

- **Video Recording Delay**: You MUST add a delay of at least 4 seconds (e.g., `await Future<void>.delayed(const Duration(seconds: 4));`) before stopping a video recording. 
  - *Why*: Both physical Android devices and emulators require time for the CameraX encoder to initialize and capture actual video frames. Stopping immediately will result in an empty or corrupted file, causing CI flakes.
  - *Example*: See the `video recording state is cleared after camera is disposed` test in [`example/integration_test/integration_test.dart`](example/integration_test/integration_test.dart).
- **Video Duration Assertions**: A recorded file's duration includes its audio track, so it does not prove that video frames kept arriving. When asserting that video recording kept going (e.g., by checking duration), record with audio disabled (`enableAudio: false`).
