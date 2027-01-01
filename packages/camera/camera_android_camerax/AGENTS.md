# Agent Guide for camera_android_camerax

## Core Workflows

- **Check Environment**: Run [check-readiness](.agents/skills/check-readiness/SKILL.md)
  when starting a new task or if you suspect environment issues.
- **Regenerate Code**:
  - Pigeon (`dart run pigeon --input pigeons/camerax_library.dart`): Run after
    modifying `pigeons/camerax_library.dart`.
  - Mocks (`dart run build_runner build -d`): Run after modifying mocked
    classes or adding new mocks. (see [dart-generate-test-mocks](.agents/skills/dart-generate-test-mocks/SKILL.md))
- **Verify Tests**: All tests must pass before landing. Add or update tests for
  any new logic.
  - **Dart Unit Tests**: See [dart-add-unit-test](.agents/skills/dart-add-unit-test/SKILL.md).
  - **Native Unit Tests**: Run `dart run ../../../script/tool/bin/flutter_plugin_tools.dart native-test --android --packages camera_android_camerax --no-integration`.
  - **Integration Tests**: See [flutter-add-integration-test](.agents/skills/flutter-add-integration-test/SKILL.md)
    to write them, but do not add the Flutter Driver extension: this package
    runs them with `flutter test`, not `flutter drive`. Run them with
    [run-on-emulator](.agents/skills/run-on-emulator/SKILL.md). On a physical
    device, install the example app with permissions granted first (as in
    run-on-emulator 3a, step 1), or the camera permission dialog blocks the
    tests.
- **Verification**: Prefer automated tests over manual checks: a Dart unit test
  for logic that can be faked, otherwise an integration test in
  `example/integration_test` run on an emulator with
  [run-on-emulator](.agents/skills/run-on-emulator/SKILL.md). For each
  behavior to verify:
  - If it needs physical hardware (e.g., flash/torch, real lens
    characteristics, OEM quirks) or is a subtle visual property that neither a
    test nor a screenshot can show (e.g., mirroring), assign it to the user and
    state why.
  - Otherwise, verify it yourself with run-on-emulator. Write implementation
    plans (e.g., with `/plan`) this way, and carry out plan steps this way,
    even ones labeled "Manual Verification". For visual changes, include
    screenshots in your report as evidence.
  - If you are not sure whether the emulator can reproduce a bug, do not
    assign it to the user up front. Plan to reproduce it on the emulator first,
    and assign it to the user only if that fails.
- **Run Pre-Push Checks**: Run [pre-push-skill](.agents/skills/pre-push-skill/SKILL.md)
  before pushing to prevent CI failures and code review blocks.

## Agent Guidelines

- Use [receiving-code-review](.agents/skills/receiving-code-review/SKILL.md)
  to technically verify review feedback before blindly implementing suggestions,
  especially if feedback seems technically questionable.
- Use `/grill-me` or `/plan` for complex features before writing code.
- Maintain high test coverage using [dart-add-unit-test](.agents/skills/dart-add-unit-test/SKILL.md)
  and [dart-collect-coverage](.agents/skills/dart-collect-coverage/SKILL.md).
- Avoid duplicating constant strings; reuse existing ones from adjacent code.
- **Android tooling**: Ask the user before installing or updating the Android
  CLI, SDK packages, or system images, and before creating or editing AVDs,
  whichever skill suggests it. These change the user's machine and can
  download gigabytes.
- **Testing Guidelines**: You MUST read and follow all rules in [TESTING.md](TESTING.md) BEFORE writing or modifying any tests. This is CRITICAL for preventing CI flakiness.
- **Native Unit Tests**: When modifying `.java` or `.kt` files in `android/src/main/` (excluding Pigeon generated files like `.g.java` or `.g.kt`) with logic changes, you MUST add or update corresponding native unit test files in `android/src/test/`.
- **CRITICAL**: When spawning subagents, NEVER provide absolute file paths in prompts. ALWAYS use relative paths. Passing absolute paths breaks `Workspace: branch` isolation and causes state bleed into the active workspace.
- **Repository Guidelines**: Adhere to all repository-wide principles in the root [AGENTS.md](../../../AGENTS.md).
- **Validation**: Never run `.ci/scripts/*` or `script/tool_runner.sh` globally to validate local changes. They are slow and modify the entire repository. Always use targeted skills (like `dart-run-static-analysis` or `pre-push-skill`) to run the repo tool scoped to this package.
- **Presubmit Sweep Fixes**: When monitoring PR presubmit checks on Cocoon/LUCI, wait until all builder targets have finished running before pushing. Reproduce and fix all failures locally, then push in one consolidated commit.
- **Cross-Platform Paths in Tests**: When asserting on local file system paths or CLI arguments representing them in tests, always construct them using `package:path` (`p.join` / `p.joinAll`) rather than hardcoded `/` to avoid false failures on Windows CI bots. Note that Flutter asset paths, package URIs, and URLs must still use hardcoded `/` on all platforms.
