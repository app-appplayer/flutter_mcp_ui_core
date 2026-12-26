import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';

void main() {
  group('ActionSpecRegistry', () {
    group('Event Specifications', () {
      test('getEventSpec returns correct specs', () {
        final clickSpec = ActionSpecRegistry.getEventSpec('click');
        expect(clickSpec, isNotNull);
        expect(clickSpec!.name, equals('click'));
        expect(clickSpec.propertyKey, equals('click'));
        expect(clickSpec.supportsModifiers, isTrue);

        final doubleClickSpec = ActionSpecRegistry.getEventSpec('double-click');
        expect(doubleClickSpec, isNotNull);
        expect(doubleClickSpec!.propertyKey, equals('double-click'));

        final rightClickSpec = ActionSpecRegistry.getEventSpec('right-click');
        expect(rightClickSpec, isNotNull);
        expect(rightClickSpec!.propertyKey, equals('right-click'));

        final longPressSpec = ActionSpecRegistry.getEventSpec('long-press');
        expect(longPressSpec, isNotNull);
        expect(longPressSpec!.propertyKey, equals('long-press'));
        expect(longPressSpec.supportsModifiers, isFalse);
      });

      test('getEventSpec returns null for invalid events', () {
        expect(ActionSpecRegistry.getEventSpec('invalid'), isNull);
        expect(ActionSpecRegistry.getEventSpec(''), isNull);
        expect(ActionSpecRegistry.getEventSpec('doubleClick'),
            isNull); // Legacy camelCase no longer registered
      });

      test('getEventPropertyKey returns correct keys', () {
        expect(
            ActionSpecRegistry.getEventPropertyKey('click'), equals('click'));
        expect(ActionSpecRegistry.getEventPropertyKey('double-click'),
            equals('double-click'));
        expect(ActionSpecRegistry.getEventPropertyKey('right-click'),
            equals('right-click'));
        expect(ActionSpecRegistry.getEventPropertyKey('long-press'),
            equals('long-press'));
        expect(ActionSpecRegistry.getEventPropertyKey('invalid'), isNull);
      });

      test('allEventNames contains all events', () {
        final eventNames = ActionSpecRegistry.allEventNames;
        expect(eventNames, contains('click'));
        expect(eventNames, contains('double-click'));
        expect(eventNames, contains('right-click'));
        expect(eventNames, contains('long-press'));
        expect(eventNames, contains('hover'));
        expect(eventNames, contains('focus'));
        expect(eventNames, contains('blur'));
        expect(eventNames, contains('change'));
        expect(eventNames, contains('submit'));
      });
    });

    group('Action Specifications', () {
      test('getActionSpec returns correct specs', () {
        final toolSpec = ActionSpecRegistry.getActionSpec('tool');
        expect(toolSpec, isNotNull);
        expect(toolSpec!.type, equals('tool'));
        expect(toolSpec.requiredParameters, contains('type'));
        expect(toolSpec.requiredParameters, contains('tool'));

        final stateSpec = ActionSpecRegistry.getActionSpec('state');
        expect(stateSpec, isNotNull);
        expect(stateSpec!.requiredParameters, contains('type'));
        expect(stateSpec.requiredParameters, contains('action'));
        expect(stateSpec.requiredParameters, contains('binding'));

        final navigationSpec = ActionSpecRegistry.getActionSpec('navigation');
        expect(navigationSpec, isNotNull);
        expect(navigationSpec!.requiredParameters, contains('type'));
        expect(navigationSpec.requiredParameters, contains('action'));
      });

      test('getActionSpec returns null for invalid types', () {
        expect(ActionSpecRegistry.getActionSpec('invalid'), isNull);
        expect(ActionSpecRegistry.getActionSpec(''), isNull);
      });

      test('allActionTypes contains all action types', () {
        final actionTypes = ActionSpecRegistry.allActionTypes;
        expect(actionTypes, contains('tool'));
        expect(actionTypes, contains('state'));
        expect(actionTypes, contains('navigation'));
        expect(actionTypes, contains('resource'));
        expect(actionTypes, contains('batch'));
        expect(actionTypes, contains('conditional'));
      });
    });

    group('validateAction', () {
      test('validates required type field', () {
        expect(
          () => ActionSpecRegistry.validateAction({}),
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Action must have a "type" field'),
          )),
        );
      });

      test('validates unknown action types', () {
        expect(
          () => ActionSpecRegistry.validateAction({'type': 'invalid'}),
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Unknown action type: invalid'),
          )),
        );
      });

      test('validates required parameters for tool action', () {
        expect(
          () => ActionSpecRegistry.validateAction({
            'type': 'tool',
          }),
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Required parameter "tool" missing'),
          )),
        );

        final validTool = ActionSpecRegistry.validateAction({
          'type': 'tool',
          'name': 'saveTool',
          'params': {'data': 'test'},
        });
        expect(validTool['type'], equals('tool'));
        expect(validTool['tool'], equals('saveTool'));
        expect(validTool['params'], equals({'data': 'test'}));
      });

      test('validates allowed values for state action', () {
        expect(
          () => ActionSpecRegistry.validateAction({
            'type': 'state',
            'action': 'invalid',
            'binding': 'test.path',
          }),
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Invalid value "invalid"'),
          )),
        );

        final validState = ActionSpecRegistry.validateAction({
          'type': 'state',
          'action': 'set',
          'binding': 'user.name',
          'value': 'John',
        });
        expect(validState['action'], equals('set'));
      });

      test('validates navigation actions', () {
        expect(
          () => ActionSpecRegistry.validateAction({
            'type': 'navigation',
            'action': 'invalid',
          }),
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Invalid value "invalid"'),
          )),
        );

        final validNav = ActionSpecRegistry.validateAction({
          'type': 'navigation',
          'action': 'push',
          'route': '/settings',
        });
        expect(validNav['action'], equals('push'));
        expect(validNav['route'], equals('/settings'));
      });

      test('applies default values', () {
        final stateAction = ActionSpecRegistry.validateAction({
          'type': 'state',
          'action': 'increment',
          'binding': 'counter',
        });
        expect(stateAction['amount'], equals(1)); // default value

        final batchAction = ActionSpecRegistry.validateAction({
          'type': 'batch',
          'actions': [],
        });
        expect(batchAction['stopOnError'], equals(false)); // default value
      });

      test('ignores unknown parameters', () {
        final action = ActionSpecRegistry.validateAction({
          'type': 'tool',
          'name': 'test',
          'unknownParam': 'value',
        });
        expect(action.containsKey('unknownParam'), isFalse);
      });
    });

    group('createAction', () {
      test('creates valid tool action', () {
        final action = ActionSpecRegistry.createAction(
          type: 'tool',
          params: {
            'name': 'saveData',
            'params': {'data': 'test'},
          },
        );
        expect(action['type'], equals('tool'));
        expect(action['tool'], equals('saveData'),
            reason: '`name` is read as another name of `tool`');
      });

      test('creates valid state action', () {
        final action = ActionSpecRegistry.createAction(
          type: 'state',
          params: {
            'action': 'set',
            'binding': 'form.field',
            'value': 'new value',
          },
        );
        expect(action['type'], equals('state'));
        expect(action['action'], equals('set'));
        expect(action['binding'], equals('form.field'));
      });

      test('throws for unknown action type', () {
        expect(
          () => ActionSpecRegistry.createAction(type: 'invalid'),
          throwsA(isA<Exception>()),
        );
      });
    });

    group('action parameter specs', () {
      test('tool action parameters', () {
        final toolSpec = ActionSpecRegistry.getActionSpec('tool')!;
        expect(toolSpec.parameters['type']!.required, isTrue);
        expect(toolSpec.parameters['type']!.defaultValue, equals('tool'));
        expect(toolSpec.parameters['tool']!.required, isTrue);
        expect(toolSpec.parameters['params']!.required, isFalse);
      });

      test('state action parameters', () {
        final stateSpec = ActionSpecRegistry.getActionSpec('state')!;
        final actionParam = stateSpec.parameters['action']!;
        expect(actionParam.allowedValues, contains('set'));
        expect(actionParam.allowedValues, contains('toggle'));
        expect(actionParam.allowedValues, contains('increment'));
        expect(actionParam.allowedValues, contains('decrement'));
      });

      test('navigation action parameters', () {
        final navSpec = ActionSpecRegistry.getActionSpec('navigation')!;
        final actionParam = navSpec.parameters['action']!;
        expect(actionParam.allowedValues, contains('push'));
        expect(actionParam.allowedValues, contains('pop'));
        expect(actionParam.allowedValues, contains('replace'));
        expect(actionParam.allowedValues, contains('setIndex'));
      });

      test('conditional action parameters', () {
        final condSpec = ActionSpecRegistry.getActionSpec('conditional')!;
        expect(condSpec.parameters['condition']!.required, isTrue);
        expect(condSpec.parameters['then']!.required, isTrue);
        expect(condSpec.parameters['else']!.required, isFalse);
      });

      test('client.readFile declares encoding and the byte range (§4.12.2)',
          () {
        final spec = ActionSpecRegistry.getActionSpec('client.readFile')!;
        expect(spec.parameters['encoding']!.defaultValue, equals('utf-8'));
        expect(spec.parameters['offset']!.type, equals(int));
        expect(spec.parameters['offset']!.defaultValue, equals(0));
        expect(spec.parameters['length']!.type, equals(int));
        expect(spec.parameters['length']!.required, isFalse);
        expect(spec.parameters['length']!.defaultValue, isNull);
      });

      test('client.readFile keeps a base64 range through validation', () {
        final validated = ActionSpecRegistry.validateAction({
          'type': 'client.readFile',
          'path': '/data/image.bin',
          'encoding': 'base64',
          'offset': 1024,
          'length': 4096,
        });
        expect(validated['encoding'], equals('base64'));
        expect(validated['offset'], equals(1024));
        expect(validated['length'], equals(4096));
      });

      test('client.httpRequest declares responseType (§4.12.5)', () {
        final spec = ActionSpecRegistry.getActionSpec('client.httpRequest')!;
        final param = spec.parameters['responseType']!;
        expect(param.required, isFalse);
        expect(param.defaultValue, isNull);

        final validated = ActionSpecRegistry.validateAction({
          'type': 'client.httpRequest',
          'url': 'https://api.example.com/file',
          'responseType': 'base64',
        });
        expect(validated['responseType'], equals('base64'));
      });

      test('client actions name the fields of §4.12', () {
        const fields = {
          'client.selectFile': ['title', 'filters', 'defaultPath', 'multiple'],
          'client.writeFile': ['path', 'content', 'encoding'],
          'client.saveFile': ['content', 'fileName', 'filters', 'title'],
          'client.listFiles': ['path', 'pattern', 'recursive'],
          'client.httpRequest': ['url', 'method', 'headers', 'body', 'timeout'],
          'client.getSystemInfo': ['properties'],
          'client.clipboard': ['action', 'content', 'format'],
          'client.exec': ['command', 'args', 'cwd', 'timeout'],
          'client.notification': ['title', 'body', 'message', 'icon'],
        };
        fields.forEach((type, names) {
          final known = ActionSpecRegistry.getActionSpec(type)!.parameters.keys;
          expect(known, containsAll(names), reason: type);
        });
      });

      test('a client notification needs no title and takes message', () {
        final validated = ActionSpecRegistry.validateAction({
          'type': 'client.notification',
          'message': 'Done',
        });
        expect(validated['message'], 'Done');
      });

      test('an enumerated parameter may be bound', () {
        for (final bound in <Object>[
          '{{op}}',
          {'binding': 'op'},
        ]) {
          expect(
              ActionSpecRegistry.validateAction(
                  {'type': 'client.clipboard', 'action': bound})['action'],
              bound);
        }
        expect(
            () => ActionSpecRegistry.validateAction(
                {'type': 'client.clipboard', 'action': 'paste'}),
            throwsException);
      });

      test('the fields of a client action may stand in params', () {
        final validated = ActionSpecRegistry.validateAction({
          'type': 'client.clipboard',
          'params': {'action': 'write', 'content': 'x'},
        });
        expect(validated['action'], 'write');
        expect(validated['content'], 'x');
      });
    });
  });
}
