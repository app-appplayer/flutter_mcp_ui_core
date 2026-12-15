// `theme.enforce`, `i18n.locale` and `i18n.enforce` (spec 05 §5.1,
// 12 §12.1.1, 06 §6.11.5) survive a parse and a write — a model that drops
// them turns an enforcing document into one that enforces nothing.

import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('theme.enforce', () {
    test('is read, written, and absent when false', () {
      final enforced =
          ThemeDefinition.fromJson({'mode': 'light', 'enforce': true});
      expect(enforced.enforce, isTrue);
      expect(enforced.toJson()['enforce'], isTrue);

      final plain = ThemeDefinition.fromJson({'mode': 'light'});
      expect(plain.enforce, isFalse);
      expect(plain.toJson().containsKey('enforce'), isFalse);
    });

    test('a mode variant merged over the base keeps the base\'s setting', () {
      final base = ThemeDefinition.fromJson({
        'mode': 'system',
        'enforce': true,
        'dark': {'mode': 'dark'},
      });
      expect(base.merge(base.dark!).enforce, isTrue);
    });
  });

  group('i18n.locale and i18n.enforce', () {
    Map<String, dynamic> app(Map<String, dynamic> i18n) => {
          'type': 'application',
          'title': 'A',
          'version': '1.4',
          'routes': <String, dynamic>{},
          'i18n': i18n,
        };

    test('a literal locale and enforce round-trip', () {
      final def = ApplicationDefinition.fromJson(
          app({'defaultLocale': 'en', 'locale': 'ko', 'enforce': true}));
      expect(def.locale, 'ko');
      expect(def.enforceI18n, isTrue);

      final i18n = def.toJson()['i18n'] as Map<String, dynamic>;
      expect(i18n['locale'], 'ko');
      expect(i18n['enforce'], isTrue);
    });

    test('a bound locale is kept as written', () {
      final def = ApplicationDefinition.fromJson(
          app({'defaultLocale': 'en', 'locale': '{{app.language}}'}));
      expect(def.locale, '{{app.language}}');
      expect(def.enforceI18n, isFalse);
      final i18n = def.toJson()['i18n'] as Map<String, dynamic>;
      expect(i18n.containsKey('enforce'), isFalse);
    });

    test('copyWith carries both', () {
      final def = ApplicationDefinition.fromJson(app({'defaultLocale': 'en'}))
          .copyWith(locale: 'ja', enforceI18n: true);
      expect(def.locale, 'ja');
      expect(def.enforceI18n, isTrue);
    });
  });
}
