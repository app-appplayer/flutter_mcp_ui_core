/// MCP UI DSL widget validator — a thin wrapper around the code-generated
/// JSON Schema (`widgets_schema.g.dart`) produced by
/// `tools/spec_codegen/bin/spec_codegen.dart`.
///
/// Callers feed a raw widget DSL value (the `content` / page tree — anything
/// expected to conform to the `Widget` union in the registry) and receive a
/// [WidgetValidationResult] describing any issues. Runtime packages hook this
/// into their initialisation path so non-conformant DSL is rejected before it
/// reaches rendering.

import 'dart:convert';

import 'package:json_schema/json_schema.dart';

import 'widgets_schema.g.dart';

/// Lazily-parsed singleton; parsing the schema is comparatively expensive so
/// we avoid doing it more than once per process.
JsonSchema? _cachedSchema;

JsonSchema _schema() {
  return _cachedSchema ??= JsonSchema.create(mcpUiDslWidgetsSchemaJson);
}

class WidgetValidationError {
  WidgetValidationError({required this.path, required this.message});

  /// JSON-Pointer-like path into the input value, e.g. `#/child/padding`.
  final String path;
  final String message;

  @override
  String toString() => '$path: $message';
}

class WidgetValidationResult {
  WidgetValidationResult(this.errors, {this.warnings = const []});

  final List<WidgetValidationError> errors;

  /// What the widget says that a runtime draws in another way than written:
  /// a value the spec gives a fallback for. A document with warnings alone
  /// is valid.
  final List<WidgetValidationError> warnings;

  bool get isValid => errors.isEmpty;

  @override
  String toString() {
    if (isValid) return 'WidgetValidationResult(ok)';
    final lines = errors.map((e) => '  - $e').join('\n');
    return 'WidgetValidationResult(${errors.length} error(s)):\n$lines';
  }
}

/// Validates [widget] against the generated widget registry schema.
///
/// Returns a [WidgetValidationResult]; callers decide whether to throw or
/// surface a warning. Passing `null` or a non-map value returns a single
/// error; the schema's root is the `Widget` union so a map is required.
WidgetValidationResult validateMcpUiDslWidget(Object? widget) {
  if (widget == null) {
    return WidgetValidationResult([
      WidgetValidationError(path: '#', message: 'Widget value is null'),
    ]);
  }
  if (widget is! Map<String, dynamic>) {
    return WidgetValidationResult([
      WidgetValidationError(
        path: '#',
        message: 'Widget must be a JSON object (got ${widget.runtimeType})',
      ),
    ]);
  }
  final warnings = <WidgetValidationError>[];
  final schema = _schema();
  final result = schema.validate(_withFallbacks(widget, '#', warnings));
  if (result.isValid) {
    return WidgetValidationResult(const [], warnings: warnings);
  }
  return WidgetValidationResult(warnings: warnings, [
    for (final e in result.errors)
      WidgetValidationError(
        path: _pointer(e.instancePath),
        message: e.message,
      ),
  ]);
}

/// The properties whose unknown values have a fallback instead of being an
/// error: an unknown `language` or `theme` of a code editor is `plaintext`
/// or `vsLight`, with a warning (10 §10.14).
const Map<String, String> _editorFallbacks = {
  'language': 'plaintext',
  'theme': 'vsLight',
};

/// [node] with every such value replaced by its fallback, and one of
/// [warnings] for each. A node with none is returned as it is.
Object? _withFallbacks(
    Object? node, String path, List<WidgetValidationError> warnings) {
  if (node is List) {
    List<Object?>? copy;
    for (var i = 0; i < node.length; i++) {
      final value = _withFallbacks(node[i], '$path/$i', warnings);
      if (!identical(value, node[i])) (copy ??= List.of(node))[i] = value;
    }
    return copy ?? node;
  }
  if (node is! Map<String, dynamic>) return node;

  final isEditor = node['type'] == 'codeEditor' || node['type'] == 'code';
  Map<String, dynamic>? copy;
  for (final entry in node.entries) {
    final at = '$path/${entry.key}';
    final fallback = isEditor ? _editorFallbacks[entry.key] : null;
    final value = fallback == null
        ? _withFallbacks(entry.value, at, warnings)
        : _knownOr(fallback, entry.key, entry.value, at, warnings);
    if (!identical(value, entry.value)) {
      (copy ??= Map.of(node))[entry.key] = value;
    }
  }
  return copy ?? node;
}

Object? _knownOr(String fallback, String property, Object? value, String path,
    List<WidgetValidationError> warnings) {
  // One value per form factor (§14.2).
  if (value is Map<String, dynamic>) {
    return {
      for (final entry in value.entries)
        entry.key: _knownOr(fallback, property, entry.value,
            '$path/${entry.key}', warnings),
    };
  }
  if (value is! String ||
      value.contains('{{') ||
      _editorValues(property).contains(value)) {
    return value;
  }
  warnings.add(WidgetValidationError(
    path: path,
    message: '"$value" is not a known $property; $fallback is used',
  ));
  return fallback;
}

final Map<String, Set<String>> _editorEnums = {};

/// The values the schema lists for [property] of `codeEditor`.
Set<String> _editorValues(String property) =>
    _editorEnums[property] ??= _enumsIn((((jsonDecode(mcpUiDslWidgetsSchemaJson)
            as Map)[r'$defs'] as Map)['codeEditor'] as Map)['properties']
        [property]);

Set<String> _enumsIn(Object? schema) {
  final out = <String>{};
  void walk(Object? node) {
    if (node is Map) {
      if (node['type'] == 'string' && node['enum'] is List) {
        out.addAll((node['enum'] as List).whereType<String>());
      }
      node.values.forEach(walk);
    } else if (node is List) {
      node.forEach(walk);
    }
  }

  walk(schema);
  return out;
}

// `instancePath` is nullable in json_schema before 5.2.1 and non-null after;
// reading it through a nullable parameter compiles against both.
String _pointer(String? path) => path == null || path.isEmpty ? '#' : '#$path';

/// Every `type` value the spec's widget registry accepts, aliases included.
///
/// A host that registers extension widgets needs to tell its own additions
/// apart from the spec's set — `registerWidget` invites extensions, and a
/// validator that cannot distinguish them ends up calling a host's own widget
/// a malformed document.
Set<String> get mcpUiDslWidgetTypes => _widgetTypes ??= _collectWidgetTypes();
Set<String>? _widgetTypes;

/// Whether [type] is a widget type this spec defines.
bool isMcpUiDslWidgetType(String type) => mcpUiDslWidgetTypes.contains(type);

Set<String> _collectWidgetTypes() {
  final decoded = jsonDecode(mcpUiDslWidgetsSchemaJson) as Map<String, dynamic>;
  final defs = decoded[r'$defs'] as Map<String, dynamic>? ?? const {};
  final out = <String>{};
  for (final entry in defs.entries) {
    final def = entry.value;
    if (def is! Map<String, dynamic>) continue;
    final props = def['properties'];
    if (props is! Map<String, dynamic>) continue;
    final typeProp = props['type'];
    if (typeProp is! Map<String, dynamic>) continue;
    final values = typeProp['enum'];
    if (values is! List) continue;
    // `$defs` also holds primitives whose `type` property is an enum
    // (`Gradient`, `Action`); a widget's enum always contains its own name.
    if (!values.contains(entry.key)) continue;
    for (final v in values) {
      if (v is String) out.add(v);
    }
  }
  return out;
}
