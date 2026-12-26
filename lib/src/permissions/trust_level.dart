/// Trust levels for MCP UI DSL v1.1
///
/// Defines hierarchical trust levels that control access to
/// permission-gated features and actions.
library trust_level;

import 'permission_rules.dart';

/// Represents the trust level granted to a UI context
///
/// Trust levels are hierarchical - higher levels include all
/// permissions of lower levels.
enum TrustLevel {
  /// No trust - all permission-gated features are denied
  untrusted,

  /// Basic trust - standard UI interactions allowed
  basic,

  /// Elevated trust - file and network access allowed with confirmation
  elevated,

  /// Full trust - all actions allowed without confirmation
  full,
}

/// Manages the current trust level and validates permission requirements
class TrustLevelManager {
  TrustLevel _currentLevel = TrustLevel.basic;

  /// The current trust level
  TrustLevel get currentLevel => _currentLevel;

  /// Set the trust level
  void setLevel(TrustLevel level) {
    _currentLevel = level;
  }

  /// Check if current level meets required level
  ///
  /// Returns true if the current trust level is equal to or higher
  /// than the [required] level.
  bool meetsLevel(TrustLevel required) {
    return _currentLevel.index >= required.index;
  }

  /// The trust level [permissionType] requires (08 §8.4.3), in any of its
  /// spellings. A clipboard write is asked for as `system.clipboard.write`;
  /// plain `system.clipboard` is a read.
  TrustLevel getRequiredLevel(String permissionType) {
    for (final (suffix, write) in const [('.write', true), ('.read', false)]) {
      if (!permissionType.endsWith(suffix)) continue;
      final name = permissionType.substring(
          0, permissionType.length - suffix.length);
      if (PermissionRules.canonicalName(name) ==
          PermissionCategories.clipboard) {
        return PermissionRules.requiredLevel(name, write: write);
      }
    }
    return PermissionRules.requiredLevel(permissionType,
        write: permissionType.toLowerCase().contains('clipboard') &&
            permissionType.toLowerCase().endsWith('write'));
  }

  /// Check if the current trust level allows a specific permission type
  ///
  /// Convenience method that combines [getRequiredLevel] and [meetsLevel].
  bool isPermissionAllowed(String permissionType) {
    final required = getRequiredLevel(permissionType);
    return meetsLevel(required);
  }

  /// Reset trust level to default (basic)
  void reset() {
    _currentLevel = TrustLevel.basic;
  }

  @override
  String toString() {
    return 'TrustLevelManager(level: ${_currentLevel.name})';
  }
}

/// Controls when permission requests are presented to the user
///
/// Maps to the progressive permission request timing strategy
/// defined in the design document.
enum PermissionRequestTiming {
  /// Request permission when the action first needs it (Core)
  justInTime,

  /// Request permission at startup before any interaction (Standard)
  upfront,

  /// Request permission with explanation when user triggers related UI (Standard)
  contextual,
}

/// Controls how permission prompts are displayed to the user
///
/// Different variants provide different levels of interruption
/// and visual prominence.
enum PermissionPromptVariant {
  /// Full modal dialog that blocks interaction until resolved (Core)
  modal,

  /// Non-blocking inline prompt embedded in the UI (Standard)
  inline,

  /// Persistent banner at the top or bottom of the screen (Standard)
  banner,
}
