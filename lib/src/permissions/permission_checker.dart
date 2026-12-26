/// Permission validation for MCP UI DSL v1.1 client actions
///
/// Validates paths, domains, and commands against allowlists
/// to ensure secure client action execution.
library permission_checker;

import 'dart:convert';

import 'package:path/path.dart' as p;

import '../spec/dsl_rules.dart';
import 'declared_path.dart';
import 'permissions_config.dart';

/// Canonical client action type names (MCP UI DSL 17 §17.2.2) this checker
/// reads parameters for.
abstract final class _ActionTypes {
  static const String selectFile = 'client.selectFile';
  static const String readFile = 'client.readFile';
  static const String writeFile = 'client.writeFile';
  static const String saveFile = 'client.saveFile';
  static const String listFiles = 'client.listFiles';
  static const String httpRequest = 'client.httpRequest';
  static const String getSystemInfo = 'client.getSystemInfo';
  static const String exec = 'client.exec';
  static const String clipboard = 'client.clipboard';
  static const String notification = 'client.notification';
  static const String voiceInput = 'voiceInput';
  static const String storageGet = 'client.storage.get';
  static const String storageSet = 'client.storage.set';
  static const String storageRemove = 'client.storage.remove';
}

/// Validates permissions for client actions
class PermissionChecker {
  final PermissionsConfig? _config;

  /// The DSL version the document declares (01 §1.7.1), where it is known.
  /// A document that declares 1.5 or later is held to HTTPS (07 §7.3.3); an
  /// earlier one reaches what it always reached.
  final String? dslVersion;

  PermissionChecker(this._config, {this.dslVersion});

  /// Whether a declared list narrows what its category reaches. An absent
  /// one does not. An empty one names nothing and admits nothing for a
  /// document that declares 1.5 or later; one that declares an earlier
  /// version has it read as absent, as it always was.
  static bool narrows(List<String>? named, String? dslVersion) =>
      named != null &&
      (named.isNotEmpty || DslRule.emptyListAdmitsNothing.holds(dslVersion));

  /// The declaration this checker weighs against.
  PermissionsConfig? get config => _config;

  /// Whether [extension] (as `p.extension` returns it, `.json`) is one of
  /// [allowed]. A declaration names an extension with or without its dot and
  /// in any case — `json`, `.json` and `JSON` are the same extension.
  static bool extensionListed(String extension, List<String> allowed) {
    String bare(String value) {
      final lower = value.trim().toLowerCase();
      return lower.startsWith('.') ? lower.substring(1) : lower;
    }

    final wanted = bare(extension);
    return allowed.any((item) => bare(item) == wanted);
  }

  /// Check if a file read operation is allowed
  PermissionResult checkFileRead(String path) {
    if (_config?.fileRead == null) {
      return PermissionResult.denied('File read permission not configured');
    }

    final config = _config!.fileRead!;
    if (config.unreadable.isNotEmpty) return _unreadable(config.unreadable);

    // Validate path security
    final pathResult = _validatePath(path, config.admitted, config.excluded);
    if (!pathResult.allowed) {
      return pathResult;
    }

    // Validate extension if configured
    if (narrows(config.allowedExtensions, dslVersion)) {
      final ext = p.extension(path).toLowerCase();
      if (!extensionListed(ext, config.allowedExtensions!)) {
        return PermissionResult.denied(
          'File extension "$ext" not in allowed list',
        );
      }
    }

    return PermissionResult.allowed(
      requiresConfirmation: config.requireConfirmation ?? false,
    );
  }

  /// Check if a directory may be read — listed or watched. A directory has
  /// no extension to hold against the declared ones: the paths decide, and
  /// the declared extensions decide which of its files are shown.
  PermissionResult checkDirectoryRead(String path) {
    final declared = _config?.fileRead;
    if (declared == null) {
      return PermissionResult.denied('File read permission not configured');
    }
    if (declared.unreadable.isNotEmpty) {
      return _unreadable(declared.unreadable);
    }
    final result = _validatePath(path, declared.admitted, declared.excluded);
    return result.allowed
        ? PermissionResult.allowed(
            requiresConfirmation: declared.requireConfirmation ?? false)
        : result;
  }

