/// The `permissions` declaration of a page or an application
/// (MCP UI DSL 08 §8.4.2), as parsed.
library permissions_config;

import 'declared_path.dart';
import 'permission_rules.dart';
import 'trust_level.dart';

/// One entry of a `permissions` declaration that is not read: where it is
/// and why. The entry declares nothing; the document is not rejected.
class PermissionDeclarationProblem {
  const PermissionDeclarationProblem(this.path, this.message);

  /// The entry, from the document: `permissions.network`.
  final String path;

  /// Why it is not read and what follows.
  final String message;

  @override
  String toString() => '$path: $message';
}

class PermissionsConfig {
  /// File read permission settings
  final FilePermissionConfig? fileRead;

  /// File write permission settings
  final FilePermissionConfig? fileWrite;

  /// HTTP permission settings
  final HttpPermissionConfig? http;

  /// WebSocket permission settings: the hosts a `client.websocket` channel
  /// may reach (`network.websocket`).
  final HttpPermissionConfig? websocket;

  /// Shell execution permission settings
  final ShellPermissionConfig? shell;

  /// Clipboard permission settings
  final bool? clipboard;

  /// Notification permission settings
  final bool? notification;

  /// Whether the capture of `voiceInput` is declared (`system.microphone`).
  final bool? microphone;

  /// `requireConfirmation` of `system.microphone`; null where not written.
  final bool? microphoneRequiresConfirmation;

  /// System info permission settings
  final bool? systemInfo;

  /// The items a `system.info` declaration lists (`["platform", "memory"]`):
  /// only these are handed back. Null when the declaration names no items,
  /// which covers every item.
  final List<String>? systemInfoItems;

  /// When each declared category is asked for (`requestTiming`, §8.4.2),
  /// keyed by category name ([PermissionCategories]). A category that is not
  /// a key is asked for just in time.
  final Map<String, PermissionRequestTiming> requestTimings;

  PermissionsConfig({
    this.fileRead,
    this.fileWrite,
    this.http,
    this.websocket,
    this.shell,
    this.clipboard,
    this.notification,
    this.microphone,
    this.microphoneRequiresConfirmation,
    this.systemInfo,
    this.systemInfoItems,
    this.requestTimings = const {},
  });

  /// When [category] is asked for (§8.4.4).
  PermissionRequestTiming timingOf(String category) =>
      requestTimings[category] ?? PermissionRequestTiming.justInTime;

  /// The declared categories asked for when the page opens (§8.4.4).
  List<String> get upfront => [
        for (final entry in requestTimings.entries)
          if (entry.value == PermissionRequestTiming.upfront) entry.key,
      ];

  /// The declaration in effect on a page: each category the [page] declares
  /// is the page's, and each one it leaves out is the [application]'s
  /// (§8.4.2). Null when neither declares anything.
  static PermissionsConfig? inEffect(
    PermissionsConfig? application,
    PermissionsConfig? page,
  ) {
    if (page == null || identical(page, application)) return application;
    if (application == null) return page;
    final pageInfo = page.systemInfo != null;
    // A category's timing follows the declaration the category came from.
    final fromPage = <String, bool>{
      PermissionCategories.fileRead: page.fileRead != null,
      PermissionCategories.fileWrite: page.fileWrite != null,
      PermissionCategories.http: page.http != null,
      PermissionCategories.websocket: page.websocket != null,
      PermissionCategories.exec: page.shell != null,
      PermissionCategories.clipboard: page.clipboard != null,
      PermissionCategories.notification: page.notification != null,
      PermissionCategories.systemInfo: pageInfo,
      PermissionCategories.microphone: page.microphone != null,
    };
    final timings = <String, PermissionRequestTiming>{};
    fromPage.forEach((category, isPage) {
      final timing =
          (isPage ? page : application).requestTimings[category];
      if (timing != null) timings[category] = timing;
    });
    return PermissionsConfig(
      requestTimings: timings,
      fileRead: page.fileRead ?? application.fileRead,
      fileWrite: page.fileWrite ?? application.fileWrite,
      http: page.http ?? application.http,
      websocket: page.websocket ?? application.websocket,
      shell: page.shell ?? application.shell,
      clipboard: page.clipboard ?? application.clipboard,
      notification: page.notification ?? application.notification,
      microphone: page.microphone ?? application.microphone,
      microphoneRequiresConfirmation: page.microphone != null
          ? page.microphoneRequiresConfirmation
          : application.microphoneRequiresConfirmation,
      systemInfo: pageInfo ? page.systemInfo : application.systemInfo,
      systemInfoItems:
          pageInfo ? page.systemInfoItems : application.systemInfoItems,
    );
  }

