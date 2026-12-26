import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:test/test.dart';

void main() {
  test('every rule holds from 1.5 on and for no earlier version', () {
    // The rows of the table in 01 §1.7.5.1.
    expect(DslRule.values, hasLength(24));
    for (final rule in DslRule.values) {
      expect(rule.holds('1.5'), isTrue, reason: rule.name);
      expect(rule.holds('1.4'), isFalse, reason: rule.name);
    }
  });

  test('a relative path that holds `..` is refused wherever it leads', () {
    PermissionResult read(String path, String version) =>
        PermissionRules.check(
            'client.readFile',
            {'path': path},
            PermissionsConfig.fromJson({
              'file.read': {
                'paths': ['./data', '/srv']
              }
            }),
            dslVersion: version);
    expect(read('./data/a/../b.txt', '1.5').allowed, isFalse);
    expect(read('./data/a/../b.txt', '1.4').allowed, isTrue);
    expect(read('./data/..a.txt', '1.5').allowed, isTrue);
    expect(read('/srv/a/../b.txt', '1.5').allowed, isTrue);
  });

  test('the microphone is asked for unless the declaration says otherwise',
      () {
    PermissionResult speak(Object? declared) => PermissionRules.check(
        'voiceInput',
        const {},
        PermissionsConfig.fromJson({
          'system': {'microphone': declared}
        }));
    expect(speak(null).allowed, isFalse);
    expect(speak(true).requiresConfirmation, isTrue);
    expect(speak({'requireConfirmation': false}).requiresConfirmation, isFalse);
    expect(PermissionRules.requiredLevel('system.microphone'),
        TrustLevel.elevated);
  });

  test('each client action names a category the policy knows', () {
    for (final spec in ActionSpecRegistry.actions.values) {
      if (!spec.type.startsWith('client.')) continue;
      if (spec.type.startsWith('client.storage')) {
        expect(spec.category, isNull);
      } else {
        expect(PermissionCategories.all, contains(spec.category),
            reason: spec.type);
      }
    }
    for (final spec in ChannelSpecRegistry.channels.values) {
      final category = spec.category;
      if (category != null) {
        expect(PermissionCategories.all, contains(category));
      }
    }
  });

  test('a parameter knows a value of its type', () {
    final timeout = ActionSpecRegistry
        .actions['client.httpRequest']!.parameters['timeout']!;
    expect(timeout.isOfType('500'), isTrue);
    expect(timeout.isOfType('soon'), isFalse);
    expect(timeout.isOfType([1]), isFalse);
  });

  test('a channel reads its address wherever the definition writes it', () {
    ChannelDefinition read(Map<String, dynamic> json) =>
        ChannelDefinition.fromJson({'type': 'client.websocket', ...json});
    expect(read({'url': 'wss://a'}).params!['url'], 'wss://a');
    expect(
        read({
          'url': 'wss://a',
          'params': {'url': 'wss://b'}
        }).params!['url'],
        'wss://b');
  });
}
