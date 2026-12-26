import 'package:meta/meta.dart';

import '../utils/json_equals.dart';
import 'action_definition.dart';

/// v1.1: Strongly-typed channel definition for bidirectional communication
///
/// Declares a bidirectional communication channel of a page or an
/// application (08 §8.6.1). Channels provide continuous data flow between
/// client and server.
@immutable
class ChannelDefinition {
  /// Channel type: 'client.watchFile', 'client.watchDirectory',
  /// 'client.systemMonitor', 'client.poll', 'client.websocket',
  /// 'client.mcpStream', or one the host takes itself
  final String type;

  /// Type-specific parameters
  final Map<String, dynamic>? params;

  /// State binding path for channel data
  final String? binding;

  /// The action a `client.poll` channel runs on each tick, where it is one
  /// [ActionDefinition] models. `params['action']` holds what the document
  /// wrote there, whatever its type.
  final ActionDefinition? action;

  /// The server tool a `client.poll` channel calls on each tick
  final String? tool;

  /// Whether the channel starts automatically on page load
  final bool autoStart;

  /// The rest of the lifecycle configuration (08 §8.6.5): `autoDispose`,
  /// `restartOnError` and the restart limits
  final Map<String, dynamic>? lifecycle;

  /// Backpressure configuration for high-frequency channels
  final Map<String, dynamic>? backpressure;

  /// The callbacks of the channel (08 §8.6.4). Each holds an action, or a
  /// list of actions, as the document writes it.
  final Object? onMessage;
  final Object? onConnect;
  final Object? onDisconnect;
  final Object? onError;

  const ChannelDefinition({
    required this.type,
    this.params,
    this.binding,
    this.action,
    this.tool,
    this.autoStart = false,
    this.lifecycle,
    this.backpressure,
    this.onMessage,
    this.onConnect,
    this.onDisconnect,
    this.onError,
  });

  /// The fields of the definition itself. Any other field beside `type` is
  /// a parameter of the channel's type, written without `params`.
  static const Set<String> _own = {
    'type',
    'params',
    'binding',
    'statePath',
    'action',
    'tool',
    'autoStart',
    'autoDispose',
    'lifecycle',
    'backpressure',
    'onMessage',
    'onData',
    'onConnect',
    'onDisconnect',
    'onError',
  };

  /// Create from JSON
  ///
  /// ```json
  /// {
  ///   "type": "client.watchFile",
  ///   "params": { "path": "./config.json", "events": ["change"] },
  ///   "lifecycle": { "autoStart": true }
  /// }
  /// ```
  ///
  /// The flat spelling, with the parameters, `autoStart` and `autoDispose`
  /// beside `type`, reads the same.
  factory ChannelDefinition.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? object(Object? value) =>
        value is Map ? Map<String, dynamic>.from(value) : null;

    final params = <String, dynamic>{
      for (final entry in json.entries)
        if (!_own.contains(entry.key)) entry.key: entry.value,
      ...?object(json['params']),
    };
    // `url` beside the type stands for `params.url`, which is the one used
    // where both are written (08 §8.6.1); it is read with the flat fields.
    final written = params['action'] ?? json['action'];
    final action = _modelled(written);
    if (written != null) params['action'] = written;

    final lifecycle = <String, dynamic>{
      if (json['autoDispose'] != null) 'autoDispose': json['autoDispose'],
      ...?object(json['lifecycle']),
    };
    final autoStart = lifecycle['autoStart'] ?? json['autoStart'];
    if (autoStart is bool) lifecycle.remove('autoStart');

    return ChannelDefinition(
      type: json['type'] as String,
      params: params.isNotEmpty ? params : null,
      binding: (json['binding'] ?? json['statePath']) as String?,
      action: action,
      tool: switch (json['tool'] ?? params['tool']) {
        final String tool => tool,
        _ => null,
      },
      autoStart: autoStart == true,
      lifecycle: lifecycle.isNotEmpty ? lifecycle : null,
      backpressure: object(json['backpressure']),
      onMessage: json['onMessage'] ?? json['onData'],
      onConnect: json['onConnect'],
      onDisconnect: json['onDisconnect'],
      onError: json['onError'],
    );
  }

  /// [written] as a typed action; null for one the typed family does not
  /// model, which stays readable in [params].
  static ActionDefinition? _modelled(Object? written) {
    if (written is! Map) return null;
    try {
      return ActionDefinition.fromJson(Map<String, dynamic>.from(written));
    } on ArgumentError {
      return null;
    }
  }

  /// Convert to JSON, in the shape of 08 §8.6.1: the parameters under
  /// `params`, `autoStart` under `lifecycle`.
  Map<String, dynamic> toJson() {
    final parameters = {
      ...?params,
      if (action != null && params?['action'] == null)
        'action': action!.toJson(),
    };
    final cycle = {
      ...?lifecycle,
      if (autoStart) 'autoStart': true,
    };
    return {
      'type': type,
      if (parameters.isNotEmpty) 'params': parameters,
      if (binding != null) 'binding': binding,
      if (tool != null) 'tool': tool,
      if (cycle.isNotEmpty) 'lifecycle': cycle,
      if (backpressure != null) 'backpressure': backpressure,
      if (onMessage != null) 'onMessage': onMessage,
      if (onConnect != null) 'onConnect': onConnect,
      if (onDisconnect != null) 'onDisconnect': onDisconnect,
      if (onError != null) 'onError': onError,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChannelDefinition &&
          runtimeType == other.runtimeType &&
          jsonEquals(toJson(), other.toJson());

  @override
  int get hashCode => Object.hash(type, binding, tool, autoStart);

  @override
  String toString() =>
      'ChannelDefinition(type: $type, binding: $binding, autoStart: $autoStart)';
}