  /// Check if a file write operation is allowed
  PermissionResult checkFileWrite(String path, {int? fileSize}) {
    if (_config?.fileWrite == null) {
      return PermissionResult.denied('File write permission not configured');
    }

    final config = _config!.fileWrite!;
    if (config.unreadable.isNotEmpty) return _unreadable(config.unreadable);

    // Validate path security
    final pathResult = _validatePath(path, config.admitted, config.excluded);
    if (!pathResult.allowed) {
      return pathResult;
    }

    // Validate extension if configured
    if (narrows(config.allowedExtensions, dslVersion)) {
      final ext = p.extension(path).toLowerCase();
      if (!extensionListed(ext, config.allowedExtensions!)) {
        return PermissionResult.denied(
          'File extension "$ext" not in allowed list',
        );
      }
    }

    return _checkWriteContent(config, fileSize);
  }

  /// What a write is held to wherever it lands: the largest content the
  /// declaration admits, and whether the person is asked.
  PermissionResult _checkWriteContent(
      FilePermissionConfig config, int? fileSize) {
    if (config.unreadable.isNotEmpty) return _unreadable(config.unreadable);
    // Validate file size if configured
    if (config.maxSize != null && fileSize != null) {
      if (fileSize > config.maxSize!) {
        return PermissionResult.denied(
          'File size $fileSize exceeds maximum ${config.maxSize}',
        );
      }
    }

    return PermissionResult.allowed(
      requiresConfirmation: config.requireConfirmation ?? true,
    );
  }

  /// Check if an HTTP request is allowed. [bodyBytes] is the size of what it
  /// carries, where that is known.
  PermissionResult checkHttp(String url, {String? method, int? bodyBytes}) {
    final config = _config?.http;
    if (config == null) {
      return PermissionResult.denied('HTTP permission not configured');
    }
    final result = _checkHost(config, url, method: method, isHttp: true);
    if (!result.allowed) return result;
    if (config.maxRequestSize case final most?
        when bodyBytes != null && bodyBytes > most) {
      return PermissionResult.denied(
          'Request size $bodyBytes exceeds maximum $most');
    }
    return result;
  }

  /// Weighs what came back: the address that answered, where redirects were
  /// followed to it, and how much it sent. A document that declares a
  /// version before 1.5 is told of an answer from any host but the device
  /// itself, as it always was.
  PermissionResult checkHttpAnswer({Uri? finalUri, int? bodyBytes}) {
    final config = _config?.http;
    if (config == null) return PermissionResult.allowed();
    if (finalUri != null && finalUri.host.isNotEmpty) {
      final result = DslRule.redirectWeighed.holds(dslVersion)
          ? _checkHost(config, finalUri.toString(), isHttp: true)
          : config.blockLocalhost && isThisDevice(finalUri.host)
              ? PermissionResult.denied('Localhost access is blocked')
              : PermissionResult.allowed();
      if (!result.allowed) return result;
    }
    if (config.maxResponseSize case final most?
        when bodyBytes != null && bodyBytes > most) {
      return PermissionResult.denied(
          'Response size $bodyBytes exceeds maximum $most');
    }
    return PermissionResult.allowed();
  }

  /// Check if a WebSocket connection to [url] is allowed
  PermissionResult checkWebSocket(String url) {
    if (_config?.websocket == null) {
      return PermissionResult.denied('WebSocket permission not configured');
    }
    return _checkHost(_config!.websocket!, url);
  }

