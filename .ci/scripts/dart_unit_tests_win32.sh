#!/bin/bash
# Copyright 2013 The Flutter Authors
# Use of this source code is governed by a BSD-style license that can be
# found in the LICENSE file.
set -e

dart ./script/tool/bin/flutter_plugin_tools.dart dart-test \
  --exclude=script/configs/windows_unit_tests_exceptions.yaml \
  --exclude-package-test-paths=script/configs/l10n_dart_unit_test_paths.yaml \
  --packages-for-branch --log-timing $PACKAGE_SHARDING
dart ./script/tool/bin/flutter_plugin_tools.dart dart-test \
  --exclude=script/configs/windows_unit_tests_exceptions.yaml \
  --package-test-paths=script/configs/l10n_dart_unit_test_paths.yaml \
  --dart-define=intl4x.brittle_i18n_testing=true \
  --packages-for-branch --log-timing $PACKAGE_SHARDING
