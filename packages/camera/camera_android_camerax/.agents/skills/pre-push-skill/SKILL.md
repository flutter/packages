---
name: "pre-push-skill"
description: "Executes the required pre-push steps for the flutter/packages repository. Call this tool immediately whenever the user asks to push, asks if the user/you are ready to push, or wants to validate their local changes are ready to become a pull request."
metadata:
  internal: true
---

# Pre-Push Skill Checks to Verify

Run all commands from the `camera_android_camerax` package root.

## Prerequisites

- `gh` (GitHub CLI) must be installed and authenticated. If not in your PATH, check common locations like `/opt/homebrew/bin/gh` on macOS or `C:\Program Files\GitHub CLI\gh.exe` on Windows.

## 1. Initial Clean Working Tree Check

The first step is ensuring that all changes are committed
and there are no tracked files with lingering non committed state.
Command to run:

```bash
git status --porcelain
```

If this command outputs anything,
then there are uncommitted git changes.
The code is not ready to push.

## 2. Check for Changed Files

You must verify that there are actually changed files to test.
Command to run:

```bash
UPSTREAM_PREPUSH=$(git remote -v | grep 'flutter/packages' | head -n 1 | awk '{print $1}')
UPSTREAM_PREPUSH=${UPSTREAM_PREPUSH:-upstream}
git fetch $UPSTREAM_PREPUSH main
git diff --name-only $UPSTREAM_PREPUSH/main...HEAD | grep '^packages/camera/camera_android_camerax'
```

If this command outputs nothing,
then no relevant files were modified in this branch.
There is no code to push for camera_android_camerax,
and you can skip all remaining validation steps and
jump to "Take Action" where you will
inform the user that this skill is for working on
the camera_android_camerax repo and not ready for
work on other packages.

## 3. Check Merge Conflicts

Ensure the current branch is up to date with the main branch
and has no merge conflicts.
You can verify this by checking if the upstream `main` branch
is an ancestor of your current `HEAD`.
Command to run:

```bash
UPSTREAM_PREPUSH=$(git remote -v | grep 'flutter/packages' | head -n 1 | awk '{print $1}')
UPSTREAM_PREPUSH=${UPSTREAM_PREPUSH:-upstream}
git fetch $UPSTREAM_PREPUSH main
git merge-base --is-ancestor $UPSTREAM_PREPUSH/main HEAD
```

If this command fails (exits with a non-zero code), the branch is behind upstream.
In this case, check if there are actual merge conflicts by simulating a merge:

```bash
git merge-tree HEAD $UPSTREAM_PREPUSH/main
```

If the `merge-tree` command fails (exits with a non-zero code), there are merge conflicts.
**STOP IMMEDIATELY.** Do not proceed to any subsequent checks and do not run `update-release-info`. Output `# NO, you are not ready to push`, inform the user that there are merge conflicts, and provide the command to reproduce the merge (`git merge $UPSTREAM_PREPUSH/main`).

If the branch is behind but there are no merge conflicts, you may proceed with the remaining checks. However, you must warn the user that they are behind and should pull/merge `$UPSTREAM_PREPUSH/main` before pushing, and you should still avoid running `update-release-info` automatically to prevent creating potential conflicts.

## 4. Check Unit Tests Pass

Tests ensure that your changes do not break existing functionality
and that new features work as expected.
All unit tests (both Dart and native Android) must pass before code can be merged.

### Dart Unit Tests
Command to run:

```bash
dart run ../../../script/tool/bin/flutter_plugin_tools.dart \
  dart-test --packages camera_android_camerax
```

### Native Unit Tests
Command to run:

```bash
dart run ../../../script/tool/bin/flutter_plugin_tools.dart \
  native-test --android --packages camera_android_camerax --no-integration
```

If either command fails, the code is not ready to push.
The tests might have been failing prior to any changes being made,
so prompt the user to review all found errors
and fix the newly introduced failures before pushing any code.
Then, move on to the next verification step.

## 5. Check Integration Tests Pass

First, check whether this branch changes code that the integration tests run:

```bash
UPSTREAM_PREPUSH=$(git remote -v | grep 'flutter/packages' | head -n 1 | awk '{print $1}')
UPSTREAM_PREPUSH=${UPSTREAM_PREPUSH:-upstream}
git diff --name-only $UPSTREAM_PREPUSH/main...HEAD -- lib android/src/main pigeons example
```

If this command outputs nothing (e.g., only unit tests, docs, or the CHANGELOG
changed), mark this check as skipped because no code under test changed,
and move on to the next verification step.

Otherwise, run the full integration test suite in `example/integration_test`
locally by following the [run-on-emulator](../run-on-emulator/SKILL.md) skill.

- If emulator setup stops on a missing requirement
  (for example, the Android CLI or an AVD), do not work around it.
  Mark this check as skipped, warn the user with what is missing,
  and move on to the next verification step.
