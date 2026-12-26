import 'dart:convert';

import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:test/test.dart';

/// `resources` on a page and an application (03 §3.5.6).
void main() {
  const declared = {
    'temp': {'uri': 'ui://sensors/temperature', 'subscribe': true},
    'config': {'uri': 'ui://config'},
  };

  test('a page keeps what it declares', () {
    final page = PageDefinition.fromJson({
      'type': 'page',
      'resources': declared,
      'content': {'type': 'text', 'content': 'x'},
    });
    expect(page.resources, declared);
    expect(page.toJson()['resources'], declared);
    expect(PageDefinition.fromJson(page.toJson()), page);
  });

  test('an application keeps what it declares', () {
    final app = ApplicationDefinition.fromJson({
      'type': 'application',
      'title': 't',
      'version': '1.5',
      'initialRoute': '/',
      'routes': {'/': 'ui://pages/home'},
      'resources': declared,
    });
    expect(app.resources, declared);
    expect(app.toJson()['resources'], declared);
  });

  test('an application keeps the channels it declares, and its schema '
      'admits them', () {
    const channels = {
      'feed': {'type': 'client.poll', 'params': {'interval': 1000}},
    };
    final app = ApplicationDefinition.fromJson({
      'type': 'application',
      'title': 't',
      'version': '1.5',
      'initialRoute': '/',
      'routes': {'/': 'ui://pages/home'},
      'channels': channels,
    });
    expect(app.toJson()['channels'], channels);
    final schema = jsonDecode(mcpUiDslAppSchemaJson) as Map;
    expect((schema['properties'] as Map)['channels'],
        {r'$ref': r'#/$defs/ChannelMap'});
    expect((schema[r'$defs'] as Map).containsKey('ChannelDefinition'), isTrue);
  });

  test('the schemas admit the block and refuse a declaration with no uri', () {
    for (final schema in [mcpUiDslPageSchemaJson, mcpUiDslAppSchemaJson]) {
      final defs = (jsonDecode(schema) as Map)[r'$defs'] as Map;
      expect((defs['ResourceDeclaration'] as Map)['required'], ['uri']);
      expect(((jsonDecode(schema) as Map)['properties'] as Map)['resources'],
          {r'$ref': r'#/$defs/ResourceMap'});
    }
  });
}
