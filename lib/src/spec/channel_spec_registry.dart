import 'parameter_spec.dart';

/// One channel type (MCP UI DSL 08 §8.6.2).
class ChannelSpec {
  final String type;
  final String description;
  final Map<String, ParameterSpec> parameters;

  /// The permission category the channel runs under; null for one that
  /// reaches nothing of the person's.
  final String? category;

  /// Whether `send` reaches the other end.
  final bool sends;

  const ChannelSpec({
    required this.type,
    required this.description,
    required this.parameters,
    this.category,
    this.sends = false,
  });

  /// The parameters the channel cannot start without.
  Iterable<ParameterSpec> get required =>
      parameters.values.where((parameter) => parameter.required);
}

/// The channel types a document may declare, with their parameters. A host
/// may take further types itself; those are not listed here.
abstract final class ChannelSpecRegistry {
  static const ParameterSpec _path = ParameterSpec(
    name: 'path',
    type: String,
    required: true,
    description: 'What is watched',
  );

  static const ParameterSpec _events = ParameterSpec(
    name: 'events',
    type: List,
    description: 'The changes reported: change, create, modify, delete, '
        'rename. Every change where it is left out',
  );

  static const ParameterSpec _interval = ParameterSpec(
    name: 'interval',
    type: int,
    description: 'Milliseconds between two messages',
  );

  static const Map<String, ChannelSpec> channels = {
    'client.watchFile': ChannelSpec(
      type: 'client.watchFile',
      description: 'Watch a file for changes',
      category: 'file.read',
      parameters: {'path': _path, 'events': _events},
    ),
    'client.watchDirectory': ChannelSpec(
      type: 'client.watchDirectory',
      description: 'Watch a directory tree',
      category: 'file.read',
      parameters: {
        'path': _path,
        'pattern': ParameterSpec(
          name: 'pattern',
          type: String,
          description: 'Glob a changed path matches to be reported',
        ),
        'recursive': ParameterSpec(
          name: 'recursive',
          type: bool,
          description: 'Watch the directories below as well',
        ),
        'events': _events,
      },
    ),
    'client.systemMonitor': ChannelSpec(
      type: 'client.systemMonitor',
      description: 'Stream system metrics',
      category: 'system.info',
      parameters: {
        'metrics': ParameterSpec(
          name: 'metrics',
          type: List,
          description: 'The metrics each message carries',
        ),
        'interval': _interval,
      },
    ),
    'client.poll': ChannelSpec(
      type: 'client.poll',
      description: 'Run an action, or call a tool, at an interval',
      parameters: {
        'action': ParameterSpec(
          name: 'action',
          type: dynamic,
          description: 'The action run on each tick',
        ),
        'tool': ParameterSpec(
          name: 'tool',
          type: String,
          description: 'The tool called on each tick in place of an action',
        ),
        'params': ParameterSpec(
          name: 'params',
          type: Map,
          description: 'Arguments of `tool`',
        ),
        'interval': _interval,
      },
    ),
    'client.websocket': ChannelSpec(
      type: 'client.websocket',
      description: 'Raw WebSocket connection',
      category: 'network.websocket',
      sends: true,
      parameters: {
        'url': ParameterSpec(
          name: 'url',
          type: String,
          required: true,
          description: 'Where the socket connects',
        ),
        'protocols': ParameterSpec(
          name: 'protocols',
          type: List,
          description: 'Sub-protocols offered',
        ),
        'headers': ParameterSpec(
          name: 'headers',
          type: Map,
          description: 'Headers of the opening request',
        ),
      },
    ),
    'client.mcpStream': ChannelSpec(
      type: 'client.mcpStream',
      description: 'Subscribe to a stream source the host registered',
      parameters: {
        'uri': ParameterSpec(
          name: 'uri',
          type: String,
          required: true,
          description: 'The source; its scheme selects who serves it',
        ),
        'params': ParameterSpec(
          name: 'params',
          type: Map,
          description: 'Arguments the source is subscribed with',
        ),
      },
    ),
  };

  static ChannelSpec? of(String type) => channels[type];
}