- If the integration tests fail or time out, the code is not ready to push.
  As with unit tests, the failures might predate these changes,
  so prompt the user to review the failing tests
  and fix any newly introduced failures before pushing.
  The resolution preset tests are expected to fail on an emulator
  (see the run-on-emulator skill): list them, but don't count them as failures.

## 6. Publish Check (Version and CHANGELOG updates)

Any pull request that changes non-test code
must increment the package version in `pubspec.yaml`
and add a corresponding entry describing the change in `CHANGELOG.md`.
Command to run:

```bash
dart run ../../../script/tool/bin/flutter_plugin_tools.dart \
  publish-check --packages camera_android_camerax
```

If this command fails, the code WAS NOT ready to push.
The required version bump and changelog entry must be made
and committed before code can be pushed.

Additionally, ensure `CHANGELOG.md` formatting follows the [CHANGELOG style guide](https://github.com/flutter/flutter/blob/master/docs/ecosystem/contributing/README.md#changelog-style).

## 7. Check License Headers

All source files in this repository must include
the standard copyright and license header.
Command to run:

```bash
dart run ../../../script/tool/bin/flutter_plugin_tools.dart license-check --packages camera_android_camerax
```

If this command fails, the code WAS NOT ready to push.
Those license errors must be fixed and committed before code is pushed.

## 8. Check for Required Documentation

Check if the modified or newly added public APIs
include Dart doc comments (`///`). If not, the code IS NOT ready to
be pushed.

## 9. Check for Added Tests

Virtually all changes require a test.
See [Test Documentation](https://github.com/flutter/flutter/blob/master/docs/ecosystem/testing/Plugin-Tests.md).
Evaluate the change against that testing rubric.

Specifically check:
- **Dart changes**: If Dart source files in `lib/` (excluding generated files, e.g., `.g.dart` files) were modified or added, verify that corresponding Dart tests in `test/` were added or updated.
- **Native Android changes**: If native Android source files (`.java`, `.kt` in `android/src/main/`, excluding Pigeon generated files like `.g.java` and `.g.kt`) were modified or added, verify that corresponding native unit tests in `android/src/test/` were added or updated.
- **Package testing rules**: Read [TESTING.md](../../../TESTING.md) and check every test added or modified on this branch against each of its rules that can be checked by reading the test, including whether the test is the right type (see its "Choosing a Test Type" section). For each violation, name the rule, the test, and its file and line. Any such violation fails this check.
  - Rules that cannot be checked by reading a test do not fail this check. For "Regression Tests": if the branch fixes a bug, name the test that covers the fixed behavior, and ask the user to confirm that it fails without the fix, unless they already said so. If no added or modified test covers the fixed behavior, this check fails. "Running Integration Tests" is covered by step 5.

Based on the rubric, if the change requires a test,
give the user a quote from the testing documentation
on what type of test is required for their changes.
Beyond the rubric, if you think the change does not meet
the documented quality bar, tell the user
that the code is ready to push only if
they approve the test coverage.

# Take Action
First, explicitly state the final verdict to the user
at the very beginning of your response using a large heading:

- If ANY step failed: Start your response with a clear
  "# NO, you are not ready to push."
  followed by a summary of what failed and what needs to be fixed.
- If ALL steps passed: Start your response with a clear
  "# YES, you are ready to push!"

Then, provide the user with a brief summary
of what you verified automatically.
For example, in the case of success, if all tests passed,
communicate:

# YES, you are ready to push!
[x] Initial Clean Working Tree
[x] Check for Changed Files
[x] Check Merge Conflicts
[x] Check Unit Tests Pass
[x] Check Integration Tests Pass
[x] Check Publish Check (Version and CHANGELOG updates)
[x] Check License Headers
[x] Check for Required Documentation
[x] Check for Added Tests

If for some reason you had to skip a check or it partially failed but you still think the code is ready to push then call out the skipped work like this:

# YES, you are ready to push!
Unit tests failing for <path to failing test> but failure appears unrelated to the work being pushed.
Integration tests skipped: the Android CLI is not installed (see https://developer.android.com/tools/agents).
Publish check failed but the PR is exempt.
[x] Initial Clean Working Tree
[x] Check for Changed Files
[x] Check Merge Conflicts
[ ] Check Unit Tests Pass
[ ] Check Integration Tests Pass
[ ] Check Publish Check (Version and CHANGELOG updates)
[x] Check License Headers
[x] Check for Required Documentation
[x] Check for Added Tests

If the code is ready to push,
provide them with the command to create the PR:

```bash
gh pr create -t "TITLE" -b "BODY"
```

where

- TITLE is the title of the PR that starts with the package name in brackets
  (for example, `[camera_android] Fix crash`
  or `[camera_android, camera_android_camerax] Fix crash`
  if both `camera_android` and `camera_android_camerax` were modified).
- BODY is the PR description that should contain a link
  to at least one issue that is being fixed. This description should
  follow the ../../../../../../.github/PULL_REQUEST_TEMPLATE.md template.
