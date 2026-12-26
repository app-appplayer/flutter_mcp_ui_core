import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('what a permissions declaration does not read', () {
    test('every spelling the specification shows is read whole', () {
      expect(
          PermissionsConfig.problems({
            'file': {
              'read': {
                'paths': ['./data'],
                'requestTiming': 'upfront',
              },
              'write': {
                'paths': ['./out'],
                'maxSize': '10MB',
              },
            },
            'network': {
              'http': {
                'domains': ['api.example.com'],
              },
              'websocket': {
                'domains': ['ws.example.com'],
              },
            },
            'system': {
              'info': ['platform'],
              'exec': {
                'commands': ['ls'],
              },
              'clipboard': true,
              'notification': {'requestTiming': 'contextual'},
            },
          }),
          isEmpty);
      expect(
          PermissionsConfig.problems({
            'file.read': {
              'allowedPaths': ['/a'],
            },
            'network.http': {
              'allowedDomains': ['a.example'],
            },
            'system.info': true,
            'fileWrite': {
              'allowedPaths': ['/a'],
            },
            'shell': {
              'allowedCommands': ['ls'],
            },
            'clipboard': true,
            'systemInfo': ['platform'],
          }),
          isEmpty);
      expect(PermissionsConfig.problems(null), isEmpty);
    });

    test('a group written as a list is named', () {
      final problems = PermissionsConfig.problems({
        'network': ['http'],
      });
      expect(problems.single.path, 'permissions.network');
      expect(problems.single.message, contains('a list'));
    });

    test('a category that needs settings and has none is named', () {
      final problems = PermissionsConfig.problems({
        'file': {'read': true},
        'http': ['api.example.com'],
      });
      expect(problems, hasLength(2));
      expect(problems[0].path, 'permissions.file.read');
      expect(problems[1].path, 'permissions.http');
    });

    test('an unknown name and an unknown timing are named', () {
      final problems = PermissionsConfig.problems({
        'camera': true,
        'system': {'bluetooth': true},
        'file.read': {
          'paths': ['/a'],
          'requestTiming': 'whenever',
        },
      });
      expect(problems, hasLength(3));
      expect(problems[0].path, 'permissions.camera');
      expect(problems[1].path, 'permissions.system.bluetooth');
      expect(problems[2].path, 'permissions.file.read.requestTiming');
    });

    test('a declaration that is not an object is named', () {
      expect(PermissionsConfig.problems(['file.read']).single.path,
          'permissions');
    });

    test('the validator reports them as warnings and still accepts', () {
      final result = const DefinitionValidator().validatePage({
        'type': 'page',
        'permissions': {
          'network': ['http'],
        },
        'content': {'type': 'text', 'value': 'x'},
      });
      final warning = result.errors.singleWhere(
          (e) => e.code == 'UNREAD_PERMISSION_DECLARATION');
      expect(warning.severity, ValidationSeverity.warning);
      expect(warning.path, 'permissions.network');
    });
  });
}
