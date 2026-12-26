import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';

void main() {
  // TC-049: ClientResourceSchemes constants
  group('TC-049: ClientResourceSchemes constants', () {
    test('Normal: protocol constant defined', () {
      expect(ClientResourceSchemes.protocol, equals('client://'));
    });

    test('Normal: file scheme constant defined', () {
      expect(ClientResourceSchemes.file, equals('client://file'));
      expect(ClientResourceSchemes.file, startsWith(ClientResourceSchemes.protocol));
    });

    test('Normal: workspace scheme constant defined', () {
      expect(ClientResourceSchemes.workspace, equals('client://workspace'));
      expect(ClientResourceSchemes.workspace, startsWith(ClientResourceSchemes.protocol));
    });

    test('Normal: temp scheme constant defined', () {
      expect(ClientResourceSchemes.temp, equals('client://temp'));
      expect(ClientResourceSchemes.temp, startsWith(ClientResourceSchemes.protocol));
    });

    test('Normal: cache scheme constant defined', () {
      expect(ClientResourceSchemes.cache, equals('client://cache'));
      expect(ClientResourceSchemes.cache, startsWith(ClientResourceSchemes.protocol));
    });

    test('Normal: all 5 scheme constants are distinct', () {
      final schemes = {
        ClientResourceSchemes.protocol,
        ClientResourceSchemes.file,
        ClientResourceSchemes.workspace,
        ClientResourceSchemes.temp,
        ClientResourceSchemes.cache,
      };
      expect(schemes.length, equals(5));
    });
  });

  // ChannelActionTypes constants
  group('ChannelActionTypes constants', () {
    test('Normal: all 5 channel action types defined', () {
      expect(ChannelActionTypes.start, equals('channel.start'));
      expect(ChannelActionTypes.stop, equals('channel.stop'));
      expect(ChannelActionTypes.toggle, equals('channel.toggle'));
      expect(ChannelActionTypes.restart, equals('channel.restart'));
      expect(ChannelActionTypes.send, equals('channel.send'));
    });

    test('Normal: all list contains all types', () {
      expect(ChannelActionTypes.all, containsAll([
        'channel.start', 'channel.stop', 'channel.toggle',
        'channel.restart', 'channel.send',
      ]));
      expect(ChannelActionTypes.all.length, equals(5));
    });

    test('Normal: isChannelAction recognizes valid types', () {
      expect(ChannelActionTypes.isChannelAction('channel.start'), isTrue);
      expect(ChannelActionTypes.isChannelAction('channel.stop'), isTrue);
      expect(ChannelActionTypes.isChannelAction('channel.custom'), isTrue);
    });

    test('Boundary: isChannelAction rejects non-channel types', () {
      expect(ChannelActionTypes.isChannelAction('state'), isFalse);
      expect(ChannelActionTypes.isChannelAction('tool'), isFalse);
      expect(ChannelActionTypes.isChannelAction(null), isFalse);
    });
  });

  // MCPUIDSLVersion constants
  group('MCPUIDSLVersion constants', () {
    test('Normal: current version is 1.5', () {
      expect(MCPUIDSLVersion.current, equals('1.5'));
    });

    test('Normal: minimum version is 1.0 (spec §1.7.1 default)', () {
      expect(MCPUIDSLVersion.minimum, equals('1.0'));
    });

    test('Normal: every declarable DSL version is supported', () {
      expect(MCPUIDSLVersion.supported,
          equals(['1.0', '1.1', '1.2', '1.3', '1.4', '1.5']));
    });

    test('Normal: isCompatible works for 2-part and 3-part forms', () {
      for (final v in [
        '1.0',
        '1.1.0',
        '1.2',
        '1.3',
        '1.3.5',
        '1.4.0',
        '1.5'
      ]) {
        expect(MCPUIDSLVersion.isCompatible(v), isTrue, reason: v);
      }
    });

    test('Boundary: isCompatible rejects other majors and later minors', () {
      expect(MCPUIDSLVersion.isCompatible('0.3.0'), isFalse);
      expect(MCPUIDSLVersion.isCompatible('1.6'), isFalse);
      expect(MCPUIDSLVersion.isCompatible('2.0.0'), isFalse);
    });

    test('Normal: resolve keeps every declared DSL version', () {
      expect(MCPUIDSLVersion.resolve('1.0'), equals('1.0'));
      expect(MCPUIDSLVersion.resolve('1.0.0'), equals('1.0'));
      expect(MCPUIDSLVersion.resolve('1.1'), equals('1.1'));
      expect(MCPUIDSLVersion.resolve('1.2.0'), equals('1.2'));
      expect(MCPUIDSLVersion.resolve('1.3'), equals('1.3'));
      expect(MCPUIDSLVersion.resolve('1.4'), equals('1.4'));
      expect(MCPUIDSLVersion.resolve(' 1.4 '), equals('1.4'));
      expect(MCPUIDSLVersion.resolve('1.5'), equals('1.5'));
    });

    test('Normal: omitted or unrecognised stamps resolve to 1.0', () {
      expect(MCPUIDSLVersion.resolve(null), equals('1.0'));
      expect(MCPUIDSLVersion.resolve(123), equals('1.0'));
      // An application's release number is not a DSL version.
      expect(MCPUIDSLVersion.resolve('0.3.0'), equals('1.0'));
      expect(MCPUIDSLVersion.resolve('2.0'), equals('1.0'));
      expect(MCPUIDSLVersion.resolve('9.9'), equals('1.0'));
      expect(MCPUIDSLVersion.resolve('latest'), equals('1.0'));
      expect(MCPUIDSLVersion.resolve(''), equals('1.0'));
    });

    test('Boundary: a later minor resolves to current (§1.7.2)', () {
      expect(MCPUIDSLVersion.resolve('1.6'), equals('1.5'));
      expect(MCPUIDSLVersion.resolve('1.12.0'), equals('1.5'));
    });

    test('Normal: changelog names every supported version', () {
      expect(MCPUIDSLVersion.changelog.keys.toList(),
          equals(MCPUIDSLVersion.supported));
    });

    test('Normal: getLatestCompatible returns current', () {
      expect(MCPUIDSLVersion.getLatestCompatible(), equals(MCPUIDSLVersion.current));
    });
  });
}
