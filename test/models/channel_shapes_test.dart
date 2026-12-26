import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:test/test.dart';

void main() {
  const note = {'type': 'state', 'action': 'set', 'binding': 'a', 'value': 1};

  group('channel actions', () {
    test('the canonical shape is read and written unchanged', () {
      final json = {
        'type': 'channel',
        'action': 'start',
        'channel': 'c',
        'id': 'run',
        'onMessage': note,
        'onError': [note, note],
      };
      expect(ActionDefinition.fromJson(json).toJson(), json);
    });

    test('the flat alias keeps its payload and callbacks', () {
      final sent = ActionDefinition.fromJson({
        'type': 'channel.send',
        'channel': 'c',
        'payload': ['a', 1],
        'onError': note,
      });
      expect(sent.toJson(), {
        'type': 'channel',
        'action': 'send',
        'channel': 'c',
        'data': ['a', 1],
        'onError': note,
      });
    });

    test('a prefixed operation and `data` are read as the same action', () {
      final a = ActionDefinition.fromJson({
        'type': 'channel',
        'action': 'channel.send',
        'channel': 'c',
        'data': {'x': 1},
      });
      final b = ActionDefinition.fromJson({
        'type': 'channel',
        'action': 'send',
        'channel': 'c',
        'payload': {'x': 1},
      });
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(ActionDefinition.fromConfig(a.toConfig()), a);
    });
  });

  group('channel definitions', () {
    test('a source\'s own params stay nested', () {
      final json = {
        'type': 'client.mcpStream',
        'params': {
          'uri': 'ble://scan',
          'params': {'minRssi': -70},
        },
        'onMessage': note,
      };
      final read = ChannelDefinition.fromJson(json);
      expect(read.toJson(), json);
      expect(read, ChannelDefinition.fromJson(read.toJson()));
    });

    test('lifecycle.autoStart starts the channel', () {
      final json = {
        'type': 'client.watchFile',
        'params': {'path': './c'},
        'lifecycle': {'autoStart': true, 'autoDispose': true},
      };
      final read = ChannelDefinition.fromJson(json);
      expect(read.autoStart, isTrue);
      expect(read.toJson(), json);
    });

    test('the flat spelling is written in the canonical one', () {
      final read = ChannelDefinition.fromJson({
        'type': 'client.poll',
        'action': {'type': 'tool', 'tool': 't'},
        'interval': 1000,
        'statePath': 's',
        'autoStart': true,
        'autoDispose': true,
      });
      expect(read.toJson(), {
        'type': 'client.poll',
        'params': {
          'interval': 1000,
          'action': {'type': 'tool', 'tool': 't'},
        },
        'binding': 's',
        'lifecycle': {'autoDispose': true, 'autoStart': true},
      });
    });

    test('a poll of an action the typed family does not model is kept', () {
      final json = {
        'type': 'client.poll',
        'params': {
          'action': {'type': 'vendor.tick', 'name': 'tick'},
          'interval': 1000,
        },
      };
      final read = ChannelDefinition.fromJson(json);
      expect(read.action, isNull);
      expect(read.toJson(), json);
    });
  });

  group('the action registry', () {
    test('takes the canonical shape', () {
      final action = {
        'type': 'channel',
        'action': 'start',
        'channel': 'c',
        'onMessage': note,
      };
      expect(ActionSpecRegistry.validateAction(action), action);
      expect(
          () => ActionSpecRegistry.validateAction(
              {'type': 'channel', 'action': 'open', 'channel': 'c'}),
          throwsException);
    });

    test('names what is sent `data`', () {
      for (final type in const [
        {'type': 'channel', 'action': 'send'},
        {'type': 'channel.send'},
      ]) {
        final send = {...type, 'channel': 'c'};
        expect(() => ActionSpecRegistry.validateAction(send), throwsException);
        for (final key in const ['payload', 'data', 'message']) {
          expect(
              ActionSpecRegistry.validateAction({...send, key: 1})['data'],
              1);
        }
      }
    });
  });
}
