// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// #region body
import 'package:material_ui/material_ui.dart';

/// Flutter code sample for [SliverAppBar] with a [FlexibleSpaceBar] and a
/// [TabBar].

void main() => runApp(const SliverAppBarTabBarApp());

class SliverAppBarTabBarApp extends StatelessWidget {
  const SliverAppBarTabBarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: SliverAppBarTabBarExample());
  }
}

class SliverAppBarTabBarExample extends StatelessWidget {
  const SliverAppBarTabBarExample({super.key});

  static const List<String> tabs = <String>['Flights', 'Hotels', 'Cars'];

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final tabBar = TabBar(
      tabs: <Widget>[for (final String name in tabs) Tab(text: name)],
    );

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
            return <Widget>[
              // Tells the scroll views in the TabBarView how much of their
              // content is covered by the pinned app bar, so that it is not
              // hidden underneath it. See NestedScrollView for details.
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                  context,
                ),
                sliver: SliverAppBar(
                  pinned: true,
                  expandedHeight: 200.0,
                  forceElevated: innerBoxIsScrolled,
                  // The flexible space is stacked behind both the toolbar and
                  // the bottom widget, so its background also fills the area
                  // behind the tab bar.
                  flexibleSpace: FlexibleSpaceBar(
                    // The title is positioned relative to the bottom of the
                    // flexible space. Include the height of the tab bar in the
                    // bottom padding so that the title stays above the tabs
                    // instead of overlapping them.
                    titlePadding: EdgeInsetsDirectional.only(
                      start: 16.0,
                      end: 16.0,
                      bottom: 16.0 + tabBar.preferredSize.height,
                    ),
                    title: const Text('Travel'),
                    background: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            colorScheme.primaryContainer,
                            colorScheme.surface,
                          ],
                        ),
                      ),
                    ),
                  ),
                  bottom: tabBar,
                ),
              ),
            ];
          },
          body: ScrollConfiguration(
            // The scroll views of the tabs share the NestedScrollView's inner
            // ScrollController, which has more than one ScrollPosition attached
            // while switching between tabs. The default scrollbars on desktop
            // platforms can only be attached to a single ScrollPosition, so
            // they are disabled for the tab views.
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: TabBarView(
              children: <Widget>[
                for (final String name in tabs)
                  // The Builder provides a BuildContext below the
                  // NestedScrollView, which is needed to look up the handle
                  // that was passed to the SliverOverlapAbsorber.
                  Builder(
                    builder: (BuildContext context) {
                      return CustomScrollView(
                        // Keeps the scroll position of each tab when switching
                        // between tabs.
                        key: PageStorageKey<String>(name),
                        slivers: <Widget>[
                          SliverOverlapInjector(
                            handle:
                                NestedScrollView.sliverOverlapAbsorberHandleFor(
                                  context,
                                ),
                          ),
                          SliverList.builder(
                            itemCount: 30,
                            itemBuilder: (BuildContext context, int index) {
                              return ListTile(title: Text('$name item $index'));
                            },
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
// #endregion body
