/// [path] with `/` separators and without `.`, resolvable `..`, empty or
/// trailing segments, so that two spellings of one path compare equal.
///
/// The current directory itself becomes the empty string.
String normalizePath(String path) {
  final unified = path.replaceAll(r'\', '/');
  final segments = <String>[];
  for (final segment in unified.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..' && segments.isNotEmpty && segments.last != '..') {
      segments.removeLast();
    } else {
      segments.add(segment);
    }
  }
  return '${unified.startsWith('/') ? '/' : ''}${segments.join('/')}';
}