  /// Reads a declaration in any of its three spellings: the nested form of
  /// the specification (`{"file": {"read": {...}}}`, §8.4.2), the dotted
  /// category name (`"file.read"`, §8.4.1) and the short name (`fileRead`).
  factory PermissionsConfig.fromJson(Map<String, dynamic> json) {
    final fileRead = _category(json, PermissionCategories.fileRead);
    final fileWrite = _category(json, PermissionCategories.fileWrite);
    final http = _category(json, PermissionCategories.http);
    final websocket = _category(json, PermissionCategories.websocket);
    final shell = _category(json, PermissionCategories.exec);
    final info = _category(json, PermissionCategories.systemInfo);
    final clipboard = _category(json, PermissionCategories.clipboard);
    final notification = _category(json, PermissionCategories.notification);
    final microphone = _category(json, PermissionCategories.microphone);
    final infoItems = info is Map ? info['items'] : info;
    final timings = <String, PermissionRequestTiming>{};
    void timing(String category, dynamic declared) {
      if (declared is! Map) return;
      final parsed = _timing(declared['requestTiming']);
      if (parsed != null) timings[category] = parsed;
    }

    timing(PermissionCategories.fileRead, fileRead);
    timing(PermissionCategories.fileWrite, fileWrite);
    timing(PermissionCategories.http, http);
    timing(PermissionCategories.websocket, websocket);
    timing(PermissionCategories.exec, shell);
    timing(PermissionCategories.clipboard, clipboard);
    timing(PermissionCategories.notification, notification);
    timing(PermissionCategories.systemInfo, info);
    timing(PermissionCategories.microphone, microphone);
    return PermissionsConfig(
      requestTimings: timings,
      fileRead: fileRead is Map
          ? FilePermissionConfig.fromJson(Map<String, dynamic>.from(fileRead))
          : null,
      fileWrite: fileWrite is Map
          ? FilePermissionConfig.fromJson(Map<String, dynamic>.from(fileWrite))
          : null,
      http: http is Map
          ? HttpPermissionConfig.fromJson(Map<String, dynamic>.from(http))
          : null,
      websocket: websocket is Map
          ? HttpPermissionConfig.fromJson(Map<String, dynamic>.from(websocket))
          : null,
      shell: shell is Map
          ? ShellPermissionConfig.fromJson(Map<String, dynamic>.from(shell))
          : null,
      clipboard: _declared(clipboard),
      notification: _declared(notification),
      microphone: _declared(microphone),
      microphoneRequiresConfirmation:
          microphone is Map && microphone['requireConfirmation'] is bool
              ? microphone['requireConfirmation'] as bool
              : null,
      systemInfo: _declared(info),
      systemInfoItems: infoItems is List && infoItems.isNotEmpty
          ? _strings(infoItems)
          : null,
    );
  }

  /// How each category is spelled in a declaration, read by [fromJson] and
  /// by [problems] alike: under its group (`"file": {"read": …}`), as its
  /// dotted name (`"file.read"`), or as its short name. `settings` marks a
  /// category whose declaration is an object of settings; any other value
  /// declares nothing for it.
  static const Map<String, ({String short, bool settings})> _spellings = {
    PermissionCategories.fileRead: (short: 'fileRead', settings: true),
    PermissionCategories.fileWrite: (short: 'fileWrite', settings: true),
    PermissionCategories.http: (short: 'http', settings: true),
    PermissionCategories.websocket: (short: 'websocket', settings: true),
    PermissionCategories.exec: (short: 'shell', settings: true),
    PermissionCategories.systemInfo: (short: 'systemInfo', settings: false),
    PermissionCategories.clipboard: (short: 'clipboard', settings: false),
    PermissionCategories.notification: (
      short: 'notification',
      settings: false
    ),
    PermissionCategories.microphone: (short: 'microphone', settings: false),
  };

  /// The category a top-level key spells, dotted or short; null for a key
  /// that spells none.
  static String? _categoryOf(String key) {
    if (_spellings.containsKey(key)) return key;
    for (final entry in _spellings.entries) {
      if (entry.value.short == key) return entry.key;
    }
    return null;
  }

  /// The names a group holds: `file` holds `read` and `write`. Empty for a
  /// key that is not a group.
  static List<String> _namesUnder(String group) => [
        for (final category in _spellings.keys)
          if (category.startsWith('$group.'))
            category.substring(group.length + 1),
      ];

