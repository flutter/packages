// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';

/// Flutter code sample for [CupertinoNavigationBar.trailing].

class NavBarTrailingButtonExample extends StatelessWidget {
  const NavBarTrailingButtonExample({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Title'),
        trailing: _buildTrailing(),
      ),
      child: const SizedBox.expand(),
    );
  }

  Widget _buildTrailing() {
    return
    // #region body
    CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () {},
      child: const Icon(CupertinoIcons.add),
    )
    // #endregion body
    ;
  }
}
