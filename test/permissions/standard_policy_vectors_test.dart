import 'dart:convert';
import 'dart:io';

import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Holds the standard policy rules to the vectors of the specification
/// (MCP UI DSL `conformance/permissions.yaml`; the JSON beside this file is
/// that file converted, value for value).
void main() {
  final vectors = jsonDecode(
          File('test/permissions/conformance_vectors.json').readAsStringSync())
      as Map<String, dynamic>;

  PermissionsConfig? declarationOf(String category, Object? declared) =>
      declared == null
          ? null
          : PermissionsConfig.fromJson({category: declared});

  String outcome(Map<String, dynamic> vector) {
    final category = vector['category'] as String;
    if (vector['offered'] == false) return 'UNSUPPORTED';
    if (vector.containsKey('level')) {
      final level = TrustLevel.values.byName(vector['level'] as String);
      return PermissionRules.trustAllows(level, category)
          ? 'admit'
          : 'PERMISSION_DENIED';
    }
    final declaration = declarationOf(category, vector['declared']);
    final PermissionResult result;
    switch (category) {
      case 'file.read':
        result = PermissionRules.check(
            vector['action'] as String? ?? 'client.readFile',
            {'path': vector['path']},
            declaration,
            dslVersion: vector['dslVersion'] as String? ?? '1.5');
      case 'file.write':
        result = PermissionRules.check(
            'client.writeFile',
            {
              'path': vector['path'],
              'content':
                  vector['content'] ?? 'a' * (vector['bytes'] as int? ?? 0),
              if (vector['encoding'] != null) 'encoding': vector['encoding'],
            },
            declaration,
            dslVersion: vector['dslVersion'] as String? ?? '1.5');
      case 'network.http':
        result = PermissionRules.check(
            'client.httpRequest', {'url': vector['url']}, declaration,
            dslVersion: vector['dslVersion'] as String? ?? '1.5');
      case 'network.websocket':
        result = PermissionRules.checkChannel(
            'client.websocket', {'url': vector['url']}, declaration,
            dslVersion: vector['dslVersion'] as String? ?? '1.5');
      case 'system.exec':
        result = PermissionRules.check(
            'client.exec', {'command': vector['command']}, declaration,
            dslVersion: vector['dslVersion'] as String? ?? '1.5');
      default:
        fail('No rule for $category');
    }
    return result.allowed ? 'admit' : 'PERMISSION_DENIED';
  }

  for (final group in vectors.entries) {
    group_(
        group.key, (group.value as List).cast<Map<String, dynamic>>(), outcome);
  }

  test('a stored record written by a released runtime is read', () {
    const stored = '{"file.read:./data/a.json":{"granted":true,'
        '"decidedAt":"2026-01-02T03:04:05.000","remember":true,'
        '"scope":"./data/a.json"},'
        '"network.http":{"granted":false,"revoked":true,'
        '"decidedAt":"2026-01-02T03:04:05.000","remember":true},'
        '"system.exec:ls":{"granted":false,'
        '"decidedAt":"2026-01-02T03:04:05.000",'
        '"expiresAt":"2026-01-03T03:04:05.000","remember":true,"scope":"ls"}}';
    final decisions = DecisionRecords.decode(stored);
    expect(decisions.keys,
        ['file.read:data/a.json', 'network.http', 'system.exec:ls']);
    expect(
        decisions[DecisionRecords.entryKey('file.read', './data/a.json')]!
            .granted,
        isTrue);
    expect(decisions['network.http']!.revoked, isTrue);
    expect(decisions['system.exec:ls']!.isExpired(DateTime(2026, 2)), isTrue);
    expect(DecisionRecords.encode(decisions),
        stored.replaceFirst('"file.read:./data', '"file.read:data'));
    expect(DecisionRecords.storageKey('bundle:demo'),
        'mcp_permission_bundle:demo_decisions');
    expect(DecisionRecords.decode('not json'), isEmpty);
  });

  test('status follows trust, declaration and decisions', () {
    final declaration = PermissionsConfig.fromJson({
      'file.read': {
        'paths': ['./data'],
        'requireConfirmation': true
      },
      'network.http': {
        'domains': ['api.example.com']
      },
    });
    String status(String permission,
            {TrustLevel level = TrustLevel.elevated,
            Map<String, StoredDecision> decisions = const {},
            bool offered = true}) =>
        PermissionRules.status(permission,
            offered: offered,
            level: level,
            declaration: declaration,
            decisions: decisions);
    final at = DateTime(2026);
    expect(status('file.read'), 'pending');
    expect(status('network.http'), 'granted');
    expect(status('system.exec'), 'unavailable');
    expect(status('file.read', level: TrustLevel.basic), 'unavailable');
    expect(status('file.read', offered: false), 'unavailable');
    expect(
        status('file.read', decisions: {
          'file.read:./data/a.json':
              StoredDecision(granted: true, decidedAt: at, remember: true),
        }),
        'pending',
        reason: 'an answer about one file is not the category\'s');
    expect(
        status('network.http', decisions: {
          'network.http:api.example.com':
              StoredDecision(granted: false, decidedAt: at, remember: true),
        }),
        'denied',
        reason: 'the one host declared is the category');
    expect(
        status('network.http', decisions: {
          'network.http:other.example.com':
              StoredDecision(granted: false, decidedAt: at, remember: true),
        }),
        'granted');
    expect(
        status('file.read', decisions: {
          'file.read':
              StoredDecision(granted: false, decidedAt: at, remember: true),
        }),
        'denied');
    expect(
        status('file.read', decisions: {
          'file.read': StoredDecision(
              granted: false, revoked: true, decidedAt: at, remember: true),
        }),
        'revoked');
  });
}

void group_(String name, List<Map<String, dynamic>> vectors,
    String Function(Map<String, dynamic>) outcome) {
  group(name, () {
    for (var i = 0; i < vectors.length; i++) {
      test('#$i ${jsonEncode(vectors[i])}', () {
        expect(outcome(vectors[i]), vectors[i]['expect']);
      });
    }
  });
}