  /// What a channel of [channelType] is weighed by before it starts (spec 08
  /// §8.1): a file watch by `file.read` over its path, a system monitor by
  /// `system.info`, a WebSocket by `network.websocket` over its host. A
  /// channel that reaches nothing of the user's needs no permission.
  PermissionResult checkChannel(
      String channelType, Map<String, dynamic>? params) {
    switch (channelType) {
      case 'client.watchFile':
        final path = params?['path'] as String?;
        if (path == null || path.isEmpty) {
          return PermissionResult.denied('Path parameter required');
        }
        return checkFileRead(path);
      case 'client.watchDirectory':
        final path = params?['path'] as String?;
        if (path == null || path.isEmpty) {
          return PermissionResult.denied('Path parameter required');
        }
        return checkDirectoryRead(path);
      case 'client.systemMonitor':
        return checkSystemInfo();
      case 'client.websocket':
        final url = params?['url'] as String?;
        if (url == null || url.isEmpty) {
          return PermissionResult.denied('URL parameter required');
        }
        return checkWebSocket(url);
      default:
        return PermissionResult.allowed();
    }
  }

  PermissionResult _checkHost(HttpPermissionConfig config, String url,
      {String? method, bool isHttp = false}) {
    if (config.unreadable.isNotEmpty) return _unreadable(config.unreadable);
    // Parse URL to get domain
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return PermissionResult.denied('Invalid URL format');
    }

    final domain = _host(uri.host);
    final onDevice = isThisDevice(domain);

    // Check localhost blocking
    if (config.blockLocalhost && onDevice) {
      return PermissionResult.denied('Localhost access is blocked');
    }

    // Check blocked domains
    if (config.blockedDomains != null) {
      for (final blocked in config.blockedDomains!) {
        if (_domainMatches(domain, blocked)) {
          return PermissionResult.denied('Domain "$domain" is blocked');
        }
      }
    }

    // Check allowed domains
    final entries = config.allowedDomains;
    if (narrows(entries, dslVersion) &&
        !entries!.any((entry) => _domainMatches(domain, entry))) {
      return PermissionResult.denied('Domain "$domain" not in allowed list');
    }

    // Traffic that leaves the device is encrypted unless the declaration
    // names the host with its scheme (`http://192.168.0.10`).
    if (isHttp &&
        uri.scheme != 'https' &&
        !onDevice &&
        DslRule.plainHttpNamed.holds(dslVersion) &&
        !(uri.scheme == 'http' &&
            (entries ?? const <String>[]).any((entry) =>
                entry.trim().toLowerCase().startsWith('http://') &&
                _domainMatches(domain, entry)))) {
      return PermissionResult.denied(
          'Only HTTPS is allowed; to reach "$domain" over HTTP the '
          'declaration names it as "http://$domain"');
    }

    // Check allowed methods
    if (method != null &&
        config.allowedMethods != null &&
        config.allowedMethods!.isNotEmpty) {
      final upperMethod = method.toUpperCase();
      if (!config.allowedMethods!
          .map((m) => m.toUpperCase())
          .contains(upperMethod)) {
        return PermissionResult.denied('HTTP method "$method" not allowed');
      }
    }

