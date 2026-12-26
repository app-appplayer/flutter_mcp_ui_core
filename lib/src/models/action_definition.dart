import 'package:meta/meta.dart';

import '../spec/action_spec_registry.dart';
import '../utils/json_equals.dart';
import 'action_config.dart';
import 'widget_definition.dart';

/// Strongly-typed action definition hierarchy for MCP UI DSL v1.0
///
/// Sealed class hierarchy providing type-safe action definitions.
/// This is the recommended replacement for [ActionConfig] which uses
/// a flat structure with untyped parameters map.
sealed class ActionDefinition {
  const ActionDefinition();

  /// The action type identifier used in JSON serialization
  String get type;

  /// Serialize this action definition to JSON
  Map<String, dynamic> toJson();

  /// Convert to legacy [ActionConfig] for backward compatibility
  ActionConfig toConfig();

  /// Create an [ActionDefinition] from JSON, dispatching to the correct subtype
  factory ActionDefinition.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    if (type == null) {
      throw ArgumentError('ActionDefinition.fromJson requires a "type" field, '
          'but none was found in: $json');
    }

    // Client actions have type starting with 'client.'
    if (type.startsWith('client.')) {
      return ClientActionDefinition.fromJson(json);
    }

    // `channel` with a bare operation; `channel.<operation>` is its alias.
    if (type == 'channel' || type.startsWith('channel.')) {
      return ChannelActionDefinition.fromJson(json);
    }

    // `permission` with the operation in `action`; `permission.<operation>`
    // is its alias.
    if (type == 'permission' || type.startsWith('permission.')) {
      return PermissionRevokeActionDefinition.fromJson(json);
    }

    return switch (type) {
      'state' => StateActionDefinition.fromJson(json),
      'navigation' => NavigationActionDefinition.fromJson(json),
      'tool' => ToolActionDefinition.fromJson(json),
      'resource' => ResourceActionDefinition.fromJson(json),
      'dialog' => DialogActionDefinition.fromJson(json),
      'batch' => BatchActionDefinition.fromJson(json),
      'conditional' => ConditionalActionDefinition.fromJson(json),
      'notification' => NotificationActionDefinition.fromJson(json),
      'parallel' => ParallelActionDefinition.fromJson(json),
      'sequence' => SequenceActionDefinition.fromJson(json),
      'animation' => AnimationActionDefinition.fromJson(json),
      'cancel' => CancelActionDefinition.fromJson(json),
      _ when ActionSpecRegistry.getActionSpec(type) != null =>
        PlainActionDefinition.fromJson(json),
      _ => throw ArgumentError('Unknown ActionDefinition type "$type". '
          'Supported types: state, navigation, tool, resource, dialog, '
          'batch, conditional, notification, parallel, sequence, '
          'animation, cancel, channel, permission, client.*, and the types '
          'of ActionSpecRegistry'),
    };
  }

  /// Create an [ActionDefinition] from a legacy [ActionConfig]
  factory ActionDefinition.fromConfig(ActionConfig config) {
    List<ActionDefinition> actions() =>
        config.actions?.map(ActionDefinition.fromConfig).toList() ?? const [];
    final fields = <String, dynamic>{...config.parameters, 'type': config.type};

    return switch (config.type) {
      'batch' => BatchActionDefinition(
          actions: actions(),
          sequential: fields['sequential'] as bool? ?? true,
          stopOnError: fields['stopOnError'] as bool? ?? false,
          id: fields['id'] as String?,
          cancellable: fields['cancellable'] as bool?,
          onCancel: _parseConfigSingleAction(fields['onCancel']),
        ),
      'parallel' => ParallelActionDefinition(
          actions: actions(),
          onAllComplete: _parseConfigSingleAction(fields['onAllComplete']),
          onAnyError: _parseConfigSingleAction(fields['onAnyError']),
          id: fields['id'] as String?,
          cancellable: fields['cancellable'] as bool?,
          onCancel: _parseConfigSingleAction(fields['onCancel']),
        ),
      'sequence' => SequenceActionDefinition(
          actions: actions(),
          stopOnError: fields['stopOnError'] as bool? ?? true,
          onComplete: _parseConfigSingleAction(fields['onComplete']),
          id: fields['id'] as String?,
          cancellable: fields['cancellable'] as bool?,
          onCancel: _parseConfigSingleAction(fields['onCancel']),
        ),
      'conditional' => ConditionalActionDefinition(
          condition: config.condition ?? '',
          thenAction: config.thenAction != null
              ? ActionDefinition.fromConfig(config.thenAction!)
              : const StateActionDefinition(
                  action: 'set', binding: '', value: null),
          elseAction: config.elseAction != null
              ? ActionDefinition.fromConfig(config.elseAction!)
              : null,
        ),
      // Every other action holds its fields as parameters.
      _ => ActionDefinition.fromJson(fields),
    };
  }

  /// Parse a single action JSON object from a config parameter
  static ActionDefinition? _parseConfigSingleAction(
      Map<String, dynamic>? json) {
    if (json == null) return null;
    return ActionDefinition.fromJson(json);
  }
}

// ---------------------------------------------------------------------------
// StateActionDefinition
// ---------------------------------------------------------------------------

/// Action that modifies application state
@immutable
class StateActionDefinition extends ActionDefinition {
  /// The state operation: 'set', 'increment', 'decrement', 'toggle',
  /// 'append', 'remove', 'push', 'pop', 'removeAt'
  final String action;

  /// The state binding path to modify
  final String binding;

  /// The value to apply (interpretation depends on [action])
  final dynamic value;

  /// Position of the element `removeAt` removes
  final int? index;

  const StateActionDefinition({
    required this.action,
    required this.binding,
    this.value,
    this.index,
  });

  @override
  String get type => 'state';