  /// What in a `permissions` declaration [fromJson] does not read, one
  /// sentence each, with the path of the entry. A declaration is never
  /// rejected for these: the entry declares nothing, its actions are refused
  /// as undeclared, and the author is told why here.
  static List<PermissionDeclarationProblem> problems(Object? declaration) {
    if (declaration == null) return const [];
    if (declaration is! Map) {
      return const [
        PermissionDeclarationProblem(
            'permissions',
            'the declaration is not an object grouped by category '
                '(08 §8.4.2); nothing is declared'),
      ];
    }
    final found = <PermissionDeclarationProblem>[];
    void add(String path, String message) =>
        found.add(PermissionDeclarationProblem('permissions.$path', message));

    void entry(String path, String category, Object? value) {
      if (_spellings[category]!.settings && value is! Map) {
        add(
            path,
            'expected an object of settings, got ${_describe(value)}; '
            'the category is not declared');
        return;
      }
      if (value is Map) {
        for (final field in switch (category) {
          PermissionCategories.fileRead ||
          PermissionCategories.fileWrite =>
            FilePermissionConfig.fromJson(Map<String, dynamic>.from(value))
                .unreadable,
          PermissionCategories.http ||
          PermissionCategories.websocket =>
            HttpPermissionConfig.fromJson(Map<String, dynamic>.from(value))
                .unreadable,
          _ => const <String>[],
        }) {
          add('$path.$field',
              '${_describe(value[field])} is not a value of this field; '
              'the category admits nothing');
        }
        for (final (field, categories) in const [
          (
            'extensions',
            [PermissionCategories.fileRead, PermissionCategories.fileWrite]
          ),
          (
            'domains',
            [PermissionCategories.http, PermissionCategories.websocket]
          ),
        ]) {
          final named = value[field];
          if (named == null || !categories.contains(category)) continue;
          if (named is! List) {
            add('$path.$field',
                'expected a list, got ${_describe(named)}; it names nothing');
          } else if (named.isEmpty) {
            add('$path.$field', 'the list is empty; it names nothing');
          }
        }
      }
      if (value is Map &&
          value.containsKey('requestTiming') &&
          _timing(value['requestTiming']) == null) {
        add(
            '$path.requestTiming',
            '"${value['requestTiming']}" is not upfront, justInTime or '
            'contextual; read as justInTime');
      }
    }

    declaration.forEach((key, value) {
      final name = '$key';
      final names = _namesUnder(name);
      if (names.isNotEmpty) {
        if (value is! Map) {
          add(
              name,
              'expected an object with '
              '${names.map((n) => '"$n"').join(', ')}, got '
              '${_describe(value)}; nothing under it is declared');
          return;
        }
        value.forEach((inner, innerValue) {
          if (!names.contains('$inner')) {
            add('$name.$inner',
                'not a category of "$name" (${names.join(', ')}); ignored');
            return;
          }
          entry('$name.$inner', '$name.$inner', innerValue);
        });
        return;
      }
      final category = _categoryOf(name);
      if (category != null) {
        entry(name, category, value);
      } else {
        add(name, 'not a permission category; ignored');
      }
    });
    return found;
  }

  static String _describe(Object? value) => switch (value) {
        null => 'null',
        bool() => '$value',
        List() => 'a list',
        Map() => 'an object',
        String() => 'the text "$value"',
        _ => 'a ${value.runtimeType}',
      };

  /// A `requestTiming` word; null for anything that is not one of the three,
  /// which reads as just in time.
  static PermissionRequestTiming? _timing(dynamic value) {
    for (final timing in PermissionRequestTiming.values) {
      if (timing.name == value) return timing;
    }
    return null;
  }

  /// The declaration of [category], whichever spelling carries it
  /// ([_spellings]).
  static dynamic _category(Map<String, dynamic> json, String category) {
    final dotted = json[category];
    if (dotted != null) return dotted;
    final split = category.indexOf('.');
    final nested = json[category.substring(0, split)];
    final name = category.substring(split + 1);
    if (nested is Map && nested[name] != null) return nested[name];
    return json[_spellings[category]!.short];
  }

  /// Whether a category without settings of its own is declared: `true`, a
  /// non-empty list of the items it covers, or an object.
  static bool? _declared(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    if (value is List) return value.isNotEmpty;
    return value is Map;
  }

  Map<String, dynamic> toJson() {
    return {
      if (fileRead != null) 'file.read': fileRead!.toJson(),
      if (fileWrite != null) 'file.write': fileWrite!.toJson(),
      if (http != null) 'http': http!.toJson(),
      if (websocket != null) 'network.websocket': websocket!.toJson(),
      if (shell != null) 'shell': shell!.toJson(),
      if (clipboard != null) 'clipboard': clipboard,
      if (notification != null) 'notification': notification,
      if (systemInfo != null) 'systemInfo': systemInfoItems ?? systemInfo,
      if (microphone != null)
        'system.microphone': microphoneRequiresConfirmation == null
            ? microphone
            : {'requireConfirmation': microphoneRequiresConfirmation},
    };
  }
}

