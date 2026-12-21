---
name: extensible-enums-federated-plugins
description: Use when designing or migrating enum-like constant types in federated plugins (*_platform_interface, platform implementations, or app-facing packages), including deciding between a closed enum and an extensible final class per RFC 4400000.
---

# Extensible Enums in Federated Plugins (RFC 4400000)

Follow this guide when deciding whether to use a Dart `enum` or an extensible `final class` in `flutter/packages`, and when migrating existing federated plugin types.

Reference: `https://github.com/flutter/rfc/pull/44` (RFC 4400000).

## When to Use `enum` vs. Extensible `final class`

- **Use a closed `enum` when:**
  - The set of values is truly fixed and universal across all platforms (e.g., `DeviceOrientation`, `CameraLensDirection`, `FlashMode`, `ExposureMode`, `FocusMode`), **or**
  - The enum is internal to a single platform package (e.g., Pigeon-generated `Platform*` enums in `messages.g.dart` / `*.g.dart`).
- **Use an extensible `final class` when:**
  - The type lives in a `*_platform_interface` (or is re-exported by the app-facing package) and individual platforms may introduce platform-specific values independently without forcing a breaking change or waiting for an upstream interface update (e.g., `ImageFormatGroup`, or candidates such as `CameraLensType`, `ImageFileFormat`, `VideoStabilizationMode`).

## Canonical Class Anatomy

```dart
import 'package:flutter/foundation.dart';

/// Represents an extensible set of constants.
@immutable
final class ExtensibleConstant {
  // Constructors must come before fields (sort_constructors_first).
  const ExtensibleConstant._(this.name);

  /// Creates a constant from an arbitrary string value.
  ///
  /// Used by platform implementations and application code to instantiate
  /// custom or platform-specific constants.
  const ExtensibleConstant.fromString(this.name);

  /// The underlying string identifier of this constant.
  final String name;

  static const ExtensibleConstant firstOption =
      ExtensibleConstant._('firstOption');
  static const ExtensibleConstant secondOption =
      ExtensibleConstant._('secondOption');

  /// Predefined constants known at compile time to this package.
  ///
  /// Does not include custom or third-party platform constants.
  static const List<ExtensibleConstant> knownValues = <ExtensibleConstant>[
    firstOption,
    secondOption,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExtensibleConstant && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'ExtensibleConstant.$name';
}
```

### Key Invariants

- **Annotate with `@immutable`** (`package:flutter/foundation.dart` or `package:meta/meta.dart`) so overriding `==` and `hashCode` satisfies `avoid_equals_and_hash_code_on_mutable_classes`.
- **Order constructors before fields** (`sort_constructors_first`).
- **Never name the discovery list `values`.** Always name it `knownValues` so callers do not assume exhaustiveness.
- **Always include a wildcard fallback** (`_ =>` or `default:`) in `switch` statements/expressions over extensible constant types.

## Platform-Specific Constants

Expose bespoke platform values in the platform implementation package using an `extension` on the core type:

```dart
extension WebImageFormats on ImageFormatGroup {
  static const ImageFormatGroup rgba8888 =
      ImageFormatGroup.fromString('rgba8888');
}
```

## Federated Plugin Migration Checklist

1. **Prep PRs (downstream compatibility first):**
   - Search all packages in the federated plugin for `.values`, `.index`, `.name()`, and `switch` statements/expressions without `_ =>` / `default:` on the target enum.
   - Replace `.values` in downstream packages/tests with explicit lists first so CI (`make-deps-path-based`) does not break when the platform interface changes.
   - If a downstream `switch` expression still sees an `enum` before the interface PR lands, either use `if`/`else if`/`else` or add `// ignore: unreachable_switch_case` above `_ =>`.
2. **Platform interface (`*_platform_interface`):**
   - Convert the `enum` to the canonical `@immutable final class` and update any internal `.name()` / `switch` callers.
   - Add unit tests covering predefined `.name`, `knownValues`, `fromString`, value equality (`==` and `hashCode` using a non-const `fromString` instance with `// ignore: prefer_const_constructors`), and `toString()`.
   - Bump `pubspec.yaml` to a major version (converting `enum` to `final class` is a breaking change) and document migration steps in `CHANGELOG.md`.
   - Justify the breaking change in the PR description with a link to RFC 4400000 (`validate` requires `--ignore-platform-interface-breaks` / maintainer override).
3. **Verify across federated packages locally:**
   - Run `make-deps-path-based --target-dependencies=<platform_interface>` via `flutter_plugin_tools.dart` and run `analyze` and `dart-test` across all packages in the plugin group.
   - Revert temporary `path:` overrides in downstream `pubspec.yaml` files before committing.
4. **Platform implementations & app-facing package (after interface publish):**
   - Update `pubspec.yaml` constraints to the newly published `*_platform_interface` major version.
   - Ensure `switch` statements handle unknown values with `_ =>` / `default:`.
   - Add platform `extension` constants and update docs, tests, and `CHANGELOG.md` as needed.

