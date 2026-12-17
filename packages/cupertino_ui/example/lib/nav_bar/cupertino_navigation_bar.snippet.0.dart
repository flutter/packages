// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';

/// Flutter code sample for [CupertinoNavigationBar.leading].

class NavBarLeadingButtonExample extends StatelessWidget {
  const NavBarLeadingButtonExample({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        leading: _buildLeading(),
        middle: const Text('Title'),
      ),
      child: const SizedBox.expand(),
    );
  }

  Widget _buildLeading() {
    return
    // #region body
    CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () {},
      child: const Text('Cancel'),
    )
    // #endregion body
    ;
  }
}