/// File permission configuration
class FilePermissionConfig {
  /// Allowed paths for file access
  final List<String>? allowedPaths;

  /// Paths left out of [allowedPaths] (`excludePaths`, 08 §8.4.2).
  final List<String>? excludePaths;

  /// The extensions a file may have (`extensions`). Null admits any; an
  /// empty list names nothing ([PermissionChecker.narrows]).
  final List<String>? allowedExtensions;

  /// Maximum file size in bytes (for write)
  final int? maxSize;

  /// Whether to require user confirmation
  final bool? requireConfirmation;

  /// The fields whose value cannot be read. A limit or an exclusion that
  /// cannot be read is not read as none: the category admits nothing.
  final List<String> unreadable;

  FilePermissionConfig({
    this.unreadable = const [],
    this.allowedPaths,
    this.excludePaths,
    this.allowedExtensions,
    this.maxSize,
    this.requireConfirmation,
  });

  factory FilePermissionConfig.fromJson(Map<String, dynamic> json) {
    final unreadable = <String>[
      if (!_isExclusions(json['excludePaths'])) 'excludePaths',
      if (!isByteSize(json['maxSize'])) 'maxSize',
    ];
    return FilePermissionConfig(
      unreadable: unreadable,
      allowedPaths: _strings(json['allowedPaths'] ?? json['paths']),
      excludePaths: unreadable.contains('excludePaths')
          ? null
          : (json['excludePaths'] as List?)?.cast<String>().toList(),
      allowedExtensions:
          _named(json['allowedExtensions'] ?? json['extensions']),
      maxSize:
          unreadable.contains('maxSize') ? null : parseByteSize(json['maxSize']),
      requireConfirmation: json['requireConfirmation'] as bool?,
    );
  }

  static bool _isExclusions(Object? value) =>
      value == null || value is List && value.every((item) => item is String);

  /// Whether [value] is a size, or absent.
  static bool isByteSize(Object? value) {
    try {
      parseByteSize(value);
      return true;
    } on FormatException {
      return false;
    }
  }

  /// The entries of [allowedPaths].
  late final List<DeclaredPath> admitted = [
    for (final path in allowedPaths ?? const <String>[])
      ...DeclaredPath.of(path),
  ];

  /// The entries of [excludePaths].
  late final List<DeclaredPath> excluded = [
    for (final path in excludePaths ?? const <String>[])
      ...DeclaredPath.of(path),
  ];

  /// A size in bytes from a number or from text with a unit — `"10MB"`,
  /// `"512 KB"`, `"1.5GB"`. Units are powers of 1024; text without a unit is
  /// bytes. Null when [value] is absent. A value that is not a size throws
  /// a [FormatException]: a limit that cannot be read is not read as no limit.
  static int? parseByteSize(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    if (value is! String) {
      throw FormatException('maxSize is not a size', value);
    }
    final match = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*([kmgt]?)(?:i?b)?\s*$',
            caseSensitive: false)
        .firstMatch(value);
    if (match == null) {
      throw FormatException('maxSize is not a size', value);
    }
    const powers = {'': 0, 'k': 1, 'm': 2, 'g': 3, 't': 4};
    var bytes = double.parse(match.group(1)!);
    for (var i = powers[match.group(2)!.toLowerCase()]!; i > 0; i--) {
      bytes *= 1024;
    }
    return bytes.round();
  }

  Map<String, dynamic> toJson() {
    return {
      if (allowedPaths != null) 'allowedPaths': allowedPaths,
      if (excludePaths != null) 'excludePaths': excludePaths,
      if (allowedExtensions != null) 'allowedExtensions': allowedExtensions,
      if (maxSize != null) 'maxSize': maxSize,
      if (requireConfirmation != null)
        'requireConfirmation': requireConfirmation,
    };
  }
}

/// HTTP permission configuration
class HttpPermissionConfig {
  /// The hosts a request may reach (`domains`). Null names none in
  /// particular and admits any; an empty list names nothing
  /// ([PermissionChecker.narrows]).
  final List<String>? allowedDomains;

  /// Blocked domains
  final List<String>? blockedDomains;

  /// Allowed HTTP methods
  final List<String>? allowedMethods;

  /// Whether to block localhost by default
  final bool blockLocalhost;

