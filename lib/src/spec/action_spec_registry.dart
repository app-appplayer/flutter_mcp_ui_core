import 'parameter_spec.dart';

/// Represents an action type specification
class ActionSpec {
  final String type;
  final Map<String, ParameterSpec> parameters;
  final List<String> requiredParameters;
  final String description;

  /// The permission category the action falls under (08 §8.4.1); null for
  /// one that has none.
  final String? category;

  const ActionSpec({
    required this.type,
    required this.parameters,
    this.requiredParameters = const [],
    required this.description,
    this.category,
  });
}

/// Represents an event specification
class EventSpec {
  final String name;
  final String propertyKey;
  final String description;
  final bool supportsModifiers;

  const EventSpec({
    required this.name,
    required this.propertyKey,
    required this.description,
    this.supportsModifiers = false,
  });
}

/// Central registry for action and event specifications
class ActionSpecRegistry {
  static const ParameterSpec _channelPayload = ParameterSpec(
    name: 'data',
    aliases: ['payload', 'message'],
    type: dynamic,
    description: 'What `send` sends: any JSON value or a binding',
  );

  /// What an action that starts a channel says about the run it starts.
  static const Map<String, ParameterSpec> _channelRun = {
    'id': ParameterSpec(
      name: 'id',
      type: String,
      description: 'Id a `cancel` action targets to stop the run',
    ),
    'onMessage': ParameterSpec(
      name: 'onMessage',
      type: dynamic,
      description: 'Action for each message received',
    ),
    'onConnect': ParameterSpec(
      name: 'onConnect',
      type: dynamic,
      description: 'Action when the channel connects',
    ),
    'onDisconnect': ParameterSpec(
      name: 'onDisconnect',
      type: dynamic,
      description: 'Action when the channel disconnects',
    ),
    'onError': ParameterSpec(
      name: 'onError',
      type: dynamic,
      description: 'Action on a channel error',
    ),
  };

  /// What runs once the host or server has answered.
  static const Map<String, ParameterSpec> _outcome = {
    'onSuccess': ParameterSpec(
      name: 'onSuccess',
      type: dynamic,
      description: 'Action on success',
    ),
    'onError': ParameterSpec(
      name: 'onError',
      type: dynamic,
      description: 'Action on failure',
    ),
  };

  /// What an action that can be cancelled carries (04 §4.15).
  static const Map<String, ParameterSpec> _cancellation = {
    'id': ParameterSpec(
      name: 'id',
      type: String,
      description: 'Id a `cancel` action targets; the type when omitted',
    ),
    'cancellable': ParameterSpec(
      name: 'cancellable',
      type: bool,
      description: 'Whether a `cancel` action may end it',
    ),
    'onCancel': ParameterSpec(
      name: 'onCancel',
      type: dynamic,
      description: 'Action when it is cancelled',
    ),
  };

  /// What every client action may carry beside its own parameters (04 §4.12).
  static const Map<String, ParameterSpec> _clientCommon = {
    ..._outcome,
    ..._cancellation,
    'confirmMessage': ParameterSpec(
      name: 'confirmMessage',
      type: String,
      description: 'Sentence the host puts to the person first',
    ),
    'requireConfirmation': ParameterSpec(
      name: 'requireConfirmation',
      type: bool,
      description: 'Whether the host asks the person first',
    ),
  };

  // ===== Event Specifications =====
  static const Map<String, EventSpec> events = {
    'click': EventSpec(
      name: 'click',
      propertyKey: 'click',
      description: 'Standard click/tap event',
      supportsModifiers: true,
    ),
    'double-click': EventSpec(
      name: 'double-click',
      propertyKey: 'double-click',
      description: 'Double click/tap event',
      supportsModifiers: true,
    ),
    'long-press': EventSpec(
      name: 'long-press',
      propertyKey: 'long-press',
      description: 'Long press event',
      supportsModifiers: false,
    ),
    'right-click': EventSpec(
      name: 'right-click',
      propertyKey: 'right-click',
      description: 'Right click event (desktop)',
      supportsModifiers: true,
    ),
    'hover': EventSpec(
      name: 'hover',
      propertyKey: 'hover',
      description: 'Mouse hover event',
      supportsModifiers: false,
    ),
    'focus': EventSpec(
      name: 'focus',
      propertyKey: 'focus',
      description: 'Focus gained event',
      supportsModifiers: false,
    ),
    'blur': EventSpec(
      name: 'blur',
      propertyKey: 'blur',
      description: 'Focus lost event',
      supportsModifiers: false,
    ),
    'change': EventSpec(
      name: 'change',
      propertyKey: 'change',
      description: 'Value change event',
      supportsModifiers: false,
    ),
    'submit': EventSpec(
      name: 'submit',
      propertyKey: 'submit',
      description: 'Form submission event',
      supportsModifiers: false,
    ),
  };

