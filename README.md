# flutter_mcp_ui_core

Core models, constants, and utilities for the Flutter MCP UI system. Shared foundation for the renderer and generator packages, implementing the **MCP UI DSL 1.5** specification.

## Features

- **Shared data models** — UI definitions, widgets, actions, bindings.
- **Material 3 theme system** — `ThemeDefinition` mirrors the canonical 14-token-domain spec (color, typography, spacing, shape, elevation, motion, density, breakpoints, border, opacity, focus ring, z-index, components) with optional light/dark overrides.
- **M3 28-role color** + 6 semantic roles, surface tonal scale, HCT seed palettes.
- **15-role typography**, 9-step spacing on the 8pt grid, 7-family shapes, 6-level elevation, M3 state-layer opacities.
- **DTCG (W3C Design Tokens)** codec — `ThemeDefinition.toDtcg()` / `fromDtcg()` for round-trip with Tokens Studio, Style Dictionary, Claude Design exports.
- **Type-safe constants** — widget types and property keys.
- **Validation framework** — schema, references, and theme validators.
- **Utilities** — JSON manipulation, type conversion, property helpers.
- **Structured exceptions** for clear error reporting.
- **DSL version management** — compatibility checks and migration utilities.
- **Standard permission policy as pure rules** — `PermissionRules`, `DecisionRecords`, `TrustLevel`, `PermissionsConfig`: what a host needs to apply the standard policy of the specification behind its own windows.

## DSL 1.5

Every 1.4 document is a 1.5 document, and `MCPUIDSLVersion.current` is
`1.5`. What 1.5 defines is the contract between a runtime and the host that
embeds it: a runtime processes and draws documents, and outside operations,
consent and confirmation windows and built-in words are the host's.

### What changed from 1.4

| Subject | 1.4 | 1.5 |
|---------|-----|-----|
| Who applies the permission policy | The runtime | The host; the rules are in this package as pure functions |
| `PermissionsConfig`, `TrustLevel`, the declaration checks | In `flutter_mcp_ui_runtime` | Here (`PermissionsConfig`, `PermissionRules`, `DecisionRecords`) |
| `requestTiming` | Named by the specification, not parsed | A field of each declared category: `PermissionsConfig.timingOf(category)`, `PermissionsConfig.upfront` |
| `system.info` declaration | `true` or a list of items | Also an object, `{"items": [...], "requestTiming": "upfront"}` |
| `excludePaths` and globs in `paths` | Named by the specification, not read | Applied: `FilePermissionConfig.excludePaths`, `DeclaredPath` |
| A later minor a document may declare | `1.5` resolved to `1.4` | `1.5` is itself; `1.6` and later resolve to `1.5` |
| What the declared version decides | — | Listed in `DslRule`, one value for each row of spec 01 §1.7.5.1 |
| Channels | A type and its parameters | `ChannelSpecRegistry`, and `ChannelDefinition` with `binding`, `lifecycle`, `backpressure` |
| `system.microphone` | — | A permission category, for `voiceInput` |
| MCP resources a document shows | Read by `resource` actions into state | Also declared: `resources` on `PageDefinition` and `ApplicationDefinition`, admitted by the page and application schemas |

For this package that means the permission *rules* live here, with no widget,
no storage and no I/O, so any host can call them:

```dart
// The declaration in effect on a page: the page's over the application's.
final declaration = PermissionRules.inEffect(appPermissions, pagePermissions);

// Does this trust level open the category at all?
PermissionRules.trustAllows(TrustLevel.basic, 'file.read');

// Does the declaration admit this action on this target?
final verdict = PermissionRules.check(
    'client.readFile', {'path': '/data/a.json'}, declaration);

// The status word a document reads as {{permissions.file.read.status}}.
final status = PermissionRules.status('file.read',
    offered: true, level: TrustLevel.basic, declaration: declaration,
    decisions: DecisionRecords.decode(storedJson));
```

| Type | What it is |
|------|------------|
| `PermissionsConfig` | The parsed `permissions` declaration (nested, dotted and short spellings) |
| `PermissionRules` | Trust table, declaration check for an action, a channel or an embedding chain, consent, the scope a decision is stored under, the status word |
| `DecisionRecords` · `StoredDecision` | The stored-decision record and its key, so decisions written by one host are read by another |
| `TrustLevel` · `PermissionCategories` · `PermissionStatus` | The names |

The rules are held to the specification's `conformance/permissions.yaml` by a
vector test. A host that wants them applied for it takes `BuiltInPolicy` from
`flutter_mcp_ui_runtime` and supplies the window that asks.

## Quick Start

```dart
import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';

// Themes round-trip through the W3C DTCG interchange format (spec §5b).
final theme = ThemeDefinition.defaultLight(seedHex: '#6750A4');
final dtcg = theme.toDtcg();
final restored = ThemeDefinition.fromDtcg(dtcg);

// Widget subtrees are built from the canonical type constants, so a typo is
// a compile error rather than a widget that silently fails to render.
final layout = WidgetDefinition(
  type: WidgetTypes.linear,
  properties: {'direction': 'vertical'},
  children: [
    WidgetDefinition(type: WidgetTypes.text, properties: {'text': 'Hello'}),
  ],
);

// toJson() writes the DSL shape: properties sit beside `type`.
// {type: linear, direction: vertical, children: [{type: text, text: Hello}]}
final json = layout.toJson();
```

## Learn more

- **Samples** — runnable examples: [github.com/makemind-academy](https://github.com/makemind-academy)
- **Lessons** — step-by-step courses: [academy.makemind.dev](https://academy.makemind.dev)
- **Magazine** — articles and case studies: [makemind.dev](https://makemind.dev)

## Support

- [Issue Tracker](https://github.com/app-appplayer/flutter_mcp_ui_core/issues)
- [Discussions](https://github.com/app-appplayer/flutter_mcp_ui_core/discussions)

## License

MIT — see [LICENSE](LICENSE).
