/// The paths a `permissions` declaration names (MCP UI DSL 08 §8.4.2).
library declared_path;

import 'package:path/path.dart' as p;

/// A glob over names and paths: `*` and `?` stay within one path segment,
/// `**` crosses them, and `{a,b}` is either of its parts. Every other
/// character is itself.
class PathPattern {
  /// Matches the whole of a name or path against [pattern], which follows
  /// [base] where one is given. The base is a directory, never a pattern.
  PathPattern(String pattern, {String? base, bool caseSensitive = true})
      : _regExp = RegExp(
            '^${base == null ? '' : RegExp.escape(_trimmed(_posix(base)))}'
            '${_translated(base == null ? _posix(pattern) : '/${_posix(pattern)}')}\$',
            caseSensitive: caseSensitive,
            dotAll: true);

  final RegExp _regExp;

  /// Whether [text] is written as a pattern.
  static bool isPattern(String text) => text.contains(RegExp(r'[*?{]'));

  bool matches(String path) => _regExp.hasMatch(_posix(path));

  static String _posix(String path) =>
      p.separator == '/' ? path : path.replaceAll(p.separator, '/');

  static String _trimmed(String path) =>
      path.endsWith('/') ? path.substring(0, path.length - 1) : path;

  static String _translated(String pattern) {
    // Braces that do not pair are characters like any other.
    final paired = _pairedBraces(pattern);
    final out = StringBuffer();
    var depth = 0;
    for (var i = 0; i < pattern.length;) {
      if (pattern.startsWith('/**', i)) {
        var end = i + 3;
        while (pattern.startsWith('/**', end)) {
          end += 3;
        }
        if (end == pattern.length || pattern[end] == '/') {
          out.write('(?:/.*)?');
          i = end;
          continue;
        }
      }
      if (i == 0 && pattern.startsWith('**/')) {
        out.write('(?:.*/)?');
        i += 3;
        continue;
      }
      final char = pattern[i];
      if (pattern.startsWith('**', i)) {
        out.write('.*');
        i += 2;
        continue;
      }
      if (char == '*') {
        out.write('[^/]*');
      } else if (char == '?') {
        out.write('[^/]');
      } else if (char == '{' && paired.contains(i)) {
        out.write('(?:');
        depth++;
      } else if (char == '}' && paired.contains(i)) {
        out.write(')');
        depth--;
      } else if (char == ',' && depth > 0) {
        out.write('|');
      } else {
        out.write(RegExp.escape(char));
      }
      i++;
    }
    return out.toString();
  }

  static Set<int> _pairedBraces(String pattern) {
    final open = <int>[];
    final paired = <int>{};
    for (var i = 0; i < pattern.length; i++) {
      if (pattern[i] == '{') open.add(i);
      if (pattern[i] == '}' && open.isNotEmpty) {
        paired
          ..add(open.removeLast())
          ..add(i);
      }
    }
    return paired;
  }
}

/// One entry of `paths` or `excludePaths`.
///
/// An entry is a file or a directory with everything under it, or a glob
/// ([PathPattern]). As one of `paths` a glob admits what it matches whole;
/// as one of `excludePaths` it leaves out what it matches and everything
/// under that. `*` alone is every path, and a glob that begins with `**` is
/// matched wherever the file is.
class DeclaredPath {
  factory DeclaredPath(String entry) {
    // Told from the entry as written: `./*` is what one directory holds.
    final written = entry.trim();
    final isEvery = written == '*' || written == '**';
    final path = p.normalize(entry);
    return DeclaredPath._(path, _baseOf(path), _patternOf(path),
        isEvery: isEvery, isAnywhere: written.startsWith('**'));
  }

  /// The entries [entry] stands for. Braces are written out, so each part
  /// names its own directory (`{./config,./data}/*.json`); the entry as a
  /// path of its own stays among them, since a name may hold these
  /// characters.
  static List<DeclaredPath> of(String entry) {
    final written = _withoutBraces(entry);
    if (written.length < 2) return [DeclaredPath(entry)];
    final path = p.normalize(entry);
    return [
      DeclaredPath._(path, path, null, isEvery: false, isAnywhere: false),
      for (final one in written) DeclaredPath(one),
    ];
  }

  /// The most entries one entry is written out to; one that stands for more
  /// is matched as it is written.
  static const int _mostWritten = 256;

  static List<String> _withoutBraces(String entry) {
    var written = [entry];
    for (var at = 0; at < written.length;) {
      final group = _firstGroup(written[at]);
      if (group == null) {
        at++;
        continue;
      }
      final (start, end, parts) = group;
      final text = written[at];
      written = [
        ...written.take(at),
        for (final part in parts)
          '${text.substring(0, start)}$part${text.substring(end + 1)}',
        ...written.skip(at + 1),
      ];
      if (written.length > _mostWritten) return [entry];
    }
    return written;
  }

