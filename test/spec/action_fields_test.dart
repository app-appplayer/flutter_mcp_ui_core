import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// A value of the shape [spec] declares.
Object _sample(ParameterSpec spec) {
  if (spec.name == 'interval') return 1000;
  if (spec.name == 'dialog') {
    return {
      'type': 'customDialog',
      'content': {'type': 'text', 'content': 'x'},
      'width': 320,
      'onClose': _callback,
    };
  }
  if (spec.name == 'action' && spec.type == Map) {
    return {'label': 'Undo', 'onTap': _callback};
  }
  if (spec.name == 'loading') return {'binding': 'busy', 'text': 'x'};
  if (spec.allowedValues case final values?) {
    // A dotted operation is an alias, written as the bare one.
    return values.lastWhere((value) => !value.contains('.'));
  }
  return switch (spec.type) {
    const (String) => 'text',
    const (bool) => true,
    const (int) => 7,
    const (double) || const (num) => 1.5,
    const (List) => spec.name == 'actions' ? [_callback] : ['file.read'],
    const (Map) => _isAction(spec.name) ? _callback : {'k': 1},
    _ => _isAction(spec.name) ? _callback : 'value',
  };
}

bool _isAction(String name) =>
    name == 'then' || name == 'else' || RegExp('^on[A-Z]').hasMatch(name);

const _callback = {'type': 'sound.play', 'source': 'bundle://a.mp3'};

/// Every parameter [type] declares, each with a value unlike its default.
Map<String, dynamic> _full(String type) {
  final spec = ActionSpecRegistry.getActionSpec(type)!;
  return {
    for (final parameter in spec.parameters.values)
      parameter.name: parameter.name == 'type'
          ? type
          : parameter.defaultValue == true
              ? false
              : _sample(parameter),
  };
}

void main() {
  // Older spellings, written as `sequential` and as `value`.
  const older = {'parallel', 'amount'};

  group('an action keeps every field the registry declares', () {
    for (final type in ActionSpecRegistry.allActionTypes) {
      test(type, () {
        final json = _full(type);
        expect(ActionSpecRegistry.validateAction(json), json);

        if (type == 'batch') json['sequential'] = false;
        final definition = ActionDefinition.fromJson(json);
        final written = definition.toJson();
        // Client parameters are written under `params`, and a dotted channel
        // or permission type as its grouped form.
        final flat = {...written, if (written['params'] is Map) ...written['params'] as Map};
        for (final name in json.keys) {
          if (name == 'type' || older.contains(name)) continue;
          expect(flat, containsPair(name, json[name]), reason: name);
        }

        expect(ActionDefinition.fromJson(written), definition);
        expect(ActionDefinition.fromConfig(definition.toConfig()).toJson(),
            written);
      });
    }
  });

  test('an animation names a ready-made one, or a property and its end', () {
    Map<String, dynamic> of(Map<String, dynamic> fields) =>
        ActionSpecRegistry.validateAction(
            {'type': 'animation', 'target': 'a', ...fields});
    expect(of({'animation': 'fadeIn'})['animation'], 'fadeIn');
    expect(of({'property': 'opacity', 'to': 0})['to'], 0);
    expect(() => of({'property': 'opacity'}), throwsException);
    expect(() => of({}), throwsException);
  });

  test('older names are read under the declared one', () {
    expect(
        ActionSpecRegistry.validateAction(
            {'type': 'permission.revoke', 'permission': 'file.read'}),
        {
          'type': 'permission.revoke',
          'permissions': ['file.read'],
        });
    expect(DialogButton.fromJson({'label': 'OK', 'action': 'close'}).toJson(),
        {'label': 'OK', 'onTap': 'close'});
    expect(
        NotificationAction.fromJson({'label': 'Undo', 'click': _callback})
            .toJson(),
        {'label': 'Undo', 'onTap': _callback});
  });

  test('a client action keeps its confirmation and callbacks', () {
    final json = {
      'type': 'client.exec',
      'command': 'ls',
      'timeout': 1000,
      'confirmMessage': 'Run it?',
      'requireConfirmation': true,
      'onSuccess': _callback,
      'onError': _callback,
    };
    expect(ActionSpecRegistry.validateAction(json), json);
  });

  test('a type outside the language is refused', () {
    expect(() => ActionDefinition.fromJson({'type': 'vendor.tick'}),
        throwsArgumentError);
  });
}
