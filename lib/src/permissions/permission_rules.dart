/// The standard permission policy as pure rules (MCP UI DSL 08 §8.4).
///
/// A host applies these inside its own parts. Nothing here opens a window,
/// stores a value or performs an operation.
library permission_rules;

import 'decision_records.dart';
import 'permission_checker.dart';
import 'permissions_config.dart';
import 'trust_level.dart';

/// Permission category names (08 §8.4.1).
abstract final class PermissionCategories {
  static const String fileRead = 'file.read';
  static const String fileWrite = 'file.write';
  static const String http = 'network.http';
  static const String websocket = 'network.websocket';
  static const String exec = 'system.exec';
  static const String clipboard = 'system.clipboard';
  static const String notification = 'system.notification';
  static const String systemInfo = 'system.info';
  static const String microphone = 'system.microphone';

  static const Set<String> all = {
    fileRead,
    fileWrite,
    http,
    websocket,
    exec,
    clipboard,
    notification,
    systemInfo,
    microphone,
  };
}

/// Permission status words (08 §8.4.5).
abstract final class PermissionStatus {
  static const String granted = 'granted';
  static const String denied = 'denied';
  static const String pending = 'pending';
  static const String revoked = 'revoked';
  static const String unavailable = 'unavailable';
}

/// Rules of the standard policy.
abstract final class PermissionRules {
  /// The canonical category name of [permission], which a document may write
  /// in camel, kebab or snake case (`fileRead` → `file.read`). A name that is
  /// no category comes back unchanged.
  static String canonicalName(String permission) {
    switch (permission.toLowerCase()) {
      case 'fileread':
      case 'file-read':
      case 'file_read':
      case 'file.read':
        return PermissionCategories.fileRead;
      case 'filewrite':
      case 'file-write':
      case 'file_write':
      case 'file.write':
        return PermissionCategories.fileWrite;
      case 'httprequest':
      case 'http-request':
      case 'http_request':
      case 'network':
      case 'http':
      case 'network.http':
        return PermissionCategories.http;
      case 'websocket':
      case 'web-socket':
      case 'web_socket':
      case 'network.websocket':
        return PermissionCategories.websocket;
      case 'shellexec':
      case 'shell-exec':
      case 'shell_exec':
      case 'exec':
      case 'shell':
      case 'system.exec':
        return PermissionCategories.exec;
      case 'clipboardread':
      case 'clipboardwrite':
      case 'clipboard-read':
      case 'clipboard-write':
      case 'clipboard':
      case 'system.clipboard':
        return PermissionCategories.clipboard;
      case 'notification':
      case 'system.notification':
        return PermissionCategories.notification;
      case 'systeminfo':
      case 'system-info':
      case 'system_info':
      case 'system.info':
        return PermissionCategories.systemInfo;
      case 'microphone':
      case 'system.microphone':
        return PermissionCategories.microphone;
      default:
        return permission;
    }
  }

  /// The trust level that opens [permission] (08 §8.4.3). A clipboard write
  /// sits one level above a read, so [write] matters for that category only.
  static TrustLevel requiredLevel(String permission, {bool write = false}) {
    switch (canonicalName(permission)) {
      case PermissionCategories.systemInfo:
      case PermissionCategories.notification:
        return TrustLevel.basic;
      case PermissionCategories.clipboard:
        return write ? TrustLevel.elevated : TrustLevel.basic;
      case PermissionCategories.fileRead:
      case PermissionCategories.http:
      case PermissionCategories.websocket:
      case PermissionCategories.microphone:
        return TrustLevel.elevated;
      default:
        return TrustLevel.full;
    }
  }

  /// Whether [level] opens [permission].
  static bool trustAllows(TrustLevel level, String permission,
          {bool write = false}) =>
      level.index >= requiredLevel(permission, write: write).index;

  /// The declaration in effect on a page: the page's categories laid over
  /// the application's (08 §8.4.2).
  static PermissionsConfig? inEffect(
          PermissionsConfig? application, PermissionsConfig? page) =>
      PermissionsConfig.inEffect(application, page);

  /// Weighs a client action against one declaration. [params] are the
  /// action's resolved parameters.
  /// [dslVersion] is the version the document declares, where it is known.
  static PermissionResult check(String actionType, Map<String, dynamic> params,
          PermissionsConfig? declaration, {String? dslVersion}) =>
      PermissionChecker(declaration, dslVersion: dslVersion)
          .checkAction(actionType, params);

  /// Weighs a channel against one declaration (08 §8.6.2).
  static PermissionResult checkChannel(String channelType,
          Map<String, dynamic>? params, PermissionsConfig? declaration,
          {String? dslVersion}) =>
      PermissionChecker(declaration, dslVersion: dslVersion)
          .checkChannel(channelType, params);

  /// The same over the declarations of every scope enclosing the action,
  /// then its own: each must admit (08 §8.8.2). The first refusal is the
  /// answer; where all admit, the action's own declaration's answer is.
  static PermissionResult checkChain(String actionType,
      Map<String, dynamic> params, List<PermissionsConfig?> chain,
      {String? dslVersion}) {
    PermissionResult? last;
    for (final declaration in chain) {
      last = check(actionType, params, declaration, dslVersion: dslVersion);
      if (!last.allowed) return last;
    }
    return last ?? check(actionType, params, null, dslVersion: dslVersion);
  }

