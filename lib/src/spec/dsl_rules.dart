/// What the version a document declares decides (MCP UI DSL 01 §1.7.5.1).
library dsl_rules;

import '../constants/dsl_version.dart';

/// The rules that hold from one declared version on. What an earlier
/// document does instead is where the rule is asked for.
///
/// These are the rows of the table in 01 §1.7.5.1, in its order. A
/// behaviour that is not one of them is the same for every version.
enum DslRule {
  /// Every failure of a client action carries a code (08 §8.2.5).
  failureCodes,

  /// A `timeout` of `0` is no limit (04 §4.16).
  zeroTimeoutIsNoLimit,

  /// A `+json` content type is JSON (04 §4.12.5).
  jsonSuffixIsJson,

  /// A relative path that holds `..` is refused (07 §7.3.1).
  noParentSegments,

  /// A chooser the person closed fails with `CANCELED` (04 §4.12.1).
  chooserCanceled,

  /// `pattern` of `client.listFiles` is a glob (04 §4.12.4).
  listPatternIsGlob,

  /// Plain HTTP to another device is named in `domains` (07 §7.3.3).
  plainHttpNamed,

  /// The address after redirects passes the declaration (07 §7.3.3).
  redirectWeighed,

  /// An empty `domains` or `extensions` admits nothing (08 §8.4.2).
  emptyListAdmitsNothing,

  /// `readOnlyPaths` and `protectedPaths` hold (07 §7.4.1).
  protectedState,

  /// `voiceInput` is weighed under `system.microphone` (02 §2.6.29).
  microphoneCategory,

  /// A channel message has the payload of its type (08 §8.6.2).
  channelPayloads,

  /// `events` and `pattern` select what a watch reports (08 §8.6.2).
  watchSelection,

  /// A poll runs its `action` or `tool` (08 §8.6.2).
  pollRunsAction,

  /// A socket is tried again only under `restartOnError` (08 §8.6.5).
  restartAsDeclared,

  /// A tap runs the handlers of the widgets around it (14 §14.6).
  tapPropagates,

  /// `runtime.platform` names the operating system (14 §14.5).
  platformIsNamed,

  /// A widget that takes taps is at least 48×48 to the touch (13 §13.6).
  touchTarget,

  /// `client.locale` is a BCP 47 tag (08 §8.5).
  localeTag,

  /// An unknown `codeEditor` theme is drawn as `vsLight` (10 §10.14).
  editorThemeFallback,

  /// `codeEditor` folds its regions (10 §10.14).
  codeFolding,

  /// A `fileInput` keeps its value when the person closes the picker, or the
  /// crop step of every image picked (02 §2.6.24).
  fileInputCancelKeeps,

  /// A page of an application has its own `page.*` state (01 §1.6.1).
  pageState,

  /// A resource action writes the payload at `binding`, as it arrived, and
  /// no other name (04 §4.5).
  resourcePayloadOnly;

  /// The first version the rule holds for.
  String get since => '1.5';

  /// Whether the rule holds for a document that declares [dslVersion]. One
  /// that declares none is read as [MCPUIDSLVersion.resolve] reads it.
  bool holds(String? dslVersion) =>
      MCPUIDSLVersion.isAtLeast(dslVersion, since);
}
