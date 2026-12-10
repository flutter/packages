// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:material_ui/material_ui.dart';

/// Flutter code sample for [DropdownMenu.searchCallback].

class DropdownMenuExample extends StatelessWidget {
  const DropdownMenuExample({
    super.key,
    this.entries = const <DropdownMenuEntry<String>>[],
  });

  final List<DropdownMenuEntry<String>> entries;

  @override
  Widget build(BuildContext context) {
    return
    // #region body
    DropdownMenu<String>(
      searchCallback: (List<DropdownMenuEntry<String>> entries, String query) {
        if (query.isEmpty) {
          return null;
        }
        final int index = entries.indexWhere(
          (DropdownMenuEntry<String> entry) => entry.label == query,
        );

        return index != -1 ? index : null;
      },
      dropdownMenuEntries: entries,
    )
    // #endregion body
    ;
  }
}
