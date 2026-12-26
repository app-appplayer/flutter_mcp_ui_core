/// The stored record of permission decisions.
///
/// The format is the one released runtimes wrote, so a host that takes the
/// record over reads what a person already decided.
library decision_records;

import 'dart:convert';

import 'package:path/path.dart' as p;

import 'permission_checker.dart';

/// One stored decision about a permission, for a scope or for the category
/// as a whole.
class StoredDecision {
  const StoredDecision({
    required this.granted,
    required this.decidedAt,
    this.revoked = false,
    this.expiresAt,
    this.remember = false,
    this.scope,
  });

  /// Whether the person allowed it.
  final bool granted;

  /// Whether this marks a grant the person took back.
  final bool revoked;

  final DateTime decidedAt;

  /// When the decision stops counting; null for no expiry.
  final DateTime? expiresAt;

  /// Whether the person asked for the decision to be kept.
  final bool remember;

  /// The path, host or executable the decision is for; null for the whole
  /// category.
  final String? scope;

  bool isExpired(DateTime now) => expiresAt != null && now.isAfter(expiresAt!);

  factory StoredDecision.fromJson(Map<String, dynamic> json) => StoredDecision(
        granted: json['granted'] as bool,
        revoked: json['revoked'] as bool? ?? false,
        decidedAt: DateTime.parse(json['decidedAt'] as String),
        expiresAt: json['expiresAt'] != null
            ? DateTime.parse(json['expiresAt'] as String)
            : null,
        remember: json['remember'] as bool? ?? false,
        scope: json['scope'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'granted': granted,
        if (revoked) 'revoked': true,
        'decidedAt': decidedAt.toIso8601String(),
        if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
        'remember': remember,
        if (scope != null) 'scope': scope,
      };
}

/// Keys and encoding of the stored record.
abstract final class DecisionRecords {
  static const String _prefix = 'mcp_permission_';

  /// The key the record of one server's decisions is kept under. With no
  /// server identity the record is the unscoped one.
  static String storageKey(String? serverId) =>
      serverId != null && serverId.isNotEmpty
          ? '$_prefix${serverId}_decisions'
          : '${_prefix}decisions';

  /// Whether [key] is a decision record of any server.
  static bool isRecordKey(String key) =>
      key.startsWith(_prefix) && key.endsWith('decisions');

  /// The key of one decision inside a record.
  ///
  /// One target has one key however it is written: a host in any case, a
  /// path with or without `./`, an executable with or without quotes.
  static String entryKey(String permission, String? scope) {
    if (scope == null) return permission;
    final target = switch (permission.split('.').first) {
      'network' => scope.toLowerCase(),
      'file' => p.normalize(scope),
      _ when permission == 'system.exec' =>
        PermissionChecker.commandWords(scope).firstOrNull ?? scope,
      _ => scope,
    };
    return '$permission:$target';
  }

  /// [key] as [entryKey] writes it, for one an earlier version wrote.
  static String _asWritten(String key) {
    final at = key.indexOf(':');
    return at < 0 ? key : entryKey(key.substring(0, at), key.substring(at + 1));
  }

  /// Decodes a record. Text that is not a record decodes as empty, and an
  /// entry that is not a decision is left out.
  static Map<String, StoredDecision> decode(String? json) {
    if (json == null || json.isEmpty) return {};
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      return {};
    }
    if (decoded is! Map) return {};
    final result = <String, StoredDecision>{};
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      try {
        final decision =
            StoredDecision.fromJson(Map<String, dynamic>.from(value));
        // Two spellings of one target: what was decided last holds.
        final key = _asWritten(entry.key.toString());
        final held = result[key];
        if (held == null || !held.decidedAt.isAfter(decision.decidedAt)) {
          result[key] = decision;
        }
      } on Object {
        continue;
      }
    }
    return result;
  }

  static String encode(Map<String, StoredDecision> decisions) => jsonEncode(
      decisions.map((key, decision) => MapEntry(key, decision.toJson())));
}
