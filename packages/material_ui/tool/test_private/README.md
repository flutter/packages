# Private Test Runner

These are tests of private interfaces that can't easily happen in the regular
`material_ui` tests due to problems with test and implementation
interdependence.

This gets around the problem of parts existing in more than one library by
making a copy of the code under test.

The test script `tool/run_tests.dart` (invoked in CI by
`flutter_plugin_tools.dart custom-test`) tests private interfaces by copying the
code under test into a temporary workspace. The test is then free to make the
copied `material_ui` source into a "part" of its own library by declaring a
library and using the `part` directive with a relative path to include the
parts. This way the test and the private interface are part of the same library,
and the private interface can be accessed by the test.

The tests are run from `packages/material_ui` like so:

```sh
dart run tool/run_tests.dart
```

One limitation is that the copied private API needs to be separable enough to be
copied, so it needs to be in its own separate files.

To add a private test, add a manifest file of the form (assuming
"my_private_test" is the name of the test) to this directory:

```json
{
  "tests": [
    {
      "source": "my_private_test.dart.tmpl",
      "destination": "lib/src/my_library.dart"
    }
  ],
  "deps": [
    "lib/src/my_library/my_private_implementation.dart"
  ]
}
```

It will copy the files in `deps` relative to `packages/material_ui` into the
same relative path structure in the test temporary directory tree, and copy each
test template to its `destination` path in the test temporary directory tree so
relative `part of` directives resolve to it.

Each test gets its own temporary directory tree under a generated temporary
directory in the system temp dir that is removed at the end of the run, or under
the path given to `--temp-dir` on the command line. If a temporary directory is
given explicitly, it will not be deleted at the end of the run.