    return PermissionResult.allowed();
  }

  /// Check if a shell command is allowed.
  ///
  /// With [args], [command] is the executable and [args] are its arguments,
  /// each one whole. Without them [command] is a command line, read as the
  /// words a host runs it as: split on spaces outside quotes.
  PermissionResult checkShellExec(String command,
          {List<String>? args, String? workingDir}) =>
      _checkExec(command, args, [if (workingDir != null) workingDir]);

  /// Weighs a command as it is run: its executable, every argument and every
  /// working directory named for it.
  PermissionResult _checkExec(
      String command, List<String>? explicitArgs, List<String> workingDirs) {
    if (_config?.shell == null) {
      return PermissionResult.denied('Shell execution not configured');
    }

    final config = _config!.shell!;

    // Validate command against allowlist
    if (config.allowedCommands == null || config.allowedCommands!.isEmpty) {
      return PermissionResult.denied('No commands in allowlist');
    }

    // The executable followed by its arguments, as the host receives them.
    final words = explicitArgs == null
        ? commandWords(command)
        : [command, ...explicitArgs];
    if (words.isEmpty || words.first.isEmpty) {
      return PermissionResult.denied('Command parameter required');
    }

    // Where the declaration holds arguments to patterns, a shell
    // metacharacter is refused before any pattern is asked (07 §7.3.2), in
    // the command line and in `args` alike.
    if ((config.allowArgPatterns?.isNotEmpty ?? false) &&
        words.any(_containsShellMetacharacters)) {
      return PermissionResult.denied(
        'Command contains shell metacharacters',
      );
    }

    final baseCommand = words.first;

    // An allowlist entry admits a command that begins with the entry's
    // words: `ls` admits `ls -la`, `git status` admits `git status -s`.
    // Whole words are compared, so an executable named with a space or a
    // longer name that merely starts with an entry is not admitted.
    final commandAllowed = config.allowedCommands!
        .any((allowed) => _beginsWith(words, allowed));

    if (!commandAllowed) {
      return PermissionResult.denied(
        'Command "$baseCommand" not in allowlist',
      );
    }

    // Validate arguments against deny patterns and allow patterns (PM-13)
    final args = words.skip(1).toList();
    final denyArgs = config.denyArgs;
    final allowArgPatterns = config.allowArgPatterns;

    if (denyArgs != null && denyArgs.isNotEmpty) {
      for (final arg in args) {
        if (denyArgs.contains(arg)) {
          return PermissionResult.denied(
            'Argument "$arg" is in deny list',
          );
        }
      }
    }

    if (allowArgPatterns != null && allowArgPatterns.isNotEmpty) {
      for (final arg in args) {
        bool argAllowed = false;
        for (final pattern in allowArgPatterns) {
          if (RegExp(pattern).hasMatch(arg)) {
            argAllowed = true;
            break;
          }
        }
        if (!argAllowed) {
          return PermissionResult.denied(
            'Argument "$arg" does not match any allowed pattern',
          );
        }
      }
    }

    // Check working directory if configured
    if (config.allowedWorkingDirs != null) {
      for (final workingDir in workingDirs) {
        final pathResult =
            _validatePath(workingDir, [
              for (final path in config.allowedWorkingDirs!)
                ...DeclaredPath.of(path),
            ]);
        if (!pathResult.allowed) {
          return PermissionResult.denied(
            'Working directory not in allowed list',
          );
        }
      }
    }

    return PermissionResult.allowed(
      requiresConfirmation: config.requireConfirmation,
      timeout: config.timeout,
    );
  }

  /// The words of a command line: split on spaces outside quotes, the quotes
  /// themselves dropped. A host runs the line as these words, so they are
  /// what the declaration is held against.
  static List<String> commandWords(String line) {
    final words = <String>[];
    final word = StringBuffer();
    String? quote;
    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (quote == null && (char == '"' || char == "'")) {
        quote = char;
      } else if (char == quote) {
        quote = null;
      } else if (char == ' ' && quote == null) {
        if (word.isNotEmpty) {
          words.add(word.toString());
          word.clear();
        }
      } else {
        word.write(char);
      }
    }
    if (word.isNotEmpty) words.add(word.toString());
    return words;
  }

  /// Whether [words] begin with the words of the allowlist entry [allowed].
  static bool _beginsWith(List<String> words, String allowed) {
    final entry = allowed.trim().split(RegExp(r'\s+'));
    if (entry.length > words.length) return false;
    for (var i = 0; i < entry.length; i++) {
      if (entry[i] != words[i]) return false;
    }
    return true;
  }

  /// Check clipboard permission
  PermissionResult checkClipboard() {
    if (_config?.clipboard != true) {
      return PermissionResult.denied('Clipboard access not permitted');
    }
    return PermissionResult.allowed();
  }

  /// Check notification permission
  PermissionResult checkNotification() {
    if (_config?.notification != true) {
      return PermissionResult.denied('Notification access not permitted');
    }
    return PermissionResult.allowed();
  }

  /// Check microphone permission (08 §8.4.1).
  PermissionResult checkMicrophone() {
    if (_config?.microphone != true) {
      return PermissionResult.denied('Microphone access not permitted');
    }
    return PermissionResult.allowed(
      requiresConfirmation: _config!.microphoneRequiresConfirmation ?? true,
    );
  }

  /// Check system info permission
  PermissionResult checkSystemInfo() {
    if (_config?.systemInfo != true) {
      return PermissionResult.denied('System info access not permitted');
    }
    return PermissionResult.allowed();
  }

  /// The text the `content` of a write is (04 §4.12.3): text as it is, an
  /// object or an array as JSON. Null where JSON has no form for it.
  static String? textOfContent(Object? content) {
    if (content is! Map && content is! List) return content?.toString();
    try {
      return jsonEncode(content);
    } on JsonUnsupportedObjectError {
      return null;
    }
  }

  /// How many bytes a write carries, which is what `maxSize` limits: the
  /// bytes themselves, the bytes base64 content encodes, or the text under
  /// its encoding. Null when there is no content to measure.
  static int? _bytesOf(Map<String, dynamic> params) {
    final content = params['content'];
    if (content == null) return null;
    if (content is List<int>) return content.length;
    final text = textOfContent(content);
    if (text == null) return null;
    final encoding = (params['encoding'] as String? ?? 'utf-8').toLowerCase();
    if (encoding == 'base64') {
      final data = text.replaceAll(RegExp(r'[=\s]'), '');
      return data.length * 3 ~/ 4;
    }
    return encoding == 'utf-8' || encoding == 'utf8'
        ? utf8.encode(text).length
        : text.length;
  }

  /// How many bytes a request carries: its `body` as it is sent, text or
  /// JSON.
  static int? _bodyBytesOf(Map<String, dynamic> params) {
    final body = params['body'];
    if (body == null) return null;
    if (body is List<int>) return body.length;
    try {
      return utf8.encode(body is String ? body : jsonEncode(body)).length;
    } on JsonUnsupportedObjectError {
      return null;
    }
  }

  /// Check permission for a client action type
  PermissionResult checkAction(
    String actionType,
    Map<String, dynamic> params,
  ) {
    switch (actionType) {
      case _ActionTypes.selectFile:
        // `selectFile` opens the OS picker; the concrete path isn't
        // known until the user chooses one. Permission here is a
        // binary "is file read declared?" — the subsequent
        // `readFile` action re-validates the chosen path against
        // the same allowlist before opening it.
        if (_config?.fileRead == null) {
          return PermissionResult.denied('File read permission not configured');
        }
        return PermissionResult.allowed(
          requiresConfirmation: _config!.fileRead!.requireConfirmation ?? false,
        );
      case _ActionTypes.readFile:
        final path = params['path'] as String?;
        if (path == null) {
          return PermissionResult.denied('Path parameter required');
        }
        return checkFileRead(path);

      case _ActionTypes.listFiles:
        final path = params['path'] as String?;
        if (path == null) {
          return PermissionResult.denied('Path parameter required');
        }
        return checkDirectoryRead(path);

      case _ActionTypes.writeFile:
        final path = params['path'] as String?;
        if (path == null) {
          return PermissionResult.denied('Path parameter required');
        }
        return checkFileWrite(path, fileSize: _bytesOf(params));

      case _ActionTypes.saveFile:
        // `saveFile` names no path: the person chooses the location in the
        // host's chooser (04 §4.12.3). Before the chooser opens there is the
        // category and the content to weigh; a path, where the request
        // carries one, is weighed as a write to it.
        final path = params['path'];
        if (path is String) {
          return checkFileWrite(path, fileSize: _bytesOf(params));
        }
        final declared = _config?.fileWrite;
        if (declared == null) {
          return PermissionResult.denied(
              'File write permission not configured');
        }
        return _checkWriteContent(declared, _bytesOf(params));

      case _ActionTypes.httpRequest:
        final url = params['url'] as String?;
        if (url == null) {
          return PermissionResult.denied('URL parameter required');
        }
        return checkHttp(url,
            method: params['method'] as String?, bodyBytes: _bodyBytesOf(params));

      case _ActionTypes.exec:
        final command = params['command'] as String?;
        if (command == null) {
          return PermissionResult.denied('Command parameter required');
        }
        // The action carries its arguments in the command line or as a
        // separate `args` list, and its working directory as `cwd` or
        // `workingDir` (04 §4.12.8). Each one written is weighed, so no
        // spelling reaches the host unweighed.
        final args = params['args'];
        final workingDirs = <String>[];
        for (final key in const ['cwd', 'workingDir']) {
          final workingDir = params[key];
          if (workingDir == null) continue;
          if (workingDir is! String) {
            return PermissionResult.denied(
              'Working directory is not a path',
            );
          }
          workingDirs.add(workingDir);
        }
        return _checkExec(
          command,
          args is List ? args.map((arg) => arg.toString()).toList() : null,
          workingDirs,
        );

      case _ActionTypes.clipboard:
        return checkClipboard();

      case _ActionTypes.notification:
        return checkNotification();

      case _ActionTypes.voiceInput:
        return checkMicrophone();

      case _ActionTypes.getSystemInfo:
        return checkSystemInfo();

      case _ActionTypes.storageGet:
      case _ActionTypes.storageSet:
      case _ActionTypes.storageRemove:
        // App-local key/value storage — sandboxed per-app, never
        // touches user-selected paths or network, so it's always
        // allowed without a separate config block (matches the
        // iOS/Android convention of per-app local storage).
        return PermissionResult.allowed();

      default:
        return PermissionResult.denied(
          'PERMISSION_NOT_DECLARED: Permission for action "$actionType" is not declared at screen level',
        );
    }
  }

  // Private helper methods

  static PermissionResult _unreadable(List<String> fields) =>
      PermissionResult.denied(
          'The declaration cannot be read: ${fields.join(', ')}');

  /// Validates a path against the declared ones: inside one of [admitted]
  /// and none of [excluded]. A path that climbs out with `..` is refused
  /// whatever is declared, and so is a relative one that holds `..` at all,
  /// under [DslRule.noParentSegments].
  PermissionResult _validatePath(String path, List<DeclaredPath> admitted,
      [List<DeclaredPath> excluded = const []]) {
    final normalized = p.normalize(path);

    if (p.split(normalized).contains('..') ||
        p.isRelative(path) &&
            path.split(RegExp(r'[/\\]')).contains('..') &&
            DslRule.noParentSegments.holds(dslVersion)) {
      return PermissionResult.denied('Path traversal not allowed');
    }
    if (admitted.isEmpty) {
      return PermissionResult.denied('No paths in allowlist');
    }
    if (!admitted.any((declared) => declared.admits(normalized))) {
      return PermissionResult.denied('Path not in allowed list');
    }
    if (excluded.any((declared) => declared.excludes(normalized))) {
      return PermissionResult.denied('Path is excluded');
    }
    return PermissionResult.allowed();
  }

  /// A host as it is compared: in lower case, without the dot that ends a
  /// name written in full.
  static String _host(String host) {
    final lower = host.trim().toLowerCase();
    return lower.endsWith('.') ? lower.substring(0, lower.length - 1) : lower;
  }

  /// Whether [domain] is one [pattern] names, in any case. Two wildcard
  /// forms are read:
  ///
  /// * `'*'` — any domain (use when the app is trusted to choose its own
  ///   endpoints).
  /// * `'*.example.com'` — the base and any subdomain.
  ///
  /// An entry written with a scheme names the host after it.
  bool _domainMatches(String domain, String pattern) {
    final host = _host(
        pattern.trim().replaceFirst(RegExp(r'^[a-zA-Z][\w+.-]*://'), ''));
    if (host == '*') return true;
    if (host.startsWith('*.')) {
      final baseDomain = host.substring(2);
      return domain == baseDomain || domain.endsWith('.$baseDomain');
    }
    return domain == host;
  }

  /// Whether [host] is the device itself: `localhost` and what is under it,
  /// a loopback address, or the address that stands for any of the device's
  /// own — in every spelling a resolver takes for one (`127.1`,
  /// `2130706433`, `0x7f.0.0.1`, `::ffff:127.0.0.1`).
  static bool isThisDevice(String host) {
    var name = _host(host);
    if (name.startsWith('[') && name.endsWith(']')) {
      name = name.substring(1, name.length - 1);
    }
    if (name == 'localhost' || name.endsWith('.localhost')) return true;
    if (name.contains(':')) {
      final zone = name.indexOf('%');
      final List<int> bytes;
      try {
        bytes = Uri.parseIPv6Address(zone < 0 ? name : name.substring(0, zone));
      } on FormatException {
        return false;
      }
      if (bytes.take(10).any((byte) => byte != 0)) return false;
      final mapped = bytes[10] == 0xff && bytes[11] == 0xff;
      if (!mapped && (bytes[10] != 0 || bytes[11] != 0)) return false;
      final last = bytes.sublist(12);
      if (last[0] == 127 || last[0] == 0 && mapped) return true;
      return !mapped && last[0] == 0 && last[1] == 0 && last[2] == 0 &&
          last[3] <= 1;
    }
    final first = _firstIPv4Byte(name);
    return first == 127 || first == 0;
  }

  /// The first byte of the IPv4 address [name] spells — one to four parts,
  /// each decimal, octal (`0177`) or hexadecimal (`0x7f`), the last filling
  /// what is left — or null where it spells none.
  static int? _firstIPv4Byte(String name) {
    final parts = name.split('.');
    if (parts.length > 4) return null;
    final numbers = <int>[];
    for (final part in parts) {
      final number = part.startsWith('0x')
          ? int.tryParse(part.substring(2), radix: 16)
          : part.length > 1 && part.startsWith('0')
              ? int.tryParse(part, radix: 8)
              : int.tryParse(part);
      if (number == null || number < 0) return null;
      numbers.add(number);
    }
    if (numbers.length > 1) return numbers.first > 255 ? null : numbers.first;
    return numbers.single > 0xffffffff ? null : numbers.single ~/ 0x1000000;
  }

  /// Check if a command contains shell metacharacters
  bool _containsShellMetacharacters(String command) {
    // Characters that could lead to shell injection
    const dangerousChars = [
      ';',
      '|',
      '&',
      '\$',
      '`',
      '(',
      ')',
      '{',
      '}',
      '<',
      '>',
      '\n',
      '\r',
    ];

    for (final char in dangerousChars) {
      if (command.contains(char)) {
        return true;
      }
    }
    return false;
  }
}

/// Result of a permission check
class PermissionResult {
  /// Whether the action is allowed
  final bool allowed;

  /// Reason for denial (if not allowed)
  final String? reason;

  /// Whether user confirmation is required
  final bool requiresConfirmation;

  /// Timeout for the action (if applicable)
  final int? timeout;

  const PermissionResult._({
    required this.allowed,
    this.reason,
    this.requiresConfirmation = false,
    this.timeout,
  });

  /// Create an allowed result
  factory PermissionResult.allowed({
    bool requiresConfirmation = false,
    int? timeout,
  }) {
    return PermissionResult._(
      allowed: true,
      requiresConfirmation: requiresConfirmation,
      timeout: timeout,
    );
  }

  /// Create a denied result
  factory PermissionResult.denied(String reason) {
    return PermissionResult._(
      allowed: false,
      reason: reason,
    );
  }

  @override
  String toString() {
    if (allowed) {
      return 'PermissionResult(allowed, confirmation: $requiresConfirmation)';
    }
    return 'PermissionResult(denied: $reason)';
  }
}
