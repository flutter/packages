Redirection changes the location to a new one based on application state. For
example, redirection can be used to display a sign-in screen if the user is not
logged in.

A redirect is a callback of the type
[GoRouterRedirect](https://pub.dev/documentation/go_router/latest/go_router/GoRouterRedirect.html).
To change incoming location based on some application state, add a callback to
either the GoRouter or GoRoute constructor:


```dart
redirect: (BuildContext context, GoRouterState state) {
  if (!AuthState.of(context).isSignedIn) {
    return '/signin';
  } else {
    return null;
  }   
},
```

To display the intended route without redirecting, return `null` or the original
route path.

## Top-level vs route-level redirection
There are two types of redirection:

- Top-level redirection: Defined on the `GoRouter` constructor. Called before
  any navigation event.
- Route-level redirection: Defined on the `GoRoute`
  constructor. Called when a navigation event is about to display the route.

## Re-running redirects when app state changes
Redirects run whenever a navigation happens. If the state a redirect depends on
changes while the user stays on the same screen (for example, the user signs
out), pass that state to `GoRouter` as a `refreshListenable`:

```dart
class AuthState extends ChangeNotifier {
  bool _isSignedIn = false;
  bool get isSignedIn => _isSignedIn;

  void signIn() {
    _isSignedIn = true;
    notifyListeners();
  }

  void signOut() {
    _isSignedIn = false;
    notifyListeners();
  }
}

final AuthState authState = AuthState();

final GoRouter router = GoRouter(
  refreshListenable: authState,
  redirect: (BuildContext context, GoRouterState state) {
    final bool signingIn = state.matchedLocation == '/signin';
    if (!authState.isSignedIn) {
      return signingIn ? null : '/signin';
    }
    return signingIn ? '/' : null;
  },
  routes: <RouteBase>[
    // ...
  ],
);
```

Each time the `Listenable` notifies its listeners, GoRouter processes the
current location again, as if the app had navigated to it. `onEnter` runs
first. If it allows the navigation, the top-level `redirect` and the
route-level `redirect` callbacks run next (on any route that has one, including
`ShellRoute` and `StatefulShellRoute`), and the app moves to wherever they now
point. If `onEnter` returns `Block`, none of the redirects run. In the example above, calling
`authState.signOut()` sends the user to `/signin`, and calling
`authState.signIn()` on the sign-in screen sends them to `/`.

Things to keep in mind:

- Any `Listenable` works, such as a `ChangeNotifier`, a `ValueNotifier`, or
  several combined with `Listenable.merge`.
- To refresh from a `Stream`, wrap it in a `ChangeNotifier` that calls
  `notifyListeners()` for each event.
- GoRouter only adds and removes its own listener. It does not dispose the
  `Listenable`, so dispose it yourself if needed.
- If nothing redirects and the declarative route configuration is unchanged,
  the user stays where they are and GoRouter skips the update. Pages can still
  rebuild in some cases, for example when routes were pushed imperatively on
  top (the refresh is evaluated against the underlying declarative location),
  or when an `extra` that is not JSON-serializable was passed without an
  `extraCodec`.
- Calling `GoRouter.refresh()` triggers the same re-evaluation manually.

See the [redirection example](https://github.com/flutter/packages/blob/main/packages/go_router/example/lib/redirection.dart)
for a complete app.

## Named routes
You can also redirect using [Named routes].

## Considerations
- You can specify a `redirectLimit` to configure the maximum number of redirects
  that are expected to occur in your app. By default, this value is set to 5.
  GoRouter will display the error screen if this redirect limit is exceeded (See
  the [Error handling][] topic for more information on the error screen.)

[Named routes]: https://pub.dev/documentation/go_router/latest/topics/Named%20routes-topic.html
[Error handling]: https://pub.dev/documentation/go_router/topics/Error%20handling-topic.html
