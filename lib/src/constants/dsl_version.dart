/// MCP UI DSL version contract.
///
/// Core owns the single source of truth for the DSL version. Runtime and
/// generator consume these constants; they do not declare their own.
class MCPUIDSLVersion {
  /// Highest DSL version this package implements (2-part `major.minor`).
  /// It is the level a runtime reports for itself (`{{runtime.version}}`).
  static const String current = '1.5';

  /// Oldest DSL version a document may declare, and the version an omitted
  /// or unrecognised stamp resolves to (spec §1.7.1). A document is judged by
  /// the contract it declares (§1.7.5); the oldest contract is the one every
  /// published document already satisfies, so defaulting to it never closes
  /// a document that opens today.
  static const String minimum = '1.0';

  /// Every DSL version a document may declare (2-part `major.minor`). Each
  /// version contains the ones before it, so [current] implements them all.
  static const List<String> supported = [
    '1.0',
    '1.1',
    '1.2',
    '1.3',
    '1.4',
    '1.5',
  ];

  /// What each DSL version introduced.
  static const Map<String, String> changelog = {
    '1.0': 'Application and page definitions, routing, widgets, data '
        'binding and expressions, and the core action system.',
    '1.1': 'Client actions and bindings, permissions, channels, static '
        'templates, responsive layout, event propagation, validation.',
    '1.2': 'Application metadata, `ui://app/info`, `bundle://` assets and '
        'bundle serving.',
    '1.3': 'Modern theme system, dashboard compact rendering, templates, '
        'route transitions.',
    '1.4': 'Asset and icon references as primitives (AssetRef / IconRef), '
        'multi-origin composition (`view`, ambient origin), navigation '
        '`openUrl`, qrCode / barcode / pdfViewer, and a Color primitive that '
        'is checked wherever a color is taken.',
    '1.5': 'The contract between a runtime and its host: outside operations, '
        'windows and words are the host\'s, permissions are a vocabulary the '
        'runtime parses and a standard policy the host applies. The document '
        'format is the 1.4 format.',
  };

  /// Whether [version] is a DSL version a document may declare. Accepts both
  /// 2-part (`1.3`) and 3-part (`1.3.0`) forms — comparison uses
  /// `major.minor` only.
  static bool isCompatible(String version) {
    final normalized = _normalize(version);
    return supported.contains(normalized);
  }

  /// Get the latest compatible version.
  static String getLatestCompatible() => current;

  /// Resolve the `version` a DSL document declares (spec §1.7.1):
  /// - a supported version resolves to itself;
  /// - a later minor of the same major resolves to [current];
  /// - anything else — absent, not a string, another major, a string that is
  ///   not a version (an application's release number) — resolves to
  ///   [minimum]. The caller reports it; it never rejects the document.
  static String resolve(Object? raw) {
    if (raw is! String) return minimum;
    final normalized = _normalize(raw.trim());
    if (supported.contains(normalized)) return normalized;
    if (_isLaterMinor(normalized)) return current;
    return minimum;
  }

  /// Whether the version a document declares, resolved by [resolve], is
  /// [version] or later. A host or a runtime that behaves differently from
  /// one version on decides by this, so a document written against an
  /// earlier version keeps the behaviour it was written for (spec §1.7.5).
  static bool isAtLeast(Object? declared, String version) {
    List<int> parts(String v) =>
        _normalize(v).split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final have = parts(resolve(declared));
    final want = parts(version);
    if (have[0] != want[0]) return have[0] > want[0];
    return have[1] >= want[1];
  }

  static bool _isLaterMinor(String normalized) {
    final parts = normalized.split('.');
    final cur = current.split('.');
    if (parts.length != 2) return false;
    final major = int.tryParse(parts[0]);
    final minor = int.tryParse(parts[1]);
    if (major == null || minor == null) return false;
    return major == int.parse(cur[0]) && minor > int.parse(cur[1]);
  }

  /// Normalize a version string to 2-part `major.minor` form. Accepts
  /// both `1.3` and `1.3.0` input.
  static String _normalize(String version) {
    final parts = version.split('.');
    if (parts.length >= 2) {
      return '${parts[0]}.${parts[1]}';
    }
    return version;
  }
}

/// Channel action type constants for the MCP UI DSL.
///
/// These action types control bidirectional communication channels.
class ChannelActionTypes {
  ChannelActionTypes._();

  /// Start a channel
  static const String start = 'channel.start';

  /// Stop a channel
  static const String stop = 'channel.stop';

  /// Toggle a channel on/off
  static const String toggle = 'channel.toggle';

  /// Restart a channel (stop and start)
  static const String restart = 'channel.restart';

  /// Send data to a channel
  static const String send = 'channel.send';

  /// All channel action types
  static const List<String> all = [start, stop, toggle, restart, send];

  /// Check if an action type is a channel action
  static bool isChannelAction(String? actionType) {
    if (actionType == null) return false;
    return actionType.startsWith('channel.');
  }
}