  /// Create a [StateActionDefinition] from JSON
  factory StateActionDefinition.fromJson(Map<String, dynamic> json) {
    return StateActionDefinition(
      action: json['action'] as String? ?? 'set',
      binding: json['binding'] as String? ?? '',
      // `amount` is an older name of the step `increment` takes.
      value: json['value'] ?? json['amount'],
      index: json['index'] as int?,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'action': action,
      'binding': binding,
      if (value != null) 'value': value,
      if (index != null) 'index': index,
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'action': action,
        'binding': binding,
        if (value != null) 'value': value,
        if (index != null) 'index': index!,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StateActionDefinition &&
          runtimeType == other.runtimeType &&
          action == other.action &&
          binding == other.binding &&
          value == other.value &&
          index == other.index;

  @override
  int get hashCode => Object.hash(action, binding, value, index);

  @override
  String toString() =>
      'StateActionDefinition(action: $action, binding: $binding, value: $value)';
}

// ---------------------------------------------------------------------------
// NavigationActionDefinition
// ---------------------------------------------------------------------------

/// Action that performs navigation
@immutable
class NavigationActionDefinition extends ActionDefinition {
  /// The navigation operation: 'push', 'replace', 'pop', 'popToRoot',
  /// 'pushAndClear', 'setIndex', 'openApp', 'exitApp', 'openUrl'
  final String action;

  /// The target route path
  final String? route;

  /// Additional navigation parameters
  final Map<String, dynamic>? params;

  /// The index for setIndex navigation action: an int, or a binding to one
  final dynamic index;

  /// The absolute URL `openUrl` opens
  final String? url;

  /// Where `openUrl` opens it: 'new' or 'same'
  final String? target;

  /// The `RouteTransition` this navigation is made with (16 §16.3)
  final Map<String, dynamic>? transition;

  const NavigationActionDefinition({
    required this.action,
    this.route,
    this.params,
    this.index,
    this.url,
    this.target,
    this.transition,
  });

  @override
  String get type => 'navigation';

  /// Create a [NavigationActionDefinition] from JSON
  factory NavigationActionDefinition.fromJson(Map<String, dynamic> json) {
    return NavigationActionDefinition(
      action: json['action'] as String? ?? 'push',
      route: json['route'] as String?,
      params: json['params'] != null
          ? Map<String, dynamic>.from(json['params'] as Map)
          : null,
      index: json['index'],
      url: json['url'] as String?,
      target: json['target'] as String?,
      transition: json['transition'] != null
          ? Map<String, dynamic>.from(json['transition'] as Map)
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'action': action,
      if (route != null) 'route': route,
      if (params != null) 'params': params,
      if (index != null) 'index': index,
      if (url != null) 'url': url,
      if (target != null) 'target': target,
      if (transition != null) 'transition': transition,
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'action': action,
        if (route != null) 'route': route!,
        if (params != null) 'params': params!,
        if (index != null) 'index': index,
        if (url != null) 'url': url!,
        if (target != null) 'target': target!,
        if (transition != null) 'transition': transition!,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NavigationActionDefinition &&
          runtimeType == other.runtimeType &&
          action == other.action &&
          route == other.route &&
          index == other.index &&
          url == other.url &&
          target == other.target &&
          _mapsEqual(transition, other.transition) &&
          _mapsEqual(params, other.params);

  @override
  int get hashCode =>
      Object.hash(action, route, params?.length, index, url, target);

  @override
  String toString() =>
      'NavigationActionDefinition(action: $action, route: $route, params: $params, index: $index)';
}

// ---------------------------------------------------------------------------
// ToolActionDefinition
// ---------------------------------------------------------------------------

/// Action that invokes an MCP tool
@immutable
class ToolActionDefinition extends ActionDefinition {
  /// The MCP tool name to invoke
  final String tool;

  /// Parameters to pass to the tool
  final Map<String, dynamic>? params;

  /// Action to execute on successful tool completion
  final ActionDefinition? onSuccess;

  /// Action to execute on tool error
  final ActionDefinition? onError;

  /// Retry strategy for failed tool calls
  final RetryStrategy? retry;

  /// State binding path to store the tool result
  final String? bindResult;

  /// Milliseconds to wait for the result (spec §4.16): omitted is 30000,
  /// `0` is no limit.
  final int? timeout;

  /// Action to execute when the tool call times out
  final ActionDefinition? onTimeout;

  /// Id a `cancel` action targets (spec §4.4); the tool name when omitted.
  final String? id;

  /// Whether an explicit `cancel` may end the wait (spec §4.15)
  final bool? cancellable;

  /// Action to execute when the tool call is cancelled
  final ActionDefinition? onCancel;

  /// Loading state configuration
  final LoadingConfig? loading;

  const ToolActionDefinition({
    required this.tool,
    this.params,
    this.onSuccess,
    this.onError,
    this.retry,
    this.bindResult,
    this.timeout,
    this.onTimeout,
    this.id,
    this.cancellable,
    this.onCancel,
    this.loading,
  });

  @override
  String get type => 'tool';

  /// Create a [ToolActionDefinition] from JSON
  factory ToolActionDefinition.fromJson(Map<String, dynamic> json) {
    return ToolActionDefinition(
      tool: json['tool'] as String? ?? '',
      params: json['params'] != null
          ? Map<String, dynamic>.from(json['params'] as Map)
          : null,
      onSuccess: json['onSuccess'] != null
          ? ActionDefinition.fromJson(json['onSuccess'] as Map<String, dynamic>)
          : null,
      onError: json['onError'] != null
          ? ActionDefinition.fromJson(json['onError'] as Map<String, dynamic>)
          : null,
      retry: json['retry'] != null
          ? RetryStrategy.fromJson(json['retry'] as Map<String, dynamic>)
          : null,
      bindResult: json['bindResult'] as String?,
      timeout: json['timeout'] as int?,
      onTimeout: json['onTimeout'] != null
          ? ActionDefinition.fromJson(json['onTimeout'] as Map<String, dynamic>)
          : null,
      id: json['id'] as String?,
      cancellable: json['cancellable'] as bool?,
      onCancel: json['onCancel'] != null
          ? ActionDefinition.fromJson(json['onCancel'] as Map<String, dynamic>)
          : null,
      // Accept string binding or map with binding+text
      loading: json['loading'] is String
          ? LoadingConfig(binding: json['loading'] as String)
          : json['loading'] is Map<String, dynamic>
              ? LoadingConfig.fromJson(json['loading'] as Map<String, dynamic>)
              : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'tool': tool,
      if (params != null) 'params': params,
      if (onSuccess != null) 'onSuccess': onSuccess!.toJson(),
      if (onError != null) 'onError': onError!.toJson(),
      if (retry != null) 'retry': retry!.toJson(),
      if (bindResult != null) 'bindResult': bindResult,
      if (timeout != null) 'timeout': timeout,
      if (onTimeout != null) 'onTimeout': onTimeout!.toJson(),
      if (id != null) 'id': id,
      if (cancellable != null) 'cancellable': cancellable,
      if (onCancel != null) 'onCancel': onCancel!.toJson(),
      if (loading != null) 'loading': loading!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'tool': tool,
        if (params != null) 'params': params!,
        if (onSuccess != null) 'onSuccess': onSuccess!.toJson(),
        if (onError != null) 'onError': onError!.toJson(),
        if (retry != null) 'retry': retry!.toJson(),
        if (bindResult != null) 'bindResult': bindResult!,
        if (timeout != null) 'timeout': timeout!,
        if (onTimeout != null) 'onTimeout': onTimeout!.toJson(),
        if (id != null) 'id': id!,
        if (cancellable != null) 'cancellable': cancellable!,
        if (onCancel != null) 'onCancel': onCancel!.toJson(),
        if (loading != null) 'loading': loading!.toJson(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ToolActionDefinition &&
          runtimeType == other.runtimeType &&
          tool == other.tool &&
          _mapsEqual(params, other.params) &&
          onSuccess == other.onSuccess &&
          onError == other.onError &&
          retry == other.retry &&
          bindResult == other.bindResult &&
          timeout == other.timeout &&
          onTimeout == other.onTimeout &&
          id == other.id &&
          cancellable == other.cancellable &&
          onCancel == other.onCancel &&
          loading == other.loading;

  @override
  int get hashCode =>
      tool.hashCode ^
      params.hashCode ^
      onSuccess.hashCode ^
      onError.hashCode ^
      retry.hashCode ^
      bindResult.hashCode ^
      timeout.hashCode ^
      onTimeout.hashCode ^
      id.hashCode ^
      cancellable.hashCode ^
      onCancel.hashCode ^
      loading.hashCode;

  @override
  String toString() => 'ToolActionDefinition(tool: $tool, params: $params, '
      'onSuccess: $onSuccess, onError: $onError, '
      'retry: $retry, timeout: $timeout, '
      'id: $id, cancellable: $cancellable, loading: $loading)';
}

// ---------------------------------------------------------------------------
// ResourceActionDefinition
// ---------------------------------------------------------------------------

/// Action that manages MCP resource subscriptions
@immutable
class ResourceActionDefinition extends ActionDefinition {
  /// The resource operation: 'subscribe', 'unsubscribe', 'read', 'list'
  final String action;

  /// The resource URI
  final String uri;

  /// The state binding path to store the resource data
  final String? binding;

  /// HTTP method for HTTP-style resource actions (e.g., 'GET', 'POST', 'PUT', 'DELETE')
  final String? method;

  /// Target path for HTTP-style resource actions
  final String? target;

  /// Data payload for HTTP-style resource actions
  final dynamic data;

  /// State binding path to store the result of HTTP-style resource actions
  final String? bindResult;

  /// Optional permission scope for this resource action
  final String? scope;

  /// Whether the subscription ends with the page that made it
  final bool? autoUnsubscribe;

  /// Action to execute when the subscription fails
  final ActionDefinition? onSubscriptionError;

  /// Action to execute on success
  final ActionDefinition? onSuccess;

  /// Action to execute on failure
  final ActionDefinition? onError;

  /// Id a `cancel` action targets; the type when null.
  final String? id;

  /// Whether a `cancel` action may end it.
  final bool? cancellable;

  /// Action to execute when it is cancelled.
  final ActionDefinition? onCancel;

  const ResourceActionDefinition({
    required this.action,
    required this.uri,
    this.binding,
    this.method,
    this.target,
    this.data,
    this.bindResult,
    this.scope,
    this.autoUnsubscribe,
    this.onSubscriptionError,
    this.onSuccess,
    this.onError,
    this.id,
    this.cancellable,
    this.onCancel,
  });

  @override
  String get type => 'resource';

  /// Create a [ResourceActionDefinition] from JSON
  factory ResourceActionDefinition.fromJson(Map<String, dynamic> json) {
    return ResourceActionDefinition(
      action: json['action'] as String? ?? 'subscribe',
      uri: json['uri'] as String? ?? '',
      binding: json['binding'] as String?,
      method: json['method'] as String?,
      target: json['target'] as String?,
      data: json['data'],
      bindResult: json['bindResult'] as String?,
      scope: json['scope'] as String?,
      autoUnsubscribe: json['autoUnsubscribe'] as bool?,
      onSubscriptionError: json['onSubscriptionError'] != null
          ? ActionDefinition.fromJson(json['onSubscriptionError'] as Map<String, dynamic>)
          : null,
      onSuccess: json['onSuccess'] != null
          ? ActionDefinition.fromJson(json['onSuccess'] as Map<String, dynamic>)
          : null,
      onError: json['onError'] != null
          ? ActionDefinition.fromJson(json['onError'] as Map<String, dynamic>)
          : null,
      id: json['id'] as String?,
      cancellable: json['cancellable'] as bool?,
      onCancel: json['onCancel'] != null
          ? ActionDefinition.fromJson(json['onCancel'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'action': action,
      'uri': uri,
      if (binding != null) 'binding': binding,
      if (method != null) 'method': method,
      if (target != null) 'target': target,
      if (data != null) 'data': data,
      if (bindResult != null) 'bindResult': bindResult,
      if (scope != null) 'scope': scope,
      if (autoUnsubscribe != null) 'autoUnsubscribe': autoUnsubscribe,
      if (onSubscriptionError != null)
        'onSubscriptionError': onSubscriptionError!.toJson(),
      if (onSuccess != null) 'onSuccess': onSuccess!.toJson(),
      if (onError != null) 'onError': onError!.toJson(),
      if (id != null) 'id': id,
      if (cancellable != null) 'cancellable': cancellable,
      if (onCancel != null) 'onCancel': onCancel!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'action': action,
        'uri': uri,
        if (binding != null) 'binding': binding!,
        if (method != null) 'method': method!,
        if (target != null) 'target': target!,
        if (data != null) 'data': data,
        if (bindResult != null) 'bindResult': bindResult!,
        if (scope != null) 'scope': scope!,
        if (autoUnsubscribe != null) 'autoUnsubscribe': autoUnsubscribe!,
        if (onSubscriptionError != null)
          'onSubscriptionError': onSubscriptionError!.toJson(),
        if (onSuccess != null) 'onSuccess': onSuccess!.toJson(),
        if (onError != null) 'onError': onError!.toJson(),
        if (id != null) 'id': id!,
        if (cancellable != null) 'cancellable': cancellable!,
        if (onCancel != null) 'onCancel': onCancel!.toJson(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResourceActionDefinition &&
          runtimeType == other.runtimeType &&
          action == other.action &&
          uri == other.uri &&
          binding == other.binding &&
          method == other.method &&
          target == other.target &&
          data == other.data &&
          bindResult == other.bindResult &&
          scope == other.scope &&
          autoUnsubscribe == other.autoUnsubscribe &&
          onSubscriptionError == other.onSubscriptionError &&
          onSuccess == other.onSuccess &&
          onError == other.onError &&
          id == other.id &&
          cancellable == other.cancellable &&
          onCancel == other.onCancel;

  @override
  int get hashCode =>
      action.hashCode ^
      uri.hashCode ^
      binding.hashCode ^
      method.hashCode ^
      target.hashCode ^
      data.hashCode ^
      bindResult.hashCode ^
      scope.hashCode ^
      autoUnsubscribe.hashCode;

  @override
  String toString() =>
      'ResourceActionDefinition(action: $action, uri: $uri, binding: $binding, '
      'method: $method, target: $target, data: $data, bindResult: $bindResult, scope: $scope)';
}

// ---------------------------------------------------------------------------
// DialogActionDefinition
// ---------------------------------------------------------------------------

/// Action that shows a dialog or bottom sheet
@immutable
class DialogActionDefinition extends ActionDefinition {
  /// The dialog widget: 'alertDialog', 'simpleDialog', 'customDialog',
  /// 'bottomSheet', 'snackBar', or a short form of one ('alert')
  final String dialogType;

  /// The dialog title
  final String? title;

  /// The dialog content text
  final String? content;

  /// Whether the dialog can be dismissed by tapping outside
  final bool? dismissible;

  /// Button definitions for the dialog
  final List<DialogButton>? actions;

  /// The child widget definition for custom dialogs and bottom sheets
  final WidgetDefinition? child;

  /// Every other property the dialog widget declares, as written
  final Map<String, dynamic>? properties;

  /// Action to execute when the dialog ends with nothing chosen
  final ActionDefinition? onDismiss;

  const DialogActionDefinition({
    required this.dialogType,
    this.title,
    this.content,
    this.dismissible,
    this.actions,
    this.child,
    this.properties,
    this.onDismiss,
  });

  @override
  String get type => 'dialog';

  /// Create a [DialogActionDefinition] from JSON
  ///
  /// Supports both flat and nested dialog structures:
  /// - Flat: `{type: "dialog", dialogType: "alert", title: "..."}`
  /// - Nested: `{type: "dialog", dialog: {type: "alert", title: "..."}}`
  factory DialogActionDefinition.fromJson(Map<String, dynamic> json) {
    // Support nested dialog structure: {type: "dialog", dialog: {type: "alert", ...}}
    final dialogMap = json['dialog'] as Map<String, dynamic>?;
    final source = dialogMap ?? json;

    // What the typed fields do not hold — `content` that is a widget, `width`,
    // `onClose` — is kept as it was written.
    final rest = <String, dynamic>{
      for (final entry in source.entries)
        if (!const {
          'type',
          'dialogType',
          'title',
          'dismissible',
          'actions',
          'child',
          'body',
          'onDismiss',
        }.contains(entry.key))
          if (entry.key != 'content' || entry.value is! String)
            entry.key: entry.value,
    };

    return DialogActionDefinition(
      dialogType: (dialogMap != null
              ? source['type'] as String?
              : source['dialogType'] as String?) ??
          'alert',
      title: source['title'] as String?,
      content:
          source['content'] is String ? source['content'] as String : null,
      dismissible: source['dismissible'] as bool?,
      actions: source['actions'] != null
          ? (source['actions'] as List)
              .map((e) =>
                  DialogButton.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : null,
      child: source['child'] != null
          ? WidgetDefinition.fromJson(source['child'] as Map<String, dynamic>)
          : source['body'] != null
              ? WidgetDefinition.fromJson(
                  source['body'] as Map<String, dynamic>)
              : null,
      properties: rest.isEmpty ? null : rest,
      onDismiss: json['onDismiss'] != null
          ? ActionDefinition.fromJson(json['onDismiss'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'dialog': {
        'type': dialogType,
        if (title != null) 'title': title,
        if (content != null) 'content': content,
        if (dismissible != null) 'dismissible': dismissible,
        if (actions != null)
          'actions': actions!.map((a) => a.toJson()).toList(),
        if (child != null) 'child': child!.toJson(),
        ...?properties,
      },
      if (onDismiss != null) 'onDismiss': onDismiss!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'dialogType': dialogType,
        if (title != null) 'title': title!,
        if (content != null) 'content': content!,
        if (dismissible != null) 'dismissible': dismissible!,
        if (actions != null)
          'actions': actions!.map((a) => a.toJson()).toList(),
        if (child != null) 'child': child!.toJson(),
        ...?properties,
        if (onDismiss != null) 'onDismiss': onDismiss!.toJson(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DialogActionDefinition &&
          runtimeType == other.runtimeType &&
          dialogType == other.dialogType &&
          title == other.title &&
          content == other.content &&
          dismissible == other.dismissible &&
          _dialogButtonListsEqual(actions, other.actions) &&
          child == other.child &&
          onDismiss == other.onDismiss &&
          jsonEquals(properties, other.properties);

  @override
  int get hashCode =>
      dialogType.hashCode ^
      title.hashCode ^
      content.hashCode ^
      dismissible.hashCode ^
      actions.hashCode ^
      child.hashCode;

  @override
  String toString() =>
      'DialogActionDefinition(dialogType: $dialogType, title: $title, '
      'content: $content, dismissible: $dismissible)';
}

// ---------------------------------------------------------------------------
// DialogButton
// ---------------------------------------------------------------------------

/// A button definition for use within a [DialogActionDefinition]
@immutable
class DialogButton {
  /// The button label text
  final String label;

  /// The action to perform: "close" string or ActionDefinition JSON map.
  /// Written as `onTap`; `action` is an older name of it.
  final dynamic action;

  /// Whether this is the primary (emphasized) button
  final bool? primary;

  const DialogButton({
    required this.label,
    this.action,
    this.primary,
  });

  /// Create a [DialogButton] from JSON
  factory DialogButton.fromJson(Map<String, dynamic> json) {
    return DialogButton(
      label: json['label'] as String? ?? '',
      action: json['onTap'] ?? json['action'],
      primary: json['primary'] as bool?,
    );
  }

  /// Serialize this button definition to JSON
  Map<String, dynamic> toJson() {
    return {
      'label': label,
      if (action != null)
        'onTap': action is ActionDefinition
            ? (action as ActionDefinition).toJson()
            : action,
      if (primary != null) 'primary': primary,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DialogButton && label == other.label && primary == other.primary;

  @override
  int get hashCode => label.hashCode ^ primary.hashCode;
}

// ---------------------------------------------------------------------------
// GroupActionDefinition
// ---------------------------------------------------------------------------

/// A group of actions: `batch`, `parallel` or `sequence`. A `cancel` ends it
/// with what is under way in it (04 §4.15).
@immutable
abstract class GroupActionDefinition extends ActionDefinition {
  const GroupActionDefinition({
    required this.actions,
    this.id,
    this.cancellable,
    this.onCancel,
  });

  /// The actions of the group.
  final List<ActionDefinition> actions;

  /// Id a `cancel` action targets; the type when null.
  final String? id;

  /// Whether a `cancel` action may end it.
  final bool? cancellable;

  /// Action to execute when it is cancelled.
  final ActionDefinition? onCancel;

  static ActionDefinition? _onCancelIn(Map<String, dynamic> json) =>
      json['onCancel'] != null
          ? ActionDefinition.fromJson(json['onCancel'] as Map<String, dynamic>)
          : null;

  Map<String, dynamic> get _cancellation => {
        if (id != null) 'id': id,
        if (cancellable != null) 'cancellable': cancellable,
        if (onCancel != null) 'onCancel': onCancel!.toJson(),
      };

  bool _isCancelledAs(GroupActionDefinition other) =>
      id == other.id &&
      cancellable == other.cancellable &&
      onCancel == other.onCancel;
}

// ---------------------------------------------------------------------------
// BatchActionDefinition
// ---------------------------------------------------------------------------

/// Action that executes multiple actions sequentially (legacy batch)
@immutable
class BatchActionDefinition extends GroupActionDefinition {
  /// Whether to execute actions sequentially (true) or in parallel (false)
  final bool sequential;

  /// Whether to stop execution on first error
  final bool stopOnError;

  const BatchActionDefinition({
    required super.actions,
    this.sequential = true,
    this.stopOnError = false,
    super.id,
    super.cancellable,
    super.onCancel,
  });

  @override
  String get type => 'batch';

  /// Create a [BatchActionDefinition] from JSON
  factory BatchActionDefinition.fromJson(Map<String, dynamic> json) {
    return BatchActionDefinition(
      actions: json['actions'] != null
          ? (json['actions'] as List)
              .map((e) => ActionDefinition.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
      sequential: json['sequential'] as bool? ?? true,
      stopOnError: json['stopOnError'] as bool? ?? false,
      id: json['id'] as String?,
      cancellable: json['cancellable'] as bool?,
      onCancel: GroupActionDefinition._onCancelIn(json),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'actions': actions.map((a) => a.toJson()).toList(),
      if (!sequential) 'sequential': sequential,
      if (stopOnError) 'stopOnError': stopOnError,
      ..._cancellation,
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      actions: actions.map((a) => a.toConfig()).toList(),
      parameters: {
        if (!sequential) 'sequential': sequential,
        if (stopOnError) 'stopOnError': stopOnError,
        ..._cancellation,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BatchActionDefinition &&
          runtimeType == other.runtimeType &&
          sequential == other.sequential &&
          stopOnError == other.stopOnError &&
          _isCancelledAs(other) &&
          _actionListsEqual(actions, other.actions);

  @override
  int get hashCode => Object.hash(
      actions.hashCode, sequential, stopOnError, id, cancellable, onCancel);

  @override
  String toString() =>
      'BatchActionDefinition(actions: [${actions.length} actions])';
}

// ---------------------------------------------------------------------------
// ConditionalActionDefinition
// ---------------------------------------------------------------------------

/// Action that conditionally executes one of two branches
@immutable
class ConditionalActionDefinition extends ActionDefinition {
  /// The condition expression to evaluate
  final String condition;

  /// Action to execute when condition is true
  final ActionDefinition thenAction;

  /// Action to execute when condition is false (optional)
  final ActionDefinition? elseAction;

  const ConditionalActionDefinition({
    required this.condition,
    required this.thenAction,
    this.elseAction,
  });

  @override
  String get type => 'conditional';

  /// Create a [ConditionalActionDefinition] from JSON
  factory ConditionalActionDefinition.fromJson(Map<String, dynamic> json) {
    return ConditionalActionDefinition(
      condition: json['condition'] as String? ?? '',
      thenAction:
          ActionDefinition.fromJson(json['then'] as Map<String, dynamic>),
      elseAction: json['else'] != null
          ? ActionDefinition.fromJson(json['else'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'condition': condition,
      'then': thenAction.toJson(),
      if (elseAction != null) 'else': elseAction!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      condition: condition,
      thenAction: thenAction.toConfig(),
      elseAction: elseAction?.toConfig(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConditionalActionDefinition &&
          runtimeType == other.runtimeType &&
          condition == other.condition &&
          thenAction == other.thenAction &&
          elseAction == other.elseAction;

  @override
  int get hashCode =>
      condition.hashCode ^ thenAction.hashCode ^ elseAction.hashCode;

  @override
  String toString() => 'ConditionalActionDefinition(condition: $condition, '
      'thenAction: $thenAction, elseAction: $elseAction)';
}

// ---------------------------------------------------------------------------
// NotificationActionDefinition
// ---------------------------------------------------------------------------

/// Action that shows a notification or snackbar
@immutable
class NotificationActionDefinition extends ActionDefinition {
  /// The notification message text
  final String message;

  /// The notification severity: 'info', 'success', 'warning', 'error'
  final String? severity;

  /// Display duration in milliseconds
  final int? duration;

  /// Notification position: 'top', 'bottom', 'center'
  final String? position;

  /// Action button for the notification
  final NotificationAction? action;

  const NotificationActionDefinition({
    required this.message,
    this.severity,
    this.duration,
    this.position,
    this.action,
  });

  @override
  String get type => 'notification';

  /// Create a [NotificationActionDefinition] from JSON
  factory NotificationActionDefinition.fromJson(Map<String, dynamic> json) {
    return NotificationActionDefinition(
      message: json['message'] as String? ?? '',
      severity: json['severity'] as String?,
      duration: json['duration'] as int?,
      position: json['position'] as String?,
      action: json['action'] != null
          ? NotificationAction.fromJson(json['action'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'message': message,
      if (severity != null) 'severity': severity,
      if (duration != null) 'duration': duration,
      if (position != null) 'position': position,
      if (action != null) 'action': action!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'message': message,
        if (severity != null) 'severity': severity!,
        if (duration != null) 'duration': duration!,
        if (position != null) 'position': position!,
        if (action != null) 'action': action!.toJson(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationActionDefinition &&
          runtimeType == other.runtimeType &&
          message == other.message &&
          severity == other.severity &&
          duration == other.duration &&
          position == other.position &&
          action == other.action;

  @override
  int get hashCode =>
      message.hashCode ^
      severity.hashCode ^
      duration.hashCode ^
      position.hashCode ^
      action.hashCode;

  @override
  String toString() =>
      'NotificationActionDefinition(message: $message, severity: $severity, '
      'duration: $duration)';
}

// ---------------------------------------------------------------------------
// ParallelActionDefinition
// ---------------------------------------------------------------------------

/// Action that executes multiple actions in parallel
@immutable
class ParallelActionDefinition extends GroupActionDefinition {
  /// Action to execute when all parallel actions complete
  final ActionDefinition? onAllComplete;

  /// Action to execute when any parallel action errors
  final ActionDefinition? onAnyError;

  const ParallelActionDefinition({
    required super.actions,
    this.onAllComplete,
    this.onAnyError,
    super.id,
    super.cancellable,
    super.onCancel,
  });

  @override
  String get type => 'parallel';

  /// Create a [ParallelActionDefinition] from JSON
  factory ParallelActionDefinition.fromJson(Map<String, dynamic> json) {
    return ParallelActionDefinition(
      actions: json['actions'] != null
          ? (json['actions'] as List)
              .map((e) => ActionDefinition.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
      onAllComplete: json['onAllComplete'] != null
          ? ActionDefinition.fromJson(
              json['onAllComplete'] as Map<String, dynamic>)
          : null,
      onAnyError: json['onAnyError'] != null
          ? ActionDefinition.fromJson(
              json['onAnyError'] as Map<String, dynamic>)
          : null,
      id: json['id'] as String?,
      cancellable: json['cancellable'] as bool?,
      onCancel: GroupActionDefinition._onCancelIn(json),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'actions': actions.map((a) => a.toJson()).toList(),
      if (onAllComplete != null) 'onAllComplete': onAllComplete!.toJson(),
      if (onAnyError != null) 'onAnyError': onAnyError!.toJson(),
      ..._cancellation,
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      actions: actions.map((a) => a.toConfig()).toList(),
      parameters: {
        if (onAllComplete != null) 'onAllComplete': onAllComplete!.toJson(),
        if (onAnyError != null) 'onAnyError': onAnyError!.toJson(),
        ..._cancellation,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParallelActionDefinition &&
          runtimeType == other.runtimeType &&
          onAllComplete == other.onAllComplete &&
          onAnyError == other.onAnyError &&
          _isCancelledAs(other) &&
          _actionListsEqual(actions, other.actions);

  @override
  int get hashCode => Object.hash(
      actions.hashCode, onAllComplete, onAnyError, id, cancellable, onCancel);

  @override
  String toString() =>
      'ParallelActionDefinition(actions: [${actions.length} actions])';
}

// ---------------------------------------------------------------------------
// SequenceActionDefinition
// ---------------------------------------------------------------------------

/// Action that executes multiple actions sequentially with ordering guarantees
@immutable
class SequenceActionDefinition extends GroupActionDefinition {
  /// Whether to stop execution on first error (Spec default: true)
  final bool stopOnError;

  /// Action to execute when the entire sequence completes
  final ActionDefinition? onComplete;

  const SequenceActionDefinition({
    required super.actions,
    this.stopOnError = true,
    this.onComplete,
    super.id,
    super.cancellable,
    super.onCancel,
  });

  @override
  String get type => 'sequence';

  /// Create a [SequenceActionDefinition] from JSON
  factory SequenceActionDefinition.fromJson(Map<String, dynamic> json) {
    return SequenceActionDefinition(
      actions: json['actions'] != null
          ? (json['actions'] as List)
              .map((e) => ActionDefinition.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
      stopOnError: json['stopOnError'] as bool? ?? true,
      onComplete: json['onComplete'] != null
          ? ActionDefinition.fromJson(
              json['onComplete'] as Map<String, dynamic>)
          : null,
      id: json['id'] as String?,
      cancellable: json['cancellable'] as bool?,
      onCancel: GroupActionDefinition._onCancelIn(json),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'actions': actions.map((a) => a.toJson()).toList(),
      if (!stopOnError) 'stopOnError': false,
      if (onComplete != null) 'onComplete': onComplete!.toJson(),
      ..._cancellation,
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      actions: actions.map((a) => a.toConfig()).toList(),
      parameters: {
        if (!stopOnError) 'stopOnError': false,
        if (onComplete != null) 'onComplete': onComplete!.toJson(),
        ..._cancellation,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SequenceActionDefinition &&
          runtimeType == other.runtimeType &&
          stopOnError == other.stopOnError &&
          onComplete == other.onComplete &&
          _isCancelledAs(other) &&
          _actionListsEqual(actions, other.actions);

  @override
  int get hashCode => Object.hash(
      actions.hashCode, stopOnError, onComplete, id, cancellable, onCancel);

  @override
  String toString() =>
      'SequenceActionDefinition(actions: [${actions.length} actions])';
}

// ---------------------------------------------------------------------------
// ClientActionDefinition
// ---------------------------------------------------------------------------

/// Action that invokes a client-side capability
///
/// Client actions have types like 'client.selectFile', 'client.readFile',
/// 'client.writeFile', 'client.httpRequest', 'client.getSystemInfo',
/// 'client.exec'. The [action] field IS the type for serialization.
@immutable
class ClientActionDefinition extends ActionDefinition {
  /// The client action identifier (e.g., 'client.selectFile', 'client.exec')
  /// This value is also used as the [type] for JSON serialization.
  final String action;

  /// Parameters to pass to the client action
  final Map<String, dynamic>? params;

  /// Action to execute on successful completion
  final ActionDefinition? onSuccess;

  /// Action to execute on error
  final ActionDefinition? onError;

  /// Confirmation message to display before executing (v1.1)
  final String? confirmMessage;

  /// Whether to require user confirmation before executing (v1.1)
  final bool? requireConfirmation;

  /// Id a `cancel` action targets; the type when null.
  final String? id;

  /// Whether a `cancel` action may end it.
  final bool? cancellable;

  /// Action to execute when it is cancelled.
  final ActionDefinition? onCancel;

  const ClientActionDefinition({
    required this.action,
    this.params,
    this.onSuccess,
    this.onError,
    this.confirmMessage,
    this.requireConfirmation,
    this.id,
    this.cancellable,
    this.onCancel,
  });

  @override
  String get type => action;

  /// Create a [ClientActionDefinition] from JSON
  factory ClientActionDefinition.fromJson(Map<String, dynamic> json) {
    // Parameters are written under `params` or beside the type; what stands
    // beside the type counts over the other.
    final params = <String, dynamic>{
      if (json['params'] is Map)
        ...Map<String, dynamic>.from(json['params'] as Map),
      for (final entry in json.entries)
        if (!const {
          'type',
          'params',
          'onSuccess',
          'onError',
          'confirmMessage',
          'requireConfirmation',
          'id',
          'cancellable',
          'onCancel',
        }.contains(entry.key))
          entry.key: entry.value,
    };
    return ClientActionDefinition(
      action: json['type'] as String? ?? '',
      params: params.isEmpty && json['params'] == null ? null : params,
      onSuccess: json['onSuccess'] != null
          ? ActionDefinition.fromJson(json['onSuccess'] as Map<String, dynamic>)
          : null,
      onError: json['onError'] != null
          ? ActionDefinition.fromJson(json['onError'] as Map<String, dynamic>)
          : null,
      confirmMessage: json['confirmMessage'] as String?,
      requireConfirmation: json['requireConfirmation'] as bool?,
      id: json['id'] as String?,
      cancellable: json['cancellable'] as bool?,
      onCancel: json['onCancel'] != null
          ? ActionDefinition.fromJson(json['onCancel'] as Map<String, dynamic>)
          : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': action,
      if (params != null) 'params': params,
      if (onSuccess != null) 'onSuccess': onSuccess!.toJson(),
      if (onError != null) 'onError': onError!.toJson(),
      if (confirmMessage != null) 'confirmMessage': confirmMessage,
      if (requireConfirmation != null)
        'requireConfirmation': requireConfirmation,
      if (id != null) 'id': id,
      if (cancellable != null) 'cancellable': cancellable,
      if (onCancel != null) 'onCancel': onCancel!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: action,
      parameters: {
        if (params != null) 'params': params!,
        if (onSuccess != null) 'onSuccess': onSuccess!.toJson(),
        if (onError != null) 'onError': onError!.toJson(),
        if (confirmMessage != null) 'confirmMessage': confirmMessage!,
        if (requireConfirmation != null)
          'requireConfirmation': requireConfirmation!,
        if (id != null) 'id': id!,
        if (cancellable != null) 'cancellable': cancellable!,
        if (onCancel != null) 'onCancel': onCancel!.toJson(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClientActionDefinition &&
          runtimeType == other.runtimeType &&
          action == other.action &&
          _mapsEqual(params, other.params) &&
          onSuccess == other.onSuccess &&
          onError == other.onError &&
          confirmMessage == other.confirmMessage &&
          requireConfirmation == other.requireConfirmation &&
          id == other.id &&
          cancellable == other.cancellable &&
          onCancel == other.onCancel;

  @override
  int get hashCode =>
      action.hashCode ^
      params.hashCode ^
      onSuccess.hashCode ^
      onError.hashCode ^
      confirmMessage.hashCode ^
      requireConfirmation.hashCode;

  @override
  String toString() =>
      'ClientActionDefinition(action: $action, params: $params, '
      'onSuccess: $onSuccess, onError: $onError)';
}

// ---------------------------------------------------------------------------
// ChannelActionDefinition
// ---------------------------------------------------------------------------

/// Action that controls a bidirectional communication channel (v1.1)
///
/// Channel actions reference a channel defined in the page's
/// `channels` configuration map. The [action] field stores 'start',
/// 'stop', 'toggle', 'restart', or 'send', and the JSON type is
/// constructed as 'channel.$action'.
@immutable
class ChannelActionDefinition extends ActionDefinition {
  /// The channel action: 'start', 'stop', 'toggle', 'restart', 'send'
  final String action;

  /// The channel name (key in the page's `channels` map)
  final String channel;

  /// What `send` sends: any JSON value or a binding.
  final dynamic data;

  /// Id a `cancel` action targets to stop the run this action starts.
  final String? id;

  /// The callbacks of the run this action starts (08 §8.6.4). Each holds an
  /// action, or a list of actions, as the document writes it.
  final Object? onMessage;
  final Object? onConnect;
  final Object? onDisconnect;
  final Object? onError;

  const ChannelActionDefinition({
    required this.action,
    required this.channel,
    this.data,
    this.id,
    this.onMessage,
    this.onConnect,
    this.onDisconnect,
    this.onError,
  });

  @override
  String get type => 'channel';

  /// Create a [ChannelActionDefinition] from JSON
  ///
  /// The operation is read from `action`, bare or with the `channel.` prefix,
  /// or from a `channel.<operation>` type. The payload is `payload`, and
  /// `data` is read as the same.
  factory ChannelActionDefinition.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'channel';
    final operation =
        type == 'channel' ? json['action'] as String? ?? 'start' : type;
    return ChannelActionDefinition(
      action: operation.replaceFirst('channel.', ''),
      channel: json['channel'] as String? ?? '',
      data: json.containsKey('data') ? json['data'] : json['payload'],
      id: json['id'] as String?,
      onMessage: json['onMessage'],
      onConnect: json['onConnect'],
      onDisconnect: json['onDisconnect'],
      onError: json['onError'],
    );
  }

  Map<String, dynamic> get _parameters => {
        'action': action,
        'channel': channel,
        if (data != null) 'data': data,
        if (id != null) 'id': id,
        if (onMessage != null) 'onMessage': onMessage,
        if (onConnect != null) 'onConnect': onConnect,
        if (onDisconnect != null) 'onDisconnect': onDisconnect,
        if (onError != null) 'onError': onError,
      };

  @override
  Map<String, dynamic> toJson() => {'type': type, ..._parameters};

  @override
  ActionConfig toConfig() => ActionConfig(type: type, parameters: _parameters);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChannelActionDefinition &&
          runtimeType == other.runtimeType &&
          jsonEquals(_parameters, other._parameters);

  @override
  int get hashCode => Object.hash(action, channel, id);

  @override
  String toString() =>
      'ChannelActionDefinition(action: $action, channel: $channel)';
}

// ---------------------------------------------------------------------------
// RetryStrategy
// ---------------------------------------------------------------------------

/// Retry strategy configuration for tool actions
@immutable
class RetryStrategy {
  /// Maximum number of retry attempts
  final int maxAttempts;

  /// Base delay between retries in milliseconds
  final int delay;

  /// Backoff strategy: 'fixed', 'linear', 'exponential'
  final String backoff;

  /// Multiplier for backoff calculation
  final num? multiplier;

  /// Maximum delay cap in milliseconds
  final int? maxDelay;

  /// List of error types/codes that trigger retry
  final List<String>? retryOn;

  const RetryStrategy({
    this.maxAttempts = 3,
    this.delay = 1000,
    this.backoff = 'exponential',
    this.multiplier,
    this.maxDelay,
    this.retryOn,
  });

  factory RetryStrategy.fromJson(Map<String, dynamic> json) {
    return RetryStrategy(
      maxAttempts: json['maxAttempts'] as int? ?? 3,
      delay: json['delay'] as int? ?? 1000,
      backoff: json['backoff'] as String? ?? 'exponential',
      multiplier: json['multiplier'] as num?,
      maxDelay: json['maxDelay'] as int?,
      retryOn: (json['retryOn'] as List<dynamic>?)?.cast<String>(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'maxAttempts': maxAttempts,
      'delay': delay,
      'backoff': backoff,
      if (multiplier != null) 'multiplier': multiplier,
      if (maxDelay != null) 'maxDelay': maxDelay,
      if (retryOn != null) 'retryOn': retryOn,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RetryStrategy &&
          maxAttempts == other.maxAttempts &&
          delay == other.delay &&
          backoff == other.backoff &&
          multiplier == other.multiplier &&
          maxDelay == other.maxDelay;

  @override
  int get hashCode =>
      maxAttempts.hashCode ^
      delay.hashCode ^
      backoff.hashCode ^
      multiplier.hashCode ^
      maxDelay.hashCode;

  @override
  String toString() =>
      'RetryStrategy(maxAttempts: $maxAttempts, delay: $delay, backoff: $backoff)';
}

// ---------------------------------------------------------------------------
// LoadingConfig
// ---------------------------------------------------------------------------

/// Loading state configuration for tool actions
@immutable
class LoadingConfig {
  /// State binding path to set loading status
  final String? binding;

  /// Loading indicator type: 'spinner', 'progress', 'skeleton'
  final String? indicator;

  /// Loading text to display alongside the indicator
  final String? text;

  const LoadingConfig({
    this.binding,
    this.indicator,
    this.text,
  });

  factory LoadingConfig.fromJson(Map<String, dynamic> json) {
    return LoadingConfig(
      binding: json['binding'] as String?,
      indicator: json['indicator'] as String?,
      text: json['text'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (binding != null) 'binding': binding,
      if (indicator != null) 'indicator': indicator,
      if (text != null) 'text': text,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LoadingConfig &&
          binding == other.binding &&
          indicator == other.indicator &&
          text == other.text;

  @override
  int get hashCode => binding.hashCode ^ indicator.hashCode ^ text.hashCode;

  @override
  String toString() =>
      'LoadingConfig(binding: $binding, indicator: $indicator, text: $text)';
}

// ---------------------------------------------------------------------------
// NotificationAction (for notification action buttons)
// ---------------------------------------------------------------------------

/// Action button for notification definitions
@immutable
class NotificationAction {
  /// The button label text
  final String label;

  /// Action to execute on a tap. Written as `onTap`; `click` is an older
  /// name of it.
  final ActionDefinition? click;

  const NotificationAction({
    required this.label,
    this.click,
  });

  factory NotificationAction.fromJson(Map<String, dynamic> json) {
    return NotificationAction(
      label: json['label'] as String? ?? '',
      click: (json['onTap'] ?? json['click']) != null
          ? ActionDefinition.fromJson(
              (json['onTap'] ?? json['click']) as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'label': label,
      if (click != null) 'onTap': click!.toJson(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationAction &&
          label == other.label &&
          click == other.click;

  @override
  int get hashCode => label.hashCode ^ click.hashCode;
}

// ---------------------------------------------------------------------------
// AnimationActionDefinition
// ---------------------------------------------------------------------------

/// Action that controls animations
@immutable
class AnimationActionDefinition extends ActionDefinition {
  /// Command to an animation the target declares itself: 'play', 'reverse',
  /// 'pause', 'resume', 'reset', 'stop'. Null where the action says what to
  /// animate.
  final String? action;

  /// Id of the widget to animate
  final String target;

  /// Property to animate, such as `opacity`
  final String? property;

  /// Ready-made animation, such as `fadeIn`
  final String? animation;

  /// Starting value; the current one when omitted
  final dynamic from;

  /// Ending value
  final dynamic to;

  /// Animation duration in milliseconds
  final int? duration;

  /// `AnimationCurve` name, or a cubic object
  final dynamic curve;

  /// Milliseconds before it starts
  final int? delay;

  /// How many times it runs in all, or 'infinite'
  final dynamic repeat;

  /// Whether every second run goes back
  final bool? reverse;

  /// Action to execute when the animation ends
  final ActionDefinition? onComplete;

  const AnimationActionDefinition({
    this.action,
    required this.target,
    this.property,
    this.animation,
    this.from,
    this.to,
    this.duration,
    this.curve,
    this.delay,
    this.repeat,
    this.reverse,
    this.onComplete,
  });

  @override
  String get type => 'animation';

  factory AnimationActionDefinition.fromJson(Map<String, dynamic> json) {
    return AnimationActionDefinition(
      action: json['action'] as String?,
      target: json['target'] as String? ?? '',
      property: json['property'] as String?,
      animation: json['animation'] as String?,
      from: json['from'],
      to: json['to'],
      duration: json['duration'] as int?,
      curve: json['curve'],
      delay: json['delay'] as int?,
      repeat: json['repeat'],
      reverse: json['reverse'] as bool?,
      onComplete: json['onComplete'] != null
          ? ActionDefinition.fromJson(json['onComplete'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> get _fields => {
        if (action != null) 'action': action,
        'target': target,
        if (property != null) 'property': property,
        if (animation != null) 'animation': animation,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
        if (duration != null) 'duration': duration,
        if (curve != null) 'curve': curve,
        if (delay != null) 'delay': delay,
        if (repeat != null) 'repeat': repeat,
        if (reverse != null) 'reverse': reverse,
        if (onComplete != null) 'onComplete': onComplete!.toJson(),
      };

  @override
  Map<String, dynamic> toJson() => {'type': type, ..._fields};

  @override
  ActionConfig toConfig() => ActionConfig(type: type, parameters: _fields);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimationActionDefinition &&
          jsonEquals(toJson(), other.toJson());

  @override
  int get hashCode => Object.hash(target, action, property, animation);

  @override
  String toString() =>
      'AnimationActionDefinition(target: $target, action: $action, '
      'property: $property, animation: $animation)';
}

// ---------------------------------------------------------------------------
// CancelActionDefinition
// ---------------------------------------------------------------------------

/// Action that cancels a running action by target ID
@immutable
class CancelActionDefinition extends ActionDefinition {
  /// The target action ID to cancel
  final String target;

  const CancelActionDefinition({
    required this.target,
  });

  @override
  String get type => 'cancel';

  factory CancelActionDefinition.fromJson(Map<String, dynamic> json) {
    return CancelActionDefinition(
      target: json['target'] as String? ?? '',
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'target': target,
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'target': target,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CancelActionDefinition && target == other.target;

  @override
  int get hashCode => target.hashCode;

  @override
  String toString() => 'CancelActionDefinition(target: $target)';
}

// ---------------------------------------------------------------------------
// PermissionRevokeActionDefinition
// ---------------------------------------------------------------------------

/// Action that revokes a permission
@immutable
class PermissionRevokeActionDefinition extends ActionDefinition {
  /// The permission types to revoke (e.g., ['file.read', 'http'])
  final List<String> permissions;

  /// Action to execute once they are revoked
  final ActionDefinition? onComplete;

  const PermissionRevokeActionDefinition({
    required this.permissions,
    this.onComplete,
  });

  @override
  String get type => 'permission';

  factory PermissionRevokeActionDefinition.fromJson(Map<String, dynamic> json) {
    // Support both singular 'permission' (old) and plural 'permissions' (design doc)
    final permissions = json['permissions'];
    final onComplete = json['onComplete'] != null
          ? ActionDefinition.fromJson(json['onComplete'] as Map<String, dynamic>)
          : null;
    if (permissions is List) {
      return PermissionRevokeActionDefinition(
        permissions: permissions.cast<String>(),
        onComplete: onComplete,
      );
    }
    final permission = json['permission'] as String?;
    return PermissionRevokeActionDefinition(
      permissions: permission != null ? [permission] : [],
      onComplete: onComplete,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'action': 'revoke',
      'permissions': permissions,
      if (onComplete != null) 'onComplete': onComplete!.toJson(),
    };
  }

  @override
  ActionConfig toConfig() {
    return ActionConfig(
      type: type,
      parameters: {
        'action': 'revoke',
        'permissions': permissions,
        if (onComplete != null) 'onComplete': onComplete!.toJson(),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PermissionRevokeActionDefinition &&
          onComplete == other.onComplete &&
          _listStrEquals(permissions, other.permissions);

  @override
  int get hashCode => permissions.hashCode;

  @override
  String toString() =>
      'PermissionRevokeActionDefinition(permissions: $permissions)';

  bool _listStrEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

// ---------------------------------------------------------------------------
// PlainActionDefinition
// ---------------------------------------------------------------------------

/// An action of the language with no class of its own — `sound.play`,
/// `media.seek`, `submit`, `event`, `payment` — held as it is written.
@immutable
class PlainActionDefinition extends ActionDefinition {
  @override
  final String type;

  /// Every field beside the type, as written
  final Map<String, dynamic> parameters;

  const PlainActionDefinition({
    required this.type,
    this.parameters = const {},
  });

  factory PlainActionDefinition.fromJson(Map<String, dynamic> json) {
    return PlainActionDefinition(
      type: json['type'] as String,
      parameters: {...json}..remove('type'),
    );
  }

  @override
  Map<String, dynamic> toJson() => {'type': type, ...parameters};

  @override
  ActionConfig toConfig() =>
      ActionConfig(type: type, parameters: {...parameters});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlainActionDefinition && jsonEquals(toJson(), other.toJson());

  @override
  int get hashCode => Object.hash(type, parameters.length);

  @override
  String toString() =>
      'PlainActionDefinition(type: $type, parameters: $parameters)';
}

// ---------------------------------------------------------------------------
// Shared equality helpers (top-level private functions)
// ---------------------------------------------------------------------------

/// Compare two nullable maps for equality
bool _mapsEqual(Map<String, dynamic>? a, Map<String, dynamic>? b) {
  if (identical(a, b)) return true;
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (final key in a.keys) {
    if (!b.containsKey(key) || a[key] != b[key]) return false;
  }
  return true;
}

/// Compare two nullable lists of [ActionDefinition] for equality
bool _actionListsEqual(List<ActionDefinition>? a, List<ActionDefinition>? b) {
  if (identical(a, b)) return true;
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Compare two nullable lists of [DialogButton] for equality
bool _dialogButtonListsEqual(List<DialogButton>? a, List<DialogButton>? b) {
  if (identical(a, b)) return true;
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Deep equality check for lists of maps
// ignore: unused_element
bool _deepEquals(List<Map<String, dynamic>>? a, List<Map<String, dynamic>>? b) {
  if (identical(a, b)) return true;
  if (a == null && b == null) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (!_mapsEqual(a[i], b[i])) return false;
  }
  return true;
}
