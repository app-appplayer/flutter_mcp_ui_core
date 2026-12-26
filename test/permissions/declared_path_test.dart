import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// `paths` and `excludePaths` (08 §8.4.2). The rules a host shares are in
/// `conformance_vectors.json`; these are the corners of the matcher.
void main() {
  bool admits(String entry, String path) => DeclaredPath(entry).admits(path);
  bool excludes(String entry, String path) => DeclaredPath(entry).excludes(path);

  test('a name with the characters of a pattern is also itself', () {
    expect(admits('/data/{draft', '/data/{draft/a.txt'), isTrue);
    expect(admits('/data/what?', '/data/what?/a.txt'), isTrue);
    expect(excludes('/data/a*b', '/data/a*b/c'), isTrue);
  });

  test('every other character is itself', () {
    expect(admits('/data/*.txt', '/data/atxt'), isFalse);
    expect(admits('/data/(a|b)*', '/data/b1'), isFalse);
    expect(admits('/data/(a|b)*', '/data/(a|b)1'), isTrue);
  });

  test('braces hold patterns and braces', () {
    expect(admits('/d/{a,b{1,2}}/*.md', '/d/b2/x.md'), isTrue);
    expect(admits('/d/{a,b{1,2}}/*.md', '/d/b3/x.md'), isFalse);
  });

  test('a glob that begins with ** is matched wherever the file is', () {
    for (final path in ['.env', './a/.env', '/srv/app/.env', '/a/.env/b']) {
      expect(excludes('**/.env', path), isTrue, reason: path);
    }
    expect(excludes('**/.env', '/srv/app/env'), isFalse);
    expect(excludes('./**/.env', '/elsewhere/.env'), isFalse);
  });

  test('an exclusion covers what is under it, in any spelling of case', () {
    expect(excludes('/data/*/private', '/data/x/Private/deep/a.txt'), isTrue);
    expect(excludes('/data/*/private', '/data/x/privateer'), isFalse);
    expect(admits('/data/Docs', '/data/docs/a.txt'), isFalse);
  });

  test('a directory reached through a link declares what is under it', () {
    final entry = DeclaredPath('/link/*.txt').at('/real');
    expect(entry.admits('/real/a.txt'), isTrue);
    expect(entry.admits('/link/a.txt'), isFalse);
  });

  test('a limit or an exclusion that cannot be read admits nothing', () {
    for (final bad in <Map<String, Object>>[
      {'excludePaths': './secrets'},
      {
        'excludePaths': [1]
      },
      {'maxSize': 'large'},
    ]) {
      final declaration = {
        'file.read': {
          'paths': ['./data'],
          ...bad,
        },
      };
      expect(
          PermissionChecker(PermissionsConfig.fromJson(declaration))
              .checkFileRead('./data/a.txt')
              .allowed,
          isFalse,
          reason: '$bad');
      expect(PermissionsConfig.problems(declaration).single.path,
          'permissions.file.read.${bad.keys.single}');
    }
  });

  test('excludePaths is written back as it was read', () {
    const read = {
      'paths': ['./data'],
      'excludePaths': ['./data/secrets'],
    };
    final json = FilePermissionConfig.fromJson(read).toJson();
    expect(json['excludePaths'], ['./data/secrets']);
  });
}
