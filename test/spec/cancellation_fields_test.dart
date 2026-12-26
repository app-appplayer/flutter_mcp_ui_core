import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every action 04 §4.15 gives a cancellation handle takes its fields.
void main() {
  const fields = {
    'id': 'x',
    'cancellable': true,
    'onCancel': {'type': 'state', 'action': 'set', 'binding': 'a', 'value': 1},
  };
  const actions = <Map<String, dynamic>>[
    {'type': 'tool', 'tool': 't'},
    {'type': 'batch', 'actions': <dynamic>[]},
    {'type': 'parallel', 'actions': <dynamic>[]},
    {'type': 'sequence', 'actions': <dynamic>[]},
    {'type': 'resource', 'action': 'read', 'uri': 'ui://a'},
    {'type': 'client.httpRequest', 'url': 'https://a.com'},
    {'type': 'client.exec', 'command': 'ls'},
    {'type': 'client.readFile', 'path': '/a'},
    {'type': 'client.writeFile', 'path': '/a', 'content': 'x'},
    {'type': 'client.clipboard', 'action': 'read'},
    {'type': 'client.storage.set', 'key': 'k', 'value': 1},
  ];
  for (final action in actions) {
    test('${action['type']}', () {
      final written = {...action, ...fields};
      expect(ActionSpecRegistry.validateAction(written),
          containsPair('cancellable', true));
      // Beside the type, where a runtime reads them.
      final kept = ActionDefinition.fromJson(written).toJson();
      for (final field in fields.entries) {
        expect(kept, containsPair(field.key, field.value));
      }
      expect(ActionDefinition.fromJson(kept), ActionDefinition.fromJson(written));
    });
  }
}
