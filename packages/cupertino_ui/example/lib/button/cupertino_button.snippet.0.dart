// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';

/// Flutter code sample for [CupertinoButton.padding].

class CupertinoButtonPaddingExample extends StatelessWidget {
  const CupertinoButtonPaddingExample({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: _buildNavigationBar(),
      child: const SizedBox.expand(),
    );
  }

  CupertinoNavigationBar _buildNavigationBar() {
    return
    // #region body
    CupertinoNavigationBar(
      leading: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () {},
        child: const Text('Cancel'),
      ),
      middle: const Text('Title'),
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () {},
        child: const Icon(CupertinoIcons.add),
      ),
    )
    // #endregion body
    ;
  }
}