  // ===== Action Type Specifications =====
  static const Map<String, ActionSpec> actions = {
    'tool': ActionSpec(
      type: 'tool',
      description: 'Execute an MCP tool',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'tool',
          description: 'Action type identifier',
        ),
        'tool': ParameterSpec(
          name: 'tool',
          aliases: ['name'],
          type: String,
          required: true,
          description: 'Tool name to execute',
        ),
        'params': ParameterSpec(
          name: 'params',
          type: Map,
          description: 'Parameters to pass to the tool',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          description: 'Id a `cancel` action targets; the tool name when omitted',
        ),
        'bindResult': ParameterSpec(
          name: 'bindResult',
          type: String,
          description: 'State path to store the result at instead of merging it',
        ),
        'timeout': ParameterSpec(
          name: 'timeout',
          type: int,
          defaultValue: 30000,
          description: 'Milliseconds to wait for the result; 0 is no limit',
        ),
        'onTimeout': ParameterSpec(
          name: 'onTimeout',
          type: dynamic,
          description: 'Action on timeout',
        ),
        'cancellable': ParameterSpec(
          name: 'cancellable',
          type: bool,
          description: 'Whether a `cancel` action may end the wait',
        ),
        'onCancel': ParameterSpec(
          name: 'onCancel',
          type: dynamic,
          description: 'Action when the wait is cancelled',
        ),
        'loading': ParameterSpec(
          name: 'loading',
          type: dynamic,
          description: 'State path, or an object naming one, set while the call runs',
        ),
        ..._outcome,
      },
      requiredParameters: ['type', 'tool'],
    ),

    'state': ActionSpec(
      type: 'state',
      description: 'Modify application state',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'state',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          required: true,
          allowedValues: ['set', 'toggle', 'increment', 'decrement', 'push', 'pop', 'remove', 'append', 'removeAt'],
          description: 'State modification action',
        ),
        'binding': ParameterSpec(
          name: 'binding',
          type: String,
          required: true,
          description: 'State binding path to modify',
        ),
        'value': ParameterSpec(
          name: 'value',
          type: dynamic,
          description: 'Value the action sets, adds or removes',
        ),
        'index': ParameterSpec(
          name: 'index',
          type: int,
          description: 'Position of the element removeAt removes',
        ),
        'amount': ParameterSpec(
          name: 'amount',
          type: num,
          defaultValue: 1,
          description: 'Amount for increment/decrement',
        ),
      },
      requiredParameters: ['type', 'action', 'binding'],
    ),
    
    'navigation': ActionSpec(
      type: 'navigation',
      description: 'Navigate within the application',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'navigation',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          required: true,
          allowedValues: ['push', 'pop', 'replace', 'pushAndClear', 'setIndex', 'popToRoot', 'openApp', 'exitApp', 'openUrl'],
          description: 'Navigation action',
        ),
        'route': ParameterSpec(
          name: 'route',
          type: String,
          description: 'Route to navigate to',
        ),
        'params': ParameterSpec(
          name: 'params',
          type: Map,
          description: 'Parameters to pass to the route',
        ),
        'index': ParameterSpec(
          name: 'index',
          type: String,
          description: 'Index for setIndex action (can be binding expression)',
        ),
        'transition': ParameterSpec(
          name: 'transition',
          type: Map,
          description: '`RouteTransition` this navigation is made with, over that of the route',
        ),
        'url': ParameterSpec(
          name: 'url',
          type: String,
          description: 'Absolute URL for openUrl',
        ),
        'target': ParameterSpec(
          name: 'target',
          type: String,
          allowedValues: ['new', 'same'],
          description: 'Where openUrl opens the URL',
        ),
      },
      requiredParameters: ['type', 'action'],
    ),
    
    'resource': ActionSpec(
      type: 'resource',
      description: 'Access MCP resources',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'resource',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          required: true,
          allowedValues: ['read', 'list', 'subscribe', 'unsubscribe'],
          description: 'Resource action',
        ),
        'uri': ParameterSpec(
          name: 'uri',
          aliases: ['pattern'],
          type: String,
          description: 'Resource URI, or the pattern to list',
        ),
        'binding': ParameterSpec(
          name: 'binding',
          type: String,
          description: 'State binding path to store result',
        ),
        'autoUnsubscribe': ParameterSpec(
          name: 'autoUnsubscribe',
          type: bool,
          defaultValue: false,
          description: 'Whether the subscription ends with the page that made it',
        ),
        'onSubscriptionError': ParameterSpec(
          name: 'onSubscriptionError',
          type: dynamic,
          description: 'Action when the subscription fails',
        ),
        ..._cancellation,
        ..._outcome,
      },
      requiredParameters: ['type', 'action'],
    ),
    
    'batch': ActionSpec(
      type: 'batch',
      description: 'Execute multiple actions',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'batch',
          description: 'Action type identifier',
        ),
        'actions': ParameterSpec(
          name: 'actions',
          type: List,
          required: true,
          description: 'List of actions to execute',
        ),
        'sequential': ParameterSpec(
          name: 'sequential',
          type: bool,
          description: 'Whether the actions run one after another (true when omitted) or at once',
        ),
        'parallel': ParameterSpec(
          name: 'parallel',
          type: bool,
          description: 'The older, inverse way to write `sequential`',
        ),
        'stopOnError': ParameterSpec(
          name: 'stopOnError',
          type: bool,
          defaultValue: false,
          description: 'Whether to stop on first error',
        ),
        ..._cancellation,
      },
      requiredParameters: ['type', 'actions'],
    ),
    
    'conditional': ActionSpec(
      type: 'conditional',
      description: 'Execute action based on condition',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'conditional',
          description: 'Action type identifier',
        ),
        'condition': ParameterSpec(
          name: 'condition',
          type: String,
          required: true,
          description: 'Condition expression',
        ),
        'then': ParameterSpec(
          name: 'then',
          type: Map,
          required: true,
          description: 'Action to execute if condition is true',
        ),
        'else': ParameterSpec(
          name: 'else',
          type: Map,
          description: 'Action to execute if condition is false',
        ),
      },
      requiredParameters: ['type', 'condition', 'then'],
    ),

    // v1.1 Channel actions: `channel` with a bare operation (04 §4.13). The
    // `channel.<operation>` types are its aliases.
    'channel': ActionSpec(
      type: 'channel',
      description: 'Start, stop, restart, toggle or send on a channel',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'channel',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          required: true,
          allowedValues: [
            'start', 'stop', 'restart', 'toggle', 'send',
            'channel.start', 'channel.stop', 'channel.restart',
            'channel.toggle', 'channel.send',
          ],
          description: 'Operation to perform on the channel',
        ),
        'channel': ParameterSpec(
          name: 'channel',
          type: String,
          required: true,
          description: 'Channel name',
        ),
        'data': _channelPayload,
        ..._channelRun,
      },
      requiredParameters: ['type', 'action', 'channel'],
    ),

    'channel.start': ActionSpec(
      type: 'channel.start',
      description: 'Start a bidirectional channel',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'channel.start',
          description: 'Action type identifier',
        ),
        'channel': ParameterSpec(
          name: 'channel',
          type: String,
          required: true,
          description: 'Channel name to start',
        ),
        ..._channelRun,
      },
      requiredParameters: ['type', 'channel'],
    ),

    'channel.stop': ActionSpec(
      type: 'channel.stop',
      description: 'Stop a bidirectional channel',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'channel.stop',
          description: 'Action type identifier',
        ),
        'channel': ParameterSpec(
          name: 'channel',
          type: String,
          required: true,
          description: 'Channel name to stop',
        ),
      },
      requiredParameters: ['type', 'channel'],
    ),

    'channel.toggle': ActionSpec(
      type: 'channel.toggle',
      description: 'Toggle a bidirectional channel on/off',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'channel.toggle',
          description: 'Action type identifier',
        ),
        'channel': ParameterSpec(
          name: 'channel',
          type: String,
          required: true,
          description: 'Channel name to toggle',
        ),
        ..._channelRun,
      },
      requiredParameters: ['type', 'channel'],
    ),

    'permission.revoke': ActionSpec(
      type: 'permission.revoke',
      description: 'Revoke a previously granted permission; older spelling of `permission`',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'permission.revoke',
          description: 'Action type identifier',
        ),
        'permissions': ParameterSpec(
          name: 'permissions',
          aliases: ['permission'],
          type: List,
          required: true,
          description: 'Permissions to revoke',
        ),
        'onComplete': ParameterSpec(
          name: 'onComplete',
          type: dynamic,
          description: 'Action once they are revoked',
        ),
      },
      requiredParameters: ['type', 'permissions'],
    ),

    // Dialog action
    'dialog': ActionSpec(
      type: 'dialog',
      description: 'Show a dialog to the user',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'dialog',
          description: 'Action type identifier',
        ),
        'dialog': ParameterSpec(
          name: 'dialog',
          type: Map,
          required: true,
          description: 'The dialog widget to open, with every property it declares',
        ),
        'onDismiss': ParameterSpec(
          name: 'onDismiss',
          type: dynamic,
          description: 'Action when the dialog ends with nothing chosen',
        ),
      },
      requiredParameters: ['type', 'dialog'],
    ),

    // Notification action
    'notification': ActionSpec(
      type: 'notification',
      description: 'Show a notification (snackbar/toast)',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'notification',
          description: 'Action type identifier',
        ),
        'message': ParameterSpec(
          name: 'message',
          type: String,
          required: true,
          description: 'Notification message',
        ),
        'severity': ParameterSpec(
          name: 'severity',
          type: String,
          defaultValue: 'info',
          allowedValues: ['info', 'success', 'warning', 'error'],
          description: 'Notification severity level',
        ),
        'duration': ParameterSpec(
          name: 'duration',
          type: int,
          defaultValue: 3000,
          description: 'Milliseconds the message stays',
        ),
        'position': ParameterSpec(
          name: 'position',
          type: String,
          defaultValue: 'bottom',
          allowedValues: ['top', 'bottom', 'center'],
          description: 'Where the message shows',
        ),
        'action': ParameterSpec(
          name: 'action',
          aliases: ['actionButton'],
          type: Map,
          description: 'Action button: `label` and `onTap`',
        ),
      },
      requiredParameters: ['type', 'message'],
    ),

    // Parallel action
    'parallel': ActionSpec(
      type: 'parallel',
      description: 'Execute multiple actions in parallel',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'parallel',
          description: 'Action type identifier',
        ),
        'actions': ParameterSpec(
          name: 'actions',
          type: List,
          required: true,
          description: 'List of actions to execute in parallel',
        ),
        'onAllComplete': ParameterSpec(
          name: 'onAllComplete',
          type: dynamic,
          description: 'Action once every action has completed',
        ),
        'onAnyError': ParameterSpec(
          name: 'onAnyError',
          type: dynamic,
          description: 'Action when any of them fails',
        ),
        ..._cancellation,
      },
      requiredParameters: ['type', 'actions'],
    ),

    // Sequence action
    'sequence': ActionSpec(
      type: 'sequence',
      description: 'Execute multiple actions in sequence',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'sequence',
          description: 'Action type identifier',
        ),
        'actions': ParameterSpec(
          name: 'actions',
          type: List,
          required: true,
          description: 'List of actions to execute sequentially',
        ),
        'stopOnError': ParameterSpec(
          name: 'stopOnError',
          type: bool,
          defaultValue: true,
          description: 'Whether to stop on first error',
        ),
        'onComplete': ParameterSpec(
          name: 'onComplete',
          type: dynamic,
          description: 'Action once every action has completed',
        ),
        ..._cancellation,
      },
      requiredParameters: ['type', 'actions'],
    ),

    // Animation action
    'animation': ActionSpec(
      type: 'animation',
      description: 'Animate a widget: one property, or a ready-made animation',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'animation',
          description: 'Action type identifier',
        ),
        'target': ParameterSpec(
          name: 'target',
          type: String,
          required: true,
          description: 'Id of the widget to animate',
        ),
        'animation': ParameterSpec(
          name: 'animation',
          type: String,
          allowedValues: ['fadeIn', 'fadeOut', 'scaleIn', 'scaleOut', 'slideUp', 'slideDown', 'slideLeft', 'slideRight'],
          description: 'Ready-made animation',
        ),
        'property': ParameterSpec(
          name: 'property',
          type: String,
          description: 'Property to animate',
        ),
        'from': ParameterSpec(
          name: 'from',
          type: dynamic,
          description: 'Starting value; the current one when omitted',
        ),
        'to': ParameterSpec(
          name: 'to',
          type: dynamic,
          description: 'Ending value',
        ),
        'duration': ParameterSpec(
          name: 'duration',
          type: int,
          defaultValue: 300,
          description: 'Milliseconds one run takes',
        ),
        'curve': ParameterSpec(
          name: 'curve',
          type: dynamic,
          description: '`AnimationCurve` name or cubic object',
        ),
        'delay': ParameterSpec(
          name: 'delay',
          type: int,
          description: 'Milliseconds before it starts',
        ),
        'repeat': ParameterSpec(
          name: 'repeat',
          type: dynamic,
          description: 'How many times it runs in all, or `infinite`',
        ),
        'reverse': ParameterSpec(
          name: 'reverse',
          type: bool,
          description: 'Whether every second run goes back',
        ),
        'onComplete': ParameterSpec(
          name: 'onComplete',
          type: dynamic,
          description: 'Action when the animation ends',
        ),
      },
      requiredParameters: ['type', 'target'],
    ),

    // Grouped actions (04 §4.14, 08 §8.9.3): the subsystem is the type.
    'permission': ActionSpec(
      type: 'permission',
      description: 'Give up permissions granted earlier',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'permission',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          defaultValue: 'revoke',
          allowedValues: ['revoke'],
          description: 'Permission action',
        ),
        'permissions': ParameterSpec(
          name: 'permissions',
          aliases: ['permission'],
          type: List,
          required: true,
          description: 'Permissions to revoke',
        ),
        'onComplete': ParameterSpec(
          name: 'onComplete',
          type: dynamic,
          description: 'Action once they are revoked',
        ),
      },
      requiredParameters: ['type', 'permissions'],
    ),
    'identity': ActionSpec(
      type: 'identity',
      description: 'Ask the host who the viewer is, or give that up',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'identity',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          required: true,
          allowedValues: ['promote', 'release'],
          description: 'Identity action',
        ),
        ..._outcome,
      },
      requiredParameters: ['type', 'action'],
    ),
    'identity.promote': ActionSpec(
      type: 'identity.promote',
      description: 'Ask the host to identify the viewer',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'identity.promote',
          description: 'Action type identifier',
        ),
        ..._outcome,
      },
      requiredParameters: ['type'],
    ),
    'identity.release': ActionSpec(
      type: 'identity.release',
      description: 'Give up the identity held',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'identity.release',
          description: 'Action type identifier',
        ),
        ..._outcome,
      },
      requiredParameters: ['type'],
    ),

    // Sound and media (04 §4.9a, §4.9b).
    'sound.play': ActionSpec(
      type: 'sound.play',
      description: 'Play a short sound',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'sound.play',
          description: 'Action type identifier',
        ),
        'source': ParameterSpec(
          name: 'source',
          type: dynamic,
          required: true,
          description: '`AssetRef` of the sound',
        ),
        'volume': ParameterSpec(
          name: 'volume',
          type: double,
          defaultValue: 1.0,
          description: '0.0 to 1.0, relative to the host volume',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          description: 'Name `sound.stop` ends this playback by',
        ),
        'loop': ParameterSpec(
          name: 'loop',
          type: bool,
          defaultValue: false,
          description: 'Whether it repeats until stopped; needs `id`',
        ),
        'onError': ParameterSpec(
          name: 'onError',
          type: dynamic,
          description: 'Action when the sound cannot be played',
        ),
      },
      requiredParameters: ['type', 'source'],
    ),
    'sound.stop': ActionSpec(
      type: 'sound.stop',
      description: 'Stop a sound, or every sound of the document',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'sound.stop',
          description: 'Action type identifier',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          description: 'Playback to stop; every one when omitted',
        ),
      },
      requiredParameters: ['type'],
    ),
    'media.play': ActionSpec(
      type: 'media.play',
      description: 'Start a `mediaPlayer`',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'media.play',
          description: 'Action type identifier',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          required: true,
          description: 'Id of the `mediaPlayer`',
        ),
        'onError': ParameterSpec(
          name: 'onError',
          type: dynamic,
          description: 'Action when it cannot be carried out',
        ),
      },
      requiredParameters: ['type', 'id'],
    ),
    'media.pause': ActionSpec(
      type: 'media.pause',
      description: 'Pause a `mediaPlayer`',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'media.pause',
          description: 'Action type identifier',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          required: true,
          description: 'Id of the `mediaPlayer`',
        ),
        'onError': ParameterSpec(
          name: 'onError',
          type: dynamic,
          description: 'Action when it cannot be carried out',
        ),
      },
      requiredParameters: ['type', 'id'],
    ),
    'media.toggle': ActionSpec(
      type: 'media.toggle',
      description: 'Start or pause a `mediaPlayer`',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'media.toggle',
          description: 'Action type identifier',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          required: true,
          description: 'Id of the `mediaPlayer`',
        ),
        'onError': ParameterSpec(
          name: 'onError',
          type: dynamic,
          description: 'Action when it cannot be carried out',
        ),
      },
      requiredParameters: ['type', 'id'],
    ),
    'media.seek': ActionSpec(
      type: 'media.seek',
      description: 'Move a `mediaPlayer`',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'media.seek',
          description: 'Action type identifier',
        ),
        'id': ParameterSpec(
          name: 'id',
          type: String,
          required: true,
          description: 'Id of the `mediaPlayer`',
        ),
        'position': ParameterSpec(
          name: 'position',
          type: num,
          required: true,
          description: 'Target position in seconds',
        ),
        'onError': ParameterSpec(
          name: 'onError',
          type: dynamic,
          description: 'Action when it cannot be carried out',
        ),
      },
      requiredParameters: ['type', 'id', 'position'],
    ),

    // Form, event, payment and location (04 §4.22 to §4.25).
    'submit': ActionSpec(
      type: 'submit',
      description: 'Submit the enclosing form',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'submit',
          description: 'Action type identifier',
        ),
      },
      requiredParameters: ['type'],
    ),
    'event': ActionSpec(
      type: 'event',
      description: 'Send a named event',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'event',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          defaultValue: 'emit',
          allowedValues: ['emit'],
          description: 'Event action',
        ),
        'event': ParameterSpec(
          name: 'event',
          aliases: ['name'],
          type: String,
          required: true,
          description: 'Event name',
        ),
        'data': ParameterSpec(
          name: 'data',
          type: dynamic,
          description: 'What the event carries',
        ),
        'bubble': ParameterSpec(
          name: 'bubble',
          type: bool,
          defaultValue: false,
          description: 'Pass the event on to the widgets around',
        ),
      },
      requiredParameters: ['type', 'event'],
    ),
    'payment': ActionSpec(
      type: 'payment',
      description: 'Open the payment surface for one item',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'payment',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          defaultValue: 'checkout',
          allowedValues: ['checkout'],
          description: 'Payment action',
        ),
        'seller': ParameterSpec(
          name: 'seller',
          type: String,
          description: 'Receiving party, as the payment surface names it',
        ),
        'itemId': ParameterSpec(
          name: 'itemId',
          type: String,
          required: true,
          description: 'Item, as the payment surface knows it',
        ),
        'amount': ParameterSpec(
          name: 'amount',
          type: num,
          description: 'Amount, only for an item the customer prices',
        ),
        ..._outcome,
      },
      requiredParameters: ['type', 'itemId'],
    ),
    'location': ActionSpec(
      type: 'location',
      description: 'Ask for the current position',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'location',
          description: 'Action type identifier',
        ),
        'action': ParameterSpec(
          name: 'action',
          type: String,
          defaultValue: 'current',
          allowedValues: ['current'],
          description: 'Location action',
        ),
        'precision': ParameterSpec(
          name: 'precision',
          type: String,
          defaultValue: 'coarse',
          allowedValues: ['coarse', 'fine'],
          description: 'What the document needs',
        ),
        ..._outcome,
      },
      requiredParameters: ['type'],
    ),

    // Cancel action
    'cancel': ActionSpec(
      type: 'cancel',
      description: 'Cancel a running action or operation',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'cancel',
          description: 'Action type identifier',
        ),
        'target': ParameterSpec(
          name: 'target',
          type: String,
          required: true,
          description: 'ID of the action or operation to cancel',
        ),
      },
      requiredParameters: ['type', 'target'],
    ),

    // Channel restart action
    'channel.restart': ActionSpec(
      type: 'channel.restart',
      description: 'Restart a bidirectional channel',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'channel.restart',
          description: 'Action type identifier',
        ),
        'channel': ParameterSpec(
          name: 'channel',
          type: String,
          required: true,
          description: 'Channel name to restart',
        ),
        ..._channelRun,
      },
      requiredParameters: ['type', 'channel'],
    ),

    // Channel send action
    'channel.send': ActionSpec(
      type: 'channel.send',
      description: 'Send a message through a channel',
      parameters: {
        'type': ParameterSpec(
          name: 'type',
          type: String,
          required: true,
          defaultValue: 'channel.send',
          description: 'Action type identifier',
        ),
        'channel': ParameterSpec(
          name: 'channel',
          type: String,
          required: true,
          description: 'Channel name to send through',
        ),
        'data': _channelPayload,
      },
      requiredParameters: ['type', 'channel', 'data'],
    ),

    // Client actions (10 types)
    'client.selectFile': ActionSpec(
      type: 'client.selectFile',
      category: 'file.read',
      description: 'Open a file selection dialog on the client',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.selectFile', description: 'Action type identifier'),
        'title': ParameterSpec(name: 'title', type: String, description: 'Title of the dialog'),
        'allowedExtensions': ParameterSpec(name: 'allowedExtensions', type: List, description: 'Extensions offered, without filter names'),
        'filters': ParameterSpec(name: 'filters', type: List, description: 'File kinds offered: [{"name": "Images", "extensions": ["png", "jpg"]}]'),
        'defaultPath': ParameterSpec(name: 'defaultPath', type: String, description: 'Where the dialog opens'),
        'multiple': ParameterSpec(name: 'multiple', type: bool, defaultValue: false, description: 'Allow multiple file selection'),
      },
      requiredParameters: ['type'],
    ),

    'client.readFile': ActionSpec(
      type: 'client.readFile',
      category: 'file.read',
      description: 'Read a file from the client filesystem',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.readFile', description: 'Action type identifier'),
        'path': ParameterSpec(name: 'path', type: String, required: true, description: 'File path to read'),
        'encoding': ParameterSpec(name: 'encoding', type: String, defaultValue: 'utf-8', description: 'Text encoding (e.g., "utf-8") returns text; "base64" returns the bytes as base64'),
        'binary': ParameterSpec(name: 'binary', type: bool, description: 'Return the bytes as base64'),
        'offset': ParameterSpec(name: 'offset', type: int, defaultValue: 0, description: 'First byte to read'),
        'length': ParameterSpec(name: 'length', type: int, description: 'Bytes to read; absent reads to the end of the file. A text read keeps whole characters'),
      },
      requiredParameters: ['type', 'path'],
    ),

    'client.writeFile': ActionSpec(
      type: 'client.writeFile',
      category: 'file.write',
      description: 'Write content to a file on the client filesystem',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.writeFile', description: 'Action type identifier'),
        'path': ParameterSpec(name: 'path', type: String, required: true, description: 'File path to write'),
        'content': ParameterSpec(name: 'content', type: dynamic, required: true, description: 'Content to write; an object or an array is written as JSON'),
        'encoding': ParameterSpec(name: 'encoding', type: String, defaultValue: 'utf-8', description: 'How content becomes bytes: a text encoding, or "base64" for the bytes the content encodes'),
        'append': ParameterSpec(name: 'append', type: bool, defaultValue: false, description: 'Add to the end of the file'),
        'createDirectory': ParameterSpec(name: 'createDirectory', type: bool, defaultValue: true, description: 'Create the directories missing on the way'),
      },
      requiredParameters: ['type', 'path', 'content'],
    ),

    'client.saveFile': ActionSpec(
      type: 'client.saveFile',
      category: 'file.write',
      description: 'Open a save file dialog on the client',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.saveFile', description: 'Action type identifier'),
        'content': ParameterSpec(name: 'content', type: dynamic, required: true, description: 'Content to save; an object or an array is written as JSON'),
        'encoding': ParameterSpec(name: 'encoding', type: String, defaultValue: 'utf-8', description: 'How content becomes bytes, as for client.writeFile'),
        'fileName': ParameterSpec(name: 'fileName', aliases: ['defaultName', 'suggestedName'], type: String, description: 'File name the dialog suggests'),
        'allowedExtensions': ParameterSpec(name: 'allowedExtensions', type: List, description: 'Extensions offered, without filter names'),
        'filters': ParameterSpec(name: 'filters', type: List, description: 'File kinds offered, as for client.selectFile'),
        'title': ParameterSpec(name: 'title', type: String, description: 'Title of the dialog'),
      },
      requiredParameters: ['type', 'content'],
    ),

    'client.httpRequest': ActionSpec(
      type: 'client.httpRequest',
      category: 'network.http',
      description: 'Make an HTTP request from the client',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.httpRequest', description: 'Action type identifier'),
        'url': ParameterSpec(name: 'url', type: String, required: true, description: 'Request URL'),
        'method': ParameterSpec(name: 'method', type: String, defaultValue: 'GET', description: 'HTTP method'),
        'headers': ParameterSpec(name: 'headers', type: Map, description: 'Request headers'),
        'body': ParameterSpec(name: 'body', type: dynamic, description: 'Request body'),
        'responseType': ParameterSpec(name: 'responseType', type: String, description: 'Form of event.data: "json", "text" or "base64"; absent, a JSON content type gives json and any other gives text'),
        'timeout': ParameterSpec(name: 'timeout', type: int, defaultValue: 30000, description: 'Milliseconds before the request is ended'),
        'followRedirects': ParameterSpec(name: 'followRedirects', type: bool, defaultValue: true, description: 'Whether a redirect is followed'),
      },
      requiredParameters: ['type', 'url'],
    ),

    'client.getSystemInfo': ActionSpec(
      type: 'client.getSystemInfo',
      category: 'system.info',
      description: 'Get client system information',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.getSystemInfo', description: 'Action type identifier'),
        'properties': ParameterSpec(name: 'properties', type: List, description: 'Items to return; absent returns every item the host hands out'),
      },
      requiredParameters: ['type'],
    ),

    'client.clipboard': ActionSpec(
      type: 'client.clipboard',
      category: 'system.clipboard',
      description: 'Read from or write to the client clipboard',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.clipboard', description: 'Action type identifier'),
        'action': ParameterSpec(name: 'action', type: String, defaultValue: 'read', allowedValues: ['read', 'write'], description: 'Clipboard action'),
        'content': ParameterSpec(name: 'content', type: dynamic, description: 'Text to write; an object or an array is written as JSON'),
        'format': ParameterSpec(name: 'format', type: String, defaultValue: 'text', description: 'Form of the content'),
      },
      requiredParameters: ['type'],
    ),

    'client.exec': ActionSpec(
      type: 'client.exec',
      category: 'system.exec',
      description: 'Execute a command on the client (requires permission)',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.exec', description: 'Action type identifier'),
        'command': ParameterSpec(name: 'command', type: String, required: true, description: 'Command to execute'),
        'args': ParameterSpec(name: 'args', type: List, description: 'Command arguments'),
        'cwd': ParameterSpec(name: 'cwd', aliases: ['workingDir'], type: String, description: 'Working directory'),
        'environment': ParameterSpec(name: 'environment', type: Map, description: 'Environment variables added for the command'),
        'timeout': ParameterSpec(name: 'timeout', type: int, defaultValue: 30000, description: 'Milliseconds before the command is ended'),
      },
      requiredParameters: ['type', 'command'],
    ),

    'client.notification': ActionSpec(
      type: 'client.notification',
      category: 'system.notification',
      description: 'Show a native client notification',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.notification', description: 'Action type identifier'),
        'title': ParameterSpec(name: 'title', type: String, description: 'Notification title; absent, the host supplies its own word for one'),
        'body': ParameterSpec(name: 'body', type: String, description: 'Notification body text'),
        'message': ParameterSpec(name: 'message', type: String, description: 'Another spelling of body'),
        'icon': ParameterSpec(name: 'icon', type: String, description: 'Icon name'),
        'severity': ParameterSpec(name: 'severity', type: String, allowedValues: ['info', 'success', 'warning', 'error'], description: 'Weight of the notification'),
      },
      requiredParameters: ['type'],
    ),

    'client.listFiles': ActionSpec(
      type: 'client.listFiles',
      category: 'file.read',
      description: 'List files in a client directory',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.listFiles', description: 'Action type identifier'),
        'path': ParameterSpec(name: 'path', type: String, required: true, description: 'Directory path to list'),
        'pattern': ParameterSpec(name: 'pattern', type: String, description: 'Glob the listed names match, e.g. "*.{json,yaml}"'),
        'recursive': ParameterSpec(name: 'recursive', type: bool, defaultValue: false, description: 'List the directories below as well'),
        'includeHidden': ParameterSpec(name: 'includeHidden', type: bool, defaultValue: false, description: 'List names that begin with a dot'),
        'sortBy': ParameterSpec(name: 'sortBy', type: String, allowedValues: ['name', 'size', 'modified', 'type'], description: 'Order of the list'),
        'limit': ParameterSpec(name: 'limit', type: int, description: 'Most entries to return'),
      },
      requiredParameters: ['type', 'path'],
    ),

    // Storage actions
    'client.storage.get': ActionSpec(
      type: 'client.storage.get',
      description: 'Get a value from client storage',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.storage.get', description: 'Action type identifier'),
        'key': ParameterSpec(name: 'key', type: String, required: true, description: 'Storage key to retrieve'),
      },
      requiredParameters: ['type', 'key'],
    ),

    'client.storage.set': ActionSpec(
      type: 'client.storage.set',
      description: 'Set a value in client storage',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.storage.set', description: 'Action type identifier'),
        'key': ParameterSpec(name: 'key', type: String, required: true, description: 'Storage key to set'),
        'value': ParameterSpec(name: 'value', type: dynamic, required: true, description: 'Value to store'),
      },
      requiredParameters: ['type', 'key', 'value'],
    ),

    'client.storage.remove': ActionSpec(
      type: 'client.storage.remove',
      description: 'Remove a value from client storage',
      parameters: {
        'type': ParameterSpec(name: 'type', type: String, required: true, defaultValue: 'client.storage.remove', description: 'Action type identifier'),
        'key': ParameterSpec(name: 'key', type: String, required: true, description: 'Storage key to remove'),
      },
      requiredParameters: ['type', 'key'],
    ),
  };

  /// Get event specification by name
  static EventSpec? getEventSpec(String name) => events[name];

  /// Get action specification by type
  static ActionSpec? getActionSpec(String type) => actions[type];

  /// Get all event names
  static List<String> get allEventNames => events.keys.toList();

  /// Get all action types
  static List<String> get allActionTypes => actions.keys.toList();

  /// Get property key for an event
  static String? getEventPropertyKey(String eventName) {
    return events[eventName]?.propertyKey;
  }

  /// Validate action parameters
  static Map<String, dynamic> validateAction(Map<String, dynamic> action) {
    final type = action['type'] as String?;
    if (type == null) {
      throw Exception('Action must have a "type" field');
    }

    final spec = getActionSpec(type);
    if (spec == null) {
      throw Exception('Unknown action type: $type');
    }

    final validated = <String, dynamic>{'type': type};

    // A client action carries its parameters under `params` or beside its
    // type; what is written beside the type stands over the other.
    final params = action['params'];
    if (type.startsWith('client.') && params is Map) {
      action = {...Map<String, dynamic>.from(params), ...action};
    }

    // A parameter written under another of its names is read under its own.
    for (final parameter in spec.parameters.values) {
      if (action.containsKey(parameter.name)) continue;
      for (final alias in parameter.aliases) {
        if (!action.containsKey(alias)) continue;
        final value = action[alias];
        // The older name of a list may hold a single entry of it.
        final single = parameter.type == List && value is! List;
        action = {
          ...action,
          parameter.name: single ? [value] : value,
        }..remove(alias);
        break;
      }
    }
    final sends = type == 'channel' &&
        (action['action'] == 'send' || action['action'] == 'channel.send');
    // An animation is a ready-made one or a property driven to a value.
    final drives = type == 'animation' && !action.containsKey('animation');

    // Check required parameters
    for (final param in {
      ...spec.requiredParameters,
      if (sends) 'data',
      if (drives) ...['property', 'to'],
    }) {
      if (!action.containsKey(param)) {
        throw Exception('Required parameter "$param" missing for action type "$type"');
      }
    }

    // Validate parameters
    for (final entry in action.entries) {
      final paramSpec = spec.parameters[entry.key] ??
          (type.startsWith('client.') ? _clientCommon[entry.key] : null);
      if (paramSpec == null) {
        // Skip unknown parameters
        continue;
      }

      // Validate allowed values
      if (!paramSpec.accepts(entry.value)) {
        throw Exception(
          'Invalid value "${entry.value}" for parameter "${entry.key}". '
          'Allowed values: ${paramSpec.allowedValues!.join(", ")}'
        );
      }

      validated[entry.key] = entry.value;
    }

    // Apply defaults
    for (final entry in spec.parameters.entries) {
      if (!validated.containsKey(entry.key) && 
          entry.value.defaultValue != null) {
        validated[entry.key] = entry.value.defaultValue;
      }
    }

    return validated;
  }

  /// Create a standard action map
  static Map<String, dynamic> createAction({
    required String type,
    Map<String, dynamic>? params,
  }) {
    final spec = getActionSpec(type);
    if (spec == null) {
      throw Exception('Unknown action type: $type');
    }

    final action = <String, dynamic>{'type': type};
    
    if (params != null) {
      action.addAll(params);
    }

    return validateAction(action);
  }
}