  /// The first paired braces of [text] and the parts between them, split at
  /// the commas that are not inside braces of their own.
  static (int, int, List<String>)? _firstGroup(String text) {
    final paired = PathPattern._pairedBraces(text);
    for (var i = 0; i < text.length; i++) {
      if (text[i] != '{' || !paired.contains(i)) continue;
      final parts = <String>[];
      var from = i + 1;
      var depth = 0;
      for (var j = i + 1; j < text.length; j++) {
        final char = text[j];
        if (char == '{' && paired.contains(j)) depth++;
        if (char == ',' && depth == 0) {
          parts.add(text.substring(from, j));
          from = j + 1;
        }
        if (char == '}' && paired.contains(j)) {
          if (depth == 0) {
            parts.add(text.substring(from, j));
            return (i, j, parts);
          }
          depth--;
        }
      }
    }
    return null;
  }

  DeclaredPath._(this._literal, this.base, this._pattern,
      {required this.isEvery, required bool isAnywhere})
      : _isAnywhere = isAnywhere;

  /// The entry as a path of its own: a directory may be named with the
  /// characters of a pattern.
  final String? _literal;

  /// The directory the entry begins with, before any pattern: the entry
  /// itself where it has none.
  final String base;

  final String? _pattern;

  /// Whether the entry is a glob.
  bool get hasPattern => _pattern != null;

  /// Whether the entry is every path.
  final bool isEvery;

  /// Whether the entry begins with `**`, and so in no directory.
  final bool _isAnywhere;

  /// The same entry where its [base] is [directory]: a directory reached
  /// through a link declares what is under the place it leads to.
  DeclaredPath at(String directory) =>
      DeclaredPath._(
          _pattern == null ? directory : null, directory, _pattern,
          isEvery: isEvery, isAnywhere: _isAnywhere);

  /// Whether [path] is admitted by this entry of `paths`.
  bool admits(String path) {
    if (isEvery) return true;
    final literal = _literal;
    if (literal != null && _isUnder(literal, path)) return true;
    return _glob(path, caseSensitive: p.style != p.Style.windows)
            ?.call(path) ??
        false;
  }

  /// Whether [path] is left out by this entry of `excludePaths`. Compared
  /// without regard to case: whether two spellings name one file is the
  /// filesystem's to say, and an exclusion holds for both.
  bool excludes(String path) {
    if (isEvery) return true;
    final literal = _literal;
    if (literal != null) {
      final (entry, inner) = _alike(literal, path);
      if (_isUnder(entry.toLowerCase(), inner.toLowerCase())) return true;
    }
    final matches = _glob(path, caseSensitive: false);
    if (matches == null) return false;
    for (var at = path;; at = p.dirname(at)) {
      if (matches(at)) return true;
      if (p.dirname(at) == at) return false;
    }
  }

  bool Function(String path)? _glob(String path, {required bool caseSensitive}) {
    final pattern = _pattern;
    if (pattern == null) return null;
    if (_isAnywhere) {
      return PathPattern(pattern, caseSensitive: caseSensitive).matches;
    }
    // A relative entry and an absolute path are compared where the entry
    // stands, as a plain entry is.
    final absolute = p.isAbsolute(path) || p.isAbsolute(base);
    final glob = PathPattern(pattern,
        base: absolute
            ? p.normalize(p.absolute(base))
            : (base == '.' ? null : base),
        caseSensitive: caseSensitive);
    return (path) =>
        glob.matches(absolute ? p.normalize(p.absolute(path)) : path);
  }

  static (String, String) _alike(String entry, String path) =>
      p.isAbsolute(entry) == p.isAbsolute(path)
          ? (entry, path)
          : (p.normalize(p.absolute(entry)), p.normalize(p.absolute(path)));

  // By whole path segments: `./data` does not reach `./database`.
  static bool _isUnder(String entry, String path) =>
      p.equals(entry, path) || p.isWithin(entry, path);

  static String _baseOf(String entry) {
    final parts = p.split(entry);
    final at = parts.indexWhere(PathPattern.isPattern);
    if (at < 0) return entry;
    return at == 0 ? '.' : p.joinAll(parts.take(at));
  }

  static String? _patternOf(String entry) {
    final parts = p.split(entry);
    final at = parts.indexWhere(PathPattern.isPattern);
    return at < 0 ? null : parts.skip(at).join('/');
  }
}
