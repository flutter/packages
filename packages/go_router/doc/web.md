Flutter apps can use the hash fragment or URL path for navigation. To learn more
about how to configure your app, visit the [URL strategy on the
web](https://docs.flutter.dev/development/ui/navigation/url-strategies) page on
flutter.dev.


## Browser URL after imperative navigation
By default, the browser URL bar does not change when you call `push`,
`pushReplacement`, or `replace`. It keeps showing the location of the last
`go` call. For example, if the app is at `/books` and calls
`context.push('/authors/123')`, the author screen is shown but the URL bar
still shows `/books`.

This is intentional. A pushed route is stacked on top of the current routes,
so its own URL is not always a complete deep link. If the URL bar showed the
pushed route's path, reloading the page or sharing that URL would rebuild the
app only from that path, and the screens underneath the pushed route would be
lost. With the default, a reload keeps the screens underneath (`/books` in the
example above) and only the pushed screen is dropped.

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
),

// Shows the author screen on top of the books screen, and the URL bar
// shows /books/authors/123.
context.go('/books/authors/123');
```

If you still want the URL bar to follow imperative navigation, set
`GoRouter.optionURLReflectsImperativeAPIs` to `true` before creating your
`GoRouter`:

```dart
void main() {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  runApp(const MyApp());
}
```

With this option, the URL bar shows the location of the top-most pushed
route. It only affects the web, and it is off by default for the reasons
above.
