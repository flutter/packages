Flutter apps can use the hash fragment or URL path for navigation. To learn more
about how to configure your app, visit the [URL strategy on the
web](https://docs.flutter.dev/development/ui/navigation/url-strategies) page on
flutter.dev.

## Browser URL after imperative navigation
By default, the browser URL bar reflects the declarative routes on the stack
(the ones set by `go`) and ignores imperative routes added on top of them with
`push`, `pushReplacement`, or `replace`. For example, if the app is at `/books`
and calls `context.push('/authors/123')`, the author screen is shown but the
URL bar still shows `/books`.

The URL can still change after an imperative call when declarative routes are
removed from the stack. `pushReplacement` and `replace` remove the top match
before adding the new route: calling `pushReplacement('/authors/123')` from
`/books` leaves no declarative route underneath, so the URL bar shows
`/authors/123`. On a nested declarative route such as `/books/1`, the child
route is removed, so the URL bar shows `/books`. Popping a declarative sub-route
also updates the URL.

This default is intentional. An imperative route is stacked on top of the
current routes, so its own URL is not always a complete deep link. If the URL
bar showed the pushed route's path, reloading the page or sharing that URL
would rebuild the app only from that path, and the screens underneath the
pushed route would be lost. With the default, a reload keeps the screens
underneath (`/books` in the example above) and only the pushed screen is
dropped.

If the URL should always match the screen the user sees, prefer `context.go()`
with nested routes, so that the location describes the whole stack:

```dart
GoRoute(
  path: '/books',
  builder: (BuildContext context, GoRouterState state) => const BooksScreen(),
  routes: <RouteBase>[
    GoRoute(
      path: 'authors/:id',
      builder: (BuildContext context, GoRouterState state) =>
          AuthorScreen(id: state.pathParameters['id']!),
    ),
  ],
)
```

```dart
// Shows the author screen on top of the books screen, and the URL bar
// shows /books/authors/123.
context.go('/books/authors/123');
```

When the routes are unrelated (for example, going from `/books/abc` to
`/authors/123`) and you do not need an in-app back button, calling
`context.go('/authors/123')` directly also updates the URL and adds a browser
history entry, so the browser back button returns to the previous screen.

If you still want the URL to follow imperative navigation, set
`GoRouter.optionURLReflectsImperativeAPIs` to `true` before creating your
`GoRouter`:

```dart
void main() {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  runApp(const MyApp());
}
```

With this option, the reported location is that of the top-most imperative
route, whether it was added with `push`, `pushReplacement`, or `replace`. The
option is not limited to the web: it changes the location GoRouter reports on
every platform, which also affects how relative navigation such as
`context.go('./details')` resolves. For example, after pushing `/authors/123`
from `/books`, `go('./details')` goes to `/books/details` when the option is
off and to `/authors/123/details` when it is on. It is off by default for the
reasons above.
