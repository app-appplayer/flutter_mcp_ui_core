// An unknown `language` or `theme` of a code editor has a fallback and is a
// warning, not an error (spec 10 §10.14).

import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> editor(Map<String, dynamic> properties) =>
      {'type': 'codeEditor', 'code': 'x', ...properties};

  test('an unknown name is valid and warned about', () {
    final result = validateMcpUiDslWidget(
        editor({'language': 'cobol', 'theme': 'neon'}));
    expect(result.isValid, isTrue, reason: '$result');
    expect(result.warnings.map((w) => w.path), ['#/language', '#/theme']);
    expect(result.warnings.first.message, contains('plaintext'));
    expect(result.warnings.last.message, contains('vsLight'));
  });

  test('wherever the editor stands, and per form factor', () {
    final result = validateMcpUiDslWidget({
      'type': 'linear',
      'direction': 'vertical',
      'children': [
        editor({
          'theme': {'compact': 'neon', 'default': 'github'},
        }),
      ],
    });
    expect(result.isValid, isTrue, reason: '$result');
    expect(result.warnings.single.path, '#/children/0/theme/compact');
  });

  test('a known name and a binding are not warned about', () {
    final result = validateMcpUiDslWidget(
        editor({'language': 'dart', 'theme': '{{app.theme}}'}));
    expect(result.isValid, isTrue, reason: '$result');
    expect(result.warnings, isEmpty);
  });

  test('a value that is no name at all stays an error', () {
    expect(validateMcpUiDslWidget(editor({'theme': 5})).isValid, isFalse);
  });

  test('the widget is not written to', () {
    final widget = editor({'theme': 'neon'});
    validateMcpUiDslWidget(widget);
    expect(widget['theme'], 'neon');
  });
}