  /// Whether [declaration] asks for the person's consent for [permission];
  /// null where the declaration leaves the category out.
  static bool? asksConsent(String permission, PermissionsConfig? declaration) {
    if (declaration == null) return null;
    switch (canonicalName(permission)) {
      case PermissionCategories.fileRead:
        return declaration.fileRead == null
            ? null
            : declaration.fileRead!.requireConfirmation ?? false;
      case PermissionCategories.fileWrite:
        // A write waits for the person's consent unless the declaration
        // says otherwise, as the checker weighs it.
        return declaration.fileWrite == null
            ? null
            : declaration.fileWrite!.requireConfirmation ?? true;
      case PermissionCategories.http:
        return declaration.http == null ? null : false;
      case PermissionCategories.websocket:
        return declaration.websocket == null ? null : false;
      case PermissionCategories.exec:
        return declaration.shell?.requireConfirmation;
      case PermissionCategories.clipboard:
        return declaration.clipboard == true ? false : null;
      case PermissionCategories.notification:
        return declaration.notification == true ? false : null;
      case PermissionCategories.systemInfo:
        return declaration.systemInfo == true ? false : null;
      case PermissionCategories.microphone:
        return declaration.microphone == true
            ? declaration.microphoneRequiresConfirmation ?? true
            : null;
      default:
        return null;
    }
  }

  /// The scope a decision about [actionType] is stored under: the path, the
  /// host or the executable its [params] name. Null where the decision is for
  /// the category as a whole.
  static String? scopeKey(String actionType, Map<String, dynamic> params) {
    switch (actionType) {
      case 'client.readFile':
      case 'client.writeFile':
      case 'client.selectFile':
      case 'client.listFiles':
        return params['path'] as String?;
      case 'client.httpRequest':
        final url = params['url'] as String?;
        return url == null ? null : Uri.tryParse(url)?.host;
      case 'client.exec':
        final command = params['command'] as String?;
        return command == null
            ? null
            : PermissionChecker.commandWords(command).firstOrNull;
      default:
        return null;
    }
  }

  /// The status word of [permission] from what a host holds (08 §8.4.5): the
  /// one an action under it would meet.
  ///
  /// [offered] is whether the host can perform the category at all.
  /// [decisions] are the stored decisions of the scope the status is read
  /// for, keyed as [DecisionRecords.entryKey] writes them. [sessionGranted]
  /// are the categories the host granted: a grant answers for the person's
  /// consent and stands in for a category the declaration leaves out, but
  /// not against what the person decided. [unreadable] is whether what was
  /// decided before could not be read: what nothing answers is then
  /// `pending`.
  ///
  /// The decision made for the category as a whole counts and, with a
  /// [scope], the one made for that scope before it. Without a scope an
  /// answer about one target says nothing of the category, unless every
  /// target the declaration names has the same one ([decidedForAll]).
  static String status(
    String permission, {
    required bool offered,
    required TrustLevel level,
    required PermissionsConfig? declaration,
    Map<String, StoredDecision> decisions = const {},
    Set<String> sessionGranted = const {},
    bool unreadable = false,
    String? scope,
    DateTime? now,
  }) {
    final type = canonicalName(permission);
    if (!PermissionCategories.all.contains(type)) {
      return PermissionStatus.unavailable;
    }
    if (!offered) return PermissionStatus.unavailable;
    if (!trustAllows(level, type)) return PermissionStatus.unavailable;
    final asks = asksConsent(type, declaration);
    final hostGranted = sessionGranted.contains(type);
    if (asks == null && !hostGranted) return PermissionStatus.unavailable;

    final at = now ?? DateTime.now();
    String? answer(String key) {
      final decision = decisions[key];
      return decision == null || decision.isExpired(at)
          ? null
          : _wordOf(decision);
    }

    // What was decided for the target answers before what was decided for
    // the category.
    final decided = scope == null
        ? decidedForAll(type, declaration, answer) ?? answer(type)
        : answer(DecisionRecords.entryKey(type, scope)) ?? answer(type);
    if (decided != null) return decided;
    if (unreadable) return PermissionStatus.pending;
    if (hostGranted) return PermissionStatus.granted;
    return asks! ? PermissionStatus.pending : PermissionStatus.granted;
  }

  static String _wordOf(StoredDecision decision) => decision.revoked
      ? PermissionStatus.revoked
      : decision.granted
          ? PermissionStatus.granted
          : PermissionStatus.denied;

  /// The answer every target [declaration] names for [permission] has, where
  /// it names them one by one — hosts without a wildcard — and all have the
  /// same: together they are the category as declared. Null otherwise.
  ///
  /// [answerOf] gives the status word of the live decision kept under a
  /// [DecisionRecords.entryKey], or null where there is none.
  static String? decidedForAll(
    String permission,
    PermissionsConfig? declaration,
    String? Function(String entryKey) answerOf,
  ) {
    final type = canonicalName(permission);
    final hosts = switch (type) {
      PermissionCategories.http => declaration?.http?.allowedDomains,
      PermissionCategories.websocket =>
        declaration?.websocket?.allowedDomains,
      _ => null,
    };
    if (hosts == null || hosts.isEmpty) return null;
    if (hosts.any((host) => host.contains('*'))) return null;
    final answers = {
      for (final host in hosts)
        answerOf(DecisionRecords.entryKey(type, host)),
    };
    return answers.length == 1 ? answers.single : null;
  }
}
