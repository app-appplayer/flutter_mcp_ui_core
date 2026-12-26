import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('requestTiming (08 §8.4.2)', () {
    test('is read from each category object', () {
      final config = PermissionsConfig.fromJson({
        'file': {
          'read': {
            'paths': ['./data'],
            'requestTiming': 'upfront',
          },
        },
        'network': {
          'http': {
            'domains': ['api.example.com'],
            'requestTiming': 'contextual',
          },
        },
        'system': {
          'clipboard': {'requestTiming': 'upfront'},
          'notification': true,
          'info': {
            'items': ['platform'],
            'requestTiming': 'upfront',
          },
        },
      });

      expect(config.upfront, [
        PermissionCategories.fileRead,
        PermissionCategories.clipboard,
        PermissionCategories.systemInfo,
      ]);
      expect(config.timingOf(PermissionCategories.http),
          PermissionRequestTiming.contextual);
      expect(config.timingOf(PermissionCategories.notification),
          PermissionRequestTiming.justInTime);
      expect(config.clipboard, isTrue);
      expect(config.systemInfo, isTrue);
      expect(config.systemInfoItems, ['platform']);
    });

    test('an unknown word and an absent field read as just in time', () {
      final config = PermissionsConfig.fromJson({
        'file.read': {
          'paths': ['./data'],
          'requestTiming': 'whenever',
        },
        'http': {
          'domains': ['api.example.com'],
        },
      });

      expect(config.upfront, isEmpty);
      expect(config.timingOf(PermissionCategories.fileRead),
          PermissionRequestTiming.justInTime);
    });

    test('follows the declaration each category came from', () {
      final application = PermissionsConfig.fromJson({
        'file.read': {
          'paths': ['./app'],
          'requestTiming': 'upfront',
        },
        'system.clipboard': {'requestTiming': 'upfront'},
      });
      final page = PermissionsConfig.fromJson({
        'file.read': {
          'paths': ['./page'],
        },
      });

      final inEffect = PermissionsConfig.inEffect(application, page)!;
      expect(inEffect.upfront, [PermissionCategories.clipboard]);
    });
  });
}
