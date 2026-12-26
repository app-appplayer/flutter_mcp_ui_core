import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

PermissionsConfig _http(Map<String, dynamic> http) =>
    PermissionsConfig.fromJson({'network.http': http});

bool _reaches(Map<String, dynamic> http, String url, {String? version}) =>
    PermissionChecker(_http(http), dslVersion: version).checkHttp(url).allowed;

void main() {
  group('the device itself is reached only where the declaration opens it', () {
    for (final host in [
      'localhost',
      'LOCALHOST',
      'localhost.',
      'app.localhost',
      '127.0.0.1',
      '127.8.9.1',
      '127.1',
      '2130706433',
      '0x7f000001',
      '0x7f.0.0.1',
      '0177.0.0.1',
      '0.0.0.0',
      '0',
      '[::1]',
      '[::]',
      '[0:0:0:0:0:0:0:1]',
      '[::ffff:127.0.0.1]',
      '[::ffff:7f00:1]',
      '[::127.0.0.1]',
    ]) {
      test(host, () {
        final url = 'https://$host/x';
        expect(_reaches(const {}, url), isFalse);
        expect(_reaches(const {'blockLocalhost': false}, url), isTrue);
      });
    }

    for (final host in [
      '128.0.0.1',
      '10.0.0.1',
      '192.168.0.10',
      '[fe80::1]',
      '[2001:db8::1]',
      '[::ffff:10.0.0.1]',
      'localhost.example.com',
      '127.example.com',
    ]) {
      test('$host is another host',
          () => expect(_reaches(const {}, 'https://$host/x'), isTrue));
    }
  });

  group('a declared host', () {
    test('is matched in any case and with the dot that ends a full name', () {
      const declared = {
        'domains': ['API.Example.com', '*.Data.example.com'],
      };
      expect(_reaches(declared, 'https://api.example.com/x'), isTrue);
      expect(_reaches(declared, 'https://API.EXAMPLE.COM./x'), isTrue);
      expect(_reaches(declared, 'https://a.data.example.com/x'), isTrue);
      expect(_reaches(declared, 'https://example.com/x'), isFalse);
    });

    test('a list that names nothing admits nothing from 1.5', () {
      for (final domains in [
        <String>[],
        'api.example.com',
        {'a': 1}
      ]) {
        final declared = {'domains': domains};
        expect(_reaches(declared, 'https://api.example.com/', version: '1.5'),
            isFalse);
        expect(_reaches(declared, 'https://api.example.com/', version: '1.4'),
            isTrue);
        expect(
            PermissionsConfig.problems({'network.http': declared}), isNotEmpty);
      }
      expect(_reaches(const {}, 'https://any.example.com/', version: '1.5'),
          isTrue);
    });
  });

  group('plain HTTP', () {
    test('from 1.5 needs the host named with its scheme', () {
      const url = 'http://192.168.0.10/api';
      const plain = {
        'domains': ['192.168.0.10'],
      };
      const named = {
        'domains': ['http://192.168.0.10'],
      };
      expect(_reaches(plain, url, version: '1.5'), isFalse);
      expect(_reaches(named, url, version: '1.5'), isTrue);
      expect(_reaches(named, 'https://192.168.0.10/', version: '1.5'), isTrue);
      expect(_reaches(const {}, url, version: '1.5'), isFalse);
      expect(
          _reaches(const {
            'domains': ['http://*'],
          }, url, version: '1.5'),
          isTrue);
      expect(_reaches(plain, url, version: '1.4'), isTrue);
      expect(_reaches(plain, url), isTrue);
    });

    test('to the device itself leaves nothing unencrypted on a network', () {
      expect(
          _reaches(const {'blockLocalhost': false}, 'http://localhost:8080/',
              version: '1.5'),
          isTrue);
    });
  });

  group('declared sizes', () {
    final checker = PermissionChecker(
        _http(const {'maxRequestSize': '4B', 'maxResponseSize': '1KB'}));

    test('hold what a request carries', () {
      expect(
          checker
              .checkAction('client.httpRequest',
                  {'url': 'https://a.example', 'body': '1234'})
              .allowed,
          isTrue);
      expect(
          checker
              .checkAction('client.httpRequest',
                  {'url': 'https://a.example', 'body': '한글'})
              .allowed,
          isFalse);
      expect(
          checker.checkAction('client.httpRequest', {
            'url': 'https://a.example',
            'body': {'a': 1},
          }).allowed,
          isFalse);
    });

    test('hold what an answer brings', () {
      expect(checker.checkHttpAnswer(bodyBytes: 1024).allowed, isTrue);
      expect(checker.checkHttpAnswer(bodyBytes: 1025).allowed, isFalse);
    });
  });

  test('the address a redirect led to is held to the declaration', () {
    final config = _http(const {
      'domains': ['a.example'],
    });
    PermissionResult led(String to, String version) =>
        PermissionChecker(config, dslVersion: version)
            .checkHttpAnswer(finalUri: Uri.parse(to));
    expect(led('https://a.example/b', '1.5').allowed, isTrue);
    expect(led('https://b.example/b', '1.5').allowed, isFalse);
    expect(led('https://b.example/b', '1.4').allowed, isTrue);
    expect(led('http://127.0.0.1/b', '1.4').allowed, isFalse);
  });

  test('each part of a brace names its own directory', () {
    final checker = PermissionChecker(PermissionsConfig.fromJson({
      'file.read': {
        'paths': ['{./config,./data}/*.json', '/srv/{a,b{1,2}}'],
      },
    }));
    for (final path in [
      './config/a.json',
      'data/a.json',
      '/srv/a/x',
      '/srv/b2/x',
    ]) {
      expect(checker.checkFileRead(path).allowed, isTrue, reason: path);
    }
    for (final path in ['./other/a.json', 'config/a.txt', '/srv/b/x']) {
      expect(checker.checkFileRead(path).allowed, isFalse, reason: path);
    }
  });

  test('one target has one key', () {
    expect(DecisionRecords.entryKey('file.read', './data//a.json'),
        DecisionRecords.entryKey('file.read', 'data/a.json'));
    expect(DecisionRecords.entryKey('system.exec', '"git"'),
        DecisionRecords.entryKey('system.exec', 'git'));
    expect(
        PermissionRules.scopeKey(
            'client.exec', {'command': '"/opt/my tools/run" --x'}),
        '/opt/my tools/run');
    // Two spellings an earlier version wrote: the later answer holds.
    final read = DecisionRecords.decode(
        '{"file.read:./a":{"granted":true,"decidedAt":"2026-01-01T00:00:00"},'
        '"file.read:a":{"granted":false,"revoked":true,'
        '"decidedAt":"2026-01-02T00:00:00"}}');
    expect(read.keys, ['file.read:a']);
    expect(read['file.read:a']!.revoked, isTrue);
  });

  group('the status', () {
    final declared = PermissionsConfig.fromJson({
      'file.read': {
        'paths': ['/a'],
        'requireConfirmation': true
      },
    });
    String status(String permission,
            {Map<String, StoredDecision> decisions = const {},
            Set<String> granted = const {},
            bool unreadable = false}) =>
        PermissionRules.status(permission,
            offered: true,
            level: TrustLevel.elevated,
            declaration: declared,
            decisions: decisions,
            sessionGranted: granted,
            unreadable: unreadable);

    test("the host's grant stands in for what is not declared", () {
      expect(status('network.http'), 'unavailable');
      expect(status('network.http', granted: {'network.http'}), 'granted');
      expect(status('file.write', granted: {'file.write'}), 'unavailable',
          reason: 'the trust level closes it');
    });

    test('and not against what the person decided', () {
      final refused = {
        'file.read':
            StoredDecision(granted: false, decidedAt: DateTime(2026, 1, 1)),
      };
      expect(status('file.read', decisions: refused, granted: {'file.read'}),
          'denied');
    });

    test('is pending where the record cannot be read', () {
      expect(status('file.read', granted: {'file.read'}, unreadable: true),
          'pending');
    });
  });

  test('a trust level is asked for in any spelling of the category', () {
    final trust = TrustLevelManager();
    for (final (name, level) in const [
      ('file.read', TrustLevel.elevated),
      ('fileRead', TrustLevel.elevated),
      ('file-write', TrustLevel.full),
      ('websocket', TrustLevel.elevated),
      ('system.clipboard', TrustLevel.basic),
      ('system.clipboard.write', TrustLevel.elevated),
      ('clipboardWrite', TrustLevel.elevated),
      ('nothing.known', TrustLevel.full),
    ]) {
      expect(trust.getRequiredLevel(name), level, reason: name);
    }
  });
}