  /// The largest content one request may carry, in bytes; null for no limit.
  final int? maxRequestSize;

  /// The largest content one response may bring, in bytes; null for no
  /// limit.
  final int? maxResponseSize;

  /// The fields whose value cannot be read; with one the category admits
  /// nothing ([FilePermissionConfig.unreadable]).
  final List<String> unreadable;

  HttpPermissionConfig({
    this.unreadable = const [],
    this.allowedDomains,
    this.blockedDomains,
    this.allowedMethods,
    this.blockLocalhost = true,
    this.maxRequestSize,
    this.maxResponseSize,
  });

  factory HttpPermissionConfig.fromJson(Map<String, dynamic> json) {
    final unreadable = [
      for (final field in const ['maxRequestSize', 'maxResponseSize'])
        if (!FilePermissionConfig.isByteSize(json[field])) field,
    ];
    int? size(String field) => unreadable.contains(field)
        ? null
        : FilePermissionConfig.parseByteSize(json[field]);
    return HttpPermissionConfig(
      unreadable: unreadable,
      allowedDomains: _named(json['allowedDomains'] ?? json['domains']),
      blockedDomains: _strings(json['blockedDomains']),
      allowedMethods: _strings(json['allowedMethods'] ?? json['methods']),
      blockLocalhost: json['blockLocalhost'] as bool? ?? true,
      maxRequestSize: size('maxRequestSize'),
      maxResponseSize: size('maxResponseSize'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (allowedDomains != null) 'allowedDomains': allowedDomains,
      if (blockedDomains != null) 'blockedDomains': blockedDomains,
      if (allowedMethods != null) 'allowedMethods': allowedMethods,
      'blockLocalhost': blockLocalhost,
      if (maxRequestSize != null) 'maxRequestSize': maxRequestSize,
      if (maxResponseSize != null) 'maxResponseSize': maxResponseSize,
    };
  }
}

/// Shell execution permission configuration
class ShellPermissionConfig {
  /// Allowed commands (exact match or prefix)
  final List<String>? allowedCommands;

  /// Allowed working directories
  final List<String>? allowedWorkingDirs;

  /// Maximum execution timeout in milliseconds
  final int? timeout;

  /// Whether to require user confirmation
  final bool requireConfirmation;

  /// Denied argument values (PM-13)
  final List<String>? denyArgs;

  /// Allowed argument regex patterns (PM-13)
  final List<String>? allowArgPatterns;

  ShellPermissionConfig({
    this.allowedCommands,
    this.allowedWorkingDirs,
    this.timeout,
    this.requireConfirmation = true,
    this.denyArgs,
    this.allowArgPatterns,
  });

  factory ShellPermissionConfig.fromJson(Map<String, dynamic> json) {
    // Support nested args config: { "args": { "deny": [...], "allowPatterns": [...] } }
    final argsConfig = json['args'] as Map<String, dynamic>?;

    return ShellPermissionConfig(
      allowedCommands: _strings(json['allowedCommands'] ?? json['commands']),
      allowedWorkingDirs:
          (json['allowedWorkingDirs'] as List<dynamic>?)?.cast<String>(),
      timeout: json['timeout'] as int?,
      requireConfirmation: json['requireConfirmation'] as bool? ?? true,
      denyArgs: (argsConfig?['deny'] as List<dynamic>?)?.cast<String>() ??
          (json['denyArgs'] as List<dynamic>?)?.cast<String>(),
      allowArgPatterns:
          (argsConfig?['allowPatterns'] as List<dynamic>?)?.cast<String>() ??
              (json['allowArgPatterns'] as List<dynamic>?)?.cast<String>(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (allowedCommands != null) 'allowedCommands': allowedCommands,
      if (allowedWorkingDirs != null) 'allowedWorkingDirs': allowedWorkingDirs,
      if (timeout != null) 'timeout': timeout,
      'requireConfirmation': requireConfirmation,
      if (denyArgs != null || allowArgPatterns != null)
        'args': {
          if (denyArgs != null) 'deny': denyArgs,
          if (allowArgPatterns != null) 'allowPatterns': allowArgPatterns,
        },
    };
  }
}

/// v1.1: Channel configuration for bidirectional communication

/// The strings of a list that narrows what a category reaches; null where it
/// is absent. A value that is no list names nothing: a limit that cannot be
/// read is not read as no limit.
List<String>? _named(dynamic value) =>
    value == null ? null : _strings(value) ?? const <String>[];

/// The strings of a declared list, or null when the list is absent.
List<String>? _strings(dynamic value) =>
    value is List ? value.map((item) => item.toString()).toList() : null;
