# Plan: fix preview not resuming after pausing while recording with image streaming

**Issue:** [flutter/flutter#195832](https://github.com/flutter/flutter/issues/195832)
**Package:** `packages/camera/camera_android_camerax`. No changes to the `camera` package, native code or Pigeon.
**Code references:** upstream `main` @ `66688c0534`. Line numbers are approximate; search by name.
**Design:** always freeze. Pause and resume only toggle `Texture(freeze: ...)` and never change the bound use cases.
**Engine dependency:** [flutter/flutter#197634](https://github.com/flutter/flutter/pull/197634) makes `Texture.freeze` work on the `SurfaceTexture` backend. It fixes [#197406](https://github.com/flutter/flutter/issues/197406). Its known limitation is tracked in [#197636](https://github.com/flutter/flutter/issues/197636). As of 2026-11-30 it's an open draft.

> [!IMPORTANT]
> This fix **doesn't land until a stable Flutter release includes #197634**. On older Flutter versions, `freeze` is ignored on `SurfaceTexture` devices, so pausing wouldn't freeze the preview at all. There's no interim fix: #195832 stays open until then.

## 1. The bug
While recording with image streaming, four use cases are bound: `Preview`, `ImageCapture`, `ImageAnalysis` and `VideoCapture`. CameraX serves that combination with **stream sharing**.

Today `pausePreview` (~L952) unbinds `Preview`, and `resumePreview` (~L999) rebinds it. Rebinding in the middle of a recording moves `VideoCapture` back into stream sharing, which fails with `The provider's size(720x1280) must match the parent(1280x720)`. Pausing before recording and resuming during it fails the same way. Stopping the recording afterwards has also crashed the example app (CameraX `Recorder` `AssertionError`).

The bug reproduces on the `Pixel_9` emulator (API 36).

## 2. Why always freeze
- **Fixes the bug by construction:** the bound use cases never change on pause or resume.
- **Small:** about 25–35 library lines and one mechanism, with no transitions in the start, stop or failure paths.
- **Matches iOS:** `camera_avfoundation` keeps the capture session running and stops forwarding frames while paused (`CameraPlugin.swift` ~L307–313).
- **Limitation:** on `SurfaceTexture`, if the app keeps the camera while backgrounded with the preview paused, the preview comes back showing a newer still frame. It then stays frozen. This only affects apps that don't follow the camera README's advice to dispose the controller on `inactive`. Fixing it is engine work (#197636) and needs no plugin change.
- **Better than today in that same case (measured):** Pixel 9 API 36 emulator, `SurfaceTexture` forced, example app changed to keep the camera, pause → HOME → return:

  | | Paused frame vs. after return | After return |
  | --- | --- | --- |
  | Always freeze (local engine with #197634) | 3.46% changed: a newer frame | Normal image, still frozen |
  | Today's plugin (`Preview` unbound) | 91% changed | **Black**, still "frozen" |

- **Rejected:** "middle" (freeze only during recordings, unbind otherwise). It could ship sooner, but it's about twice the code, with two mechanisms and state transitions, and it keeps the black-preview behavior. We chose to wait instead.

## 3. Timeline
Work happens in two phases. The agent can do Phase 1 now. Phase 2 starts when a stable release includes #197634.

```mermaid
flowchart LR
  P1["Phase 1: implement and verify on a local engine or master"] --> D["Draft PR, marked blocked"]
  E["#197634 merges"] --> S["First stable release with it"]
  S --> P2["Phase 2: raise min Flutter, re-verify on stable, mark ready"]
  D --> P2
```

### Phase 1 (now)
1. Implement §4 and §5, leaving the minimum Flutter version unchanged (§4, step 8 waits for Phase 2).
2. Verify (§6) with a Flutter build that includes #197634:
   - **Before it merges:** a local engine build of the PR branch. Pass `--local-engine=android_debug_unopt_arm64 --local-engine-host=host_debug_unopt_arm64` to `flutter` commands (add `--local-engine-src-path=<engine>/src` if needed). The user has to say where the engine checkout is, and it has to be built from the PR branch.
   - **After it merges:** the `master` channel, or a local engine at master.
   - **Check that the engine fix is really in use:** the paused-preview screenshots on forced `SurfaceTexture` (§6, step 4) must be identical. If the preview keeps changing, the build doesn't include the fix.
3. Hand the user a commit on the branch and a draft PR description (§7). The user decides whether to open a draft PR now (labeled blocked, with a pointer to #197634) or keep the branch until Phase 2.

### Phase 2 (when a stable release includes #197634)
1. **Find the first stable release with the fix.** Take the merge commit of #197634 and run `git tag --contains <sha>` in flutter/flutter, looking for the earliest stable `3.x.y` tag. If it was cherry-picked into a stable hotfix, that hotfix counts too. Confirm with the user.
2. **Rebase** onto the then-current `upstream/main`, so only the fix remains.
3. **Raise the minimum:**
   - Run `dart run script/tool/bin/flutter_plugin_tools.dart update-min-sdk --flutter-min=<version> --packages camera_android_camerax`. That updates `flutter:` and the matching Dart `sdk:` together.
   - The legacy-version CI (`analyze_legacy.sh`) skips packages that require a newer Flutter, so no CI changes are needed.
4. **Release info:** run `update-release-info --version=minimal --base-branch=<upstream>/main`. Compute the version at that time rather than assuming one: upstream is at `0.7.6+2` today, but it will move.
5. **Re-run** §6 steps 2–5 on the stable SDK with no local engine, then the pre-push checks (§7).
6. **Mark the PR ready.**

## 4. Code changes: `lib/src/android_camera_camerax.dart`
1. **Pause state** (~L124): replace `bool _previewIsPaused` with a `ValueNotifier<bool>`, so the widget returned by `buildPreview` updates without the caller rebuilding it. Today, pausing affects the preview immediately. Add a `///` comment explaining why.
2. **`buildPreview`** (~L1009):
   - Wrap the existing `RotatedPreviewDelegate` in a `ValueListenableBuilder<bool>` that builds `Texture(textureId: cameraId, freeze: isPaused)`.
   - Keep `Texture` as the delegate's direct child, because `test/preview_rotation_test.dart` asserts on it.
   - Create the orientation stream once, outside the builder.
3. **`pausePreview` and `resumePreview`:** only set the notifier. No binding or unbinding. Add a comment on why: changing the bound use cases during a recording breaks stream sharing.
4. **`_bindUseCaseToLifecycle`** (~L1390): remove the `useCaseIsPausedPreview` guard, since nothing unbinds `Preview` for pausing anymore.
5. **`setDescriptionWhileRecording`** (~L963): always include `preview!` in the rebind list.
6. **`initializeCamera`** (~L502) and **`dispose`** (~L533): reset paused to `false`. Dispose the notifier in `dispose`.
7. **Docs:** in the `pausePreview` and `resumePreview` `///` comments, say that the camera keeps running while paused. Note the `SurfaceTexture` limitation and link #197636.
8. **Minimum Flutter:** Phase 2 only (§3).

## 5. Tests
Read and follow `packages/camera/camera_android_camerax/TESTING.md` first. In particular, wait at least 4 s before stopping any recording in integration tests.

### Unit tests: `test/android_camera_camerax_test.dart`
Replace the existing pause/resume tests that assert unbind/bind (search for `pausePreview`).

| # | Test | Fails before fix? |
| --- | --- | --- |
| U1 | `pausePreview` doesn't unbind anything, whether or not recording | ✅ |
| U2 | `resumePreview` doesn't call `bindToLifecycle` | ✅ |
| U3 | Pausing and resuming during a recording with image streaming doesn't change the bound use cases: no `unbind`/`unbindAll`, and no extra `bindToLifecycle` after recording starts | ✅ |
| U4 | Pausing before recording, then resuming during it, doesn't bind `Preview` | ✅ |
| U5 | `setDescriptionWhileRecording` rebinds `Preview` even when paused (update the existing test) | ✅ (the existing assertion flips) |
| U6 | `initializeCamera` resets the paused state | Regression guard |

Some binding tests from the earlier attempt (`git show 307d186f5e -- test/android_camera_camerax_test.dart`) may be reusable for U1–U5. Don't reuse that commit's snapshot logic.

### Widget tests
| # | Test |
| --- | --- |
| W1 | The widget from `buildPreview` has `Texture.freeze == true` after `pausePreview` and `false` after `resumePreview`, without rebuilding the parent |
| W2 | `buildPreview` called while paused builds a frozen `Texture` |

These don't depend on the engine fix, so they pass on any Flutter version.

### Integration tests: `example/integration_test/integration_test.dart`
Keep these to two, with no pixel-threshold or screenshot assertions. Neither depends on the engine fix: they check that recording works, not that the preview looks frozen.

| # | Test | Fails before fix? |
| --- | --- | --- |
| I1 | Record with image streaming (`ResolutionPreset.high`, audio disabled). Pause the preview, then resume: `resumePreview` doesn't throw. Wait at least 4 s, stop: valid video whose duration covers the recording. | ✅ |
| I2 | Pause the preview, start recording with image streaming, resume during the recording, wait at least 4 s, stop: no throw, valid video. | ✅ |

## 6. Verification (agent does all of this itself)
Follow the `run-on-emulator` skill. Steps 4 and 5 need a Flutter build that includes #197634 (see §3).
1. **Reproduce first:** add I1 and I2, then run them against unmodified code with 3a and `--plain-name`, granting permissions before every run. Expect the issue's error, or an app crash on stop ("did not complete"), which also counts. Clear logcat before and search it after for stream-sharing errors.
2. **Implement, then run the Dart unit and widget tests.** Confirm the "✅" tests fail without the fix and pass with it.
3. **Integration tests on both preview backends:**
   - Run I1 and I2 on the default backend (`ImageReader`).
   - Run them again with `SurfaceTexture` forced (3b.6, not committed). Logcat should have no CameraX surface errors.
4. **Example app freeze check** (3b), on both backends:
   - Pause while not recording, and again during a recording.
   - Confirm the preview freezes by comparing only the preview area of screenshots taken a few seconds apart, after first confirming the live preview changes over the same interval.
   - Resume, confirm it updates again, and stop the recording.
5. **Context-loss check** (a regression check; already measured in §2):
   - Use forced `SurfaceTexture` and a temporary local change so the example app doesn't dispose the controller on `inactive`. Don't commit it.
   - Pause, background with `KEYCODE_HOME`, then resume (3b.4).
   - Expected: a one-time jump to a newer still frame that then stays frozen. Report anything worse, like black, blank or a live preview.
6. **Full suite:** run `drive-examples`. The two resolution-preset tests are expected to fail on an emulator.

## 7. Repository standards
- **CHANGELOG** (Phase 2, via `update-release-info`):
  - "Fixes the preview failing to resume after pausing it while recording video with image streaming. The camera now keeps running while the preview is paused."
  - "Updates minimum supported SDK version to Flutter X/Dart Y." (Use the repo's standard wording.)
- **Pre-push:** run format, analyze, `dart-test`, `native-test --no-integration`, `validate`, `publish-check`, `license-check`, then the `pre-push-skill`. Run them in Phase 1, then again in Phase 2.
- **Branch:** work on `camx_195832_take3` after merging `upstream/main`. Don't commit plan files. Commit with the pre-commit hook. Don't push; the user pushes.
- **PR description:** draft it for the user, and don't post it.
  - Link #195832, #197634 and #197636.
  - Explain the always-freeze design, why it waits for stable rather than shipping an interim fix, the minimum Flutter bump, and the `SurfaceTexture` limitation.
  - In Phase 1, add a line at the top saying it's blocked on a stable release with #197634.

## 8. Follow-ups
- **#197636 (engine):** keep the frozen frame across GL context loss. That removes the only limitation, with no plugin change.
- **#195832 comment (optional):** draft one for the user explaining that the fix is waiting on #197634 reaching stable. Workaround until then: don't call `pausePreview`/`resumePreview` while recording with image streaming.
- **File separately, don't fix here:** a recording abandoned by `dispose` can finalize late, and its event lands on the next recording (found in the earlier attempt).
