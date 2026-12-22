// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
import 'package:collection/collection.dart';

final RegExp _parameterNameRegExp = RegExp(r':(\w+)');

/// A `:name` occurrence in a path pattern, with its optional constraint.
class _PathParameter {
  const _PathParameter({
    required this.start,
    required this.end,
    required this.name,
    required this.constraint,
  });

  /// Index of the leading `:`.
  final int start;

  /// Exclusive end of the whole occurrence, constraint included.
  final int end;

  final String name;

  /// The `(...)` regex constraint following the name, or '' when absent.
  final String constraint;
}

/// Scans [pattern] for `:name` occurrences, each optionally followed by a
/// `(...)` constraint.
List<_PathParameter> _pathParametersOf(String pattern) {
  final parameters = <_PathParameter>[];
  RegExpMatch? match = _parameterNameRegExp.firstMatch(pattern);
  while (match != null) {
    final int closingParen = _closingParenIndex(pattern, match.end);
    final int end = closingParen != -1 ? closingParen + 1 : match.end;
    final String? name = match[1];

    if (name != null) {
      parameters.add(
        _PathParameter(
          start: match.start,
          end: end,
          name: name,
          constraint: pattern.substring(match.end, end),
        ),
      );
    }
    match = _parameterNameRegExp.allMatches(pattern, end).firstOrNull;
  }
  return parameters;
}

/// The index of the `)` that closes the `(` at [start], or -1 when [start] is
/// not a `(` or the group is never closed.
///
/// Escaped characters and character classes never open or close a group, so
/// `(\()` and `([()])` are both single groups.
int _closingParenIndex(String pattern, int start) {
  if (start >= pattern.length || pattern[start] != '(') {
    return -1;
  }

  var depth = 0;
  var inCharacterClass = false;
  for (var currentIndex = start; currentIndex < pattern.length; currentIndex++) {
    final String character = pattern[currentIndex];
    if (character == r'\') {
      // The next character is a literal: skip it together with the backslash.
      currentIndex++;
      continue;
    }
    if (inCharacterClass) {
      if (character == ']') {
        inCharacterClass = false;
      }
      continue;
    }
    switch (character) {
      case '[':
        inCharacterClass = true;
      case '(':
        depth++;
      case ')':
        depth--;
        if (depth == 0) {
          return currentIndex;
        }
    }
  }

  return -1;
}

/// Extracts the path parameters from a [pattern] such as `/user/:id`.
///
/// The path parameters can be specified by prefixing them with `:`.
///
/// For example:
///
/// ```dart
/// final pattern = '/user/:id/book/:bookId';
/// final pathParameters = pathParametersFromPattern(pattern); // {'id', 'bookId'}
/// ```
Set<String> pathParametersFromPattern(String pattern) => <String>{
  for (final _PathParameter parameter in _pathParametersOf(pattern)) parameter.name,
};

/// Replaces the parameter names in a [pattern] with a placeholder, so that
/// patterns differing only in those names compare as equal.
///
/// A parameter's regex constraint is kept, since it changes which URLs the
/// pattern matches.
///
/// For example:
///
/// ```dart
/// normalizePathParameters('item/:id'); // 'item/:_'
/// normalizePathParameters(r'item/:id(\d+)'); // r'item/:_(\d+)'
/// ```
String normalizePathParameters(String pattern) =>
    _replacePathParameters(pattern, (_PathParameter parameter) => ':_${parameter.constraint}');

/// Joins route path [segments], from the root route down, into the path that
/// the innermost route matches at runtime.
///
/// Like go_router's `concatenatePaths`, a child segment that starts with `/`
/// is still nested under its parent, and a child segment made only of `/`
/// adds nothing. Segments are joined as text rather than with `p.url.join`,
/// which would drop everything before a segment that starts with `/` or that
/// looks like a URL scheme, such as `item-:id`.
///
/// For example:
///
/// ```dart
/// joinRoutePaths(['/profile', '/setting']); // '/profile/setting'
/// joinRoutePaths(['/', 'home']); // '/home'
/// joinRoutePaths(['profile', 'setting']); // 'profile/setting'
/// ```
String joinRoutePaths(Iterable<String> segments) {
  final buffer = StringBuffer();
  var endsWithSlash = false;
  for (final segment in segments) {
    if (buffer.isEmpty) {
      buffer.write(segment);
      endsWithSlash = segment.endsWith('/');
      continue;
    }
    var start = 0;
    while (start < segment.length && segment.codeUnitAt(start) == 0x2F /* '/' */ ) {
      start++;
    }
    if (start == segment.length) {
      continue;
    }
    if (!endsWithSlash) {
      buffer.write('/');
    }
    buffer.write(segment.substring(start));
    endsWithSlash = segment.endsWith('/');
  }
  return buffer.toString();
}

/// Reconstructs the full path from a [pattern] and path parameters.
///
/// For example:
///
/// ```dart
/// final pattern = '/family/:id';
/// final path = patternToPath(pattern, {'id': 'family-id'}); // '/family/family-id'
/// ```
String patternToPath(String pattern, Map<String, String> pathParameters) => _replacePathParameters(
  pattern,
  (_PathParameter parameter) => '${pathParameters[parameter.name]}',
);

/// Rebuilds [pattern], replacing each parameter occurrence with the result of
/// [replace] and keeping the literal text in between.
String _replacePathParameters(String pattern, String Function(_PathParameter) replace) {
  final buffer = StringBuffer();
  var start = 0;
  for (final _PathParameter parameter in _pathParametersOf(pattern)) {
    buffer.write(pattern.substring(start, parameter.start));
    buffer.write(replace(parameter));
    start = parameter.end;
  }
  buffer.write(pattern.substring(start));
  return buffer.toString();
}
