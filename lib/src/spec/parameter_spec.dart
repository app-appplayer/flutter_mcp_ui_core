/// Represents a parameter specification for widgets and actions
class ParameterSpec {
  final String name;
  final Type type;
  final bool required;
  final dynamic defaultValue;
  final List<String>? allowedValues;
  final String? description;

  /// Other names a document may write this parameter under.
  final List<String> aliases;

  const ParameterSpec({
    required this.name,
    required this.type,
    this.required = false,
    this.defaultValue,
    this.allowedValues,
    this.description,
    this.aliases = const [],
  });

  /// Whether [value] may be written for this parameter: any value where none
  /// are enumerated, one of [allowedValues] where they are, and a binding in
  /// either case — what it resolves to is known only when it is read.
  bool accepts(Object? value) =>
      allowedValues == null || allowedValues!.contains(value) || isBound(value);

  /// Whether [value] is resolved when it is read: a string holding a
  /// `{{…}}` expression, or the object form `{"binding": path}`.
  static bool isBound(Object? value) =>
      value is String && _expression.hasMatch(value) ||
      value is Map && value['binding'] is String && !value.containsKey('type');

  /// Whether [value], with its bindings resolved, is of the declared [type].
  /// A number may arrive as the text of one.
  bool isOfType(Object value) => switch (type) {
        const (String) => value is String,
        const (bool) => value is bool,
        const (int) || const (double) || const (num) =>
          value is num || value is String && num.tryParse(value.trim()) != null,
        const (List) => value is List,
        const (Map) => value is Map,
        _ => true,
      };

  /// The declared [type] in words, for a message.
  String get typeWords => switch (type) {
        const (String) => 'a string',
        const (bool) => 'true or false',
        const (int) || const (double) || const (num) => 'a number',
        const (List) => 'a list',
        const (Map) => 'an object',
        _ => 'a value',
      };

  static final RegExp _expression = RegExp(r'\{\{[\s\S]*\}\}');
}