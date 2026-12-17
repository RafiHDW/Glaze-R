import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A button the composer itself owns, because its effect lands on the composer
/// rather than on the chat: the drawer toggle, the image attachment and the
/// guidance field.
///
/// Ids are persisted, so never rename an enum value — add a new one and let
/// [ComposerPin.decode] drop the old id.
enum ComposerAction {
  /// Opens the Tools / Actions drawer. Never offered on desktop, where the
  /// drawer lives in the right sidebar instead.
  drawer('drawer', Icons.auto_awesome, 'composer_action_drawer'),

  /// Attaches an image to the next message.
  attach('attach', Icons.attach_file, 'composer_action_attach'),

  /// Toggles the guidance field (the steering note sent alongside the reply).
  guidance('guidance', Icons.north_east, 'composer_action_guidance'),

  /// Wraps the caret / selection in a pair of asterisks — the markdown
  /// emphasis marker — with the caret left between them.
  ///
  /// Wears the `**` token rather than an icon, matching the fullscreen editor's
  /// format bar: a star glyph would name the button after the wrong character.
  asterisk(
    'asterisk',
    Icons.star_border,
    'composer_action_asterisk',
    glyph: '**',
  ),

  /// Same, for a pair of double quotes.
  quote('quote', Icons.format_quote, 'composer_action_quote');

  final String id;
  final IconData icon;
  final String labelKey;

  /// A short text token to draw in place of [icon], for a button that stands
  /// for characters it types rather than for a feature to open.
  final String? glyph;

  const ComposerAction(this.id, this.icon, this.labelKey, {this.glyph});

  String get label => labelKey.tr();

  /// The drawer toggle is the only way *into* the drawer, so it has no card to
  /// be demoted onto and never leaves the pinned row. Everything else has a
  /// home in the Actions tab and can move both ways.
  bool get isPermanent => this == ComposerAction.drawer;

  /// The delimiter an insert action wraps the selection with, or null for an
  /// action that does something rather than type.
  String? get insertToken => switch (this) {
    ComposerAction.asterisk => '*',
    ComposerAction.quote => '"',
    _ => null,
  };

  /// True for the two pair-insert buttons.
  ///
  /// They are the only actions that may be hidden: everything else is a way
  /// into a feature, while these only type, and a user who never writes
  /// markdown has nothing to lose by putting them away.
  bool get isInsert => insertToken != null;

  /// Actions that appear as cards in the drawer's Actions tab while unpinned.
  ///
  /// Includes the insert buttons — they live in the tab only until the user
  /// drags them up onto the composer row.
  static Iterable<ComposerAction> get demotable =>
      values.where((a) => !a.isPermanent);

  static ComposerAction? byId(String id) {
    for (final action in values) {
      if (action.id == id) return action;
    }
    return null;
  }
}

/// Which half of the app a pinned button borrows its behaviour from.
enum ComposerPinKind {
  /// A [ComposerAction] — the composer runs it itself.
  action,

  /// A quick reply from the drawer's Actions tab, by [QuickReply.id].
  reply,

  /// A card from the drawer's Tools tab, by `MagicDrawerItemDef.id`.
  tool,
}

/// One button in the row under the composer.
///
/// The row used to hold [ComposerAction]s alone, configured from a settings
/// sheet. It now holds anything the drawer holds, and is configured from the
/// drawer itself: the up-arrow badge on a card pins it here, the down-arrow
/// badge on a button sends it back. A pinned item is filtered out of its
/// drawer tab, so nothing is ever offered in both places at once.
@immutable
class ComposerPin {
  final ComposerPinKind kind;

  /// Identifies the thing inside [kind] — an action id, a quick-reply id or a
  /// drawer item id.
  final String refId;

  const ComposerPin({required this.kind, required this.refId});

  factory ComposerPin.action(ComposerAction action) =>
      ComposerPin(kind: ComposerPinKind.action, refId: action.id);

  factory ComposerPin.reply(String replyId) =>
      ComposerPin(kind: ComposerPinKind.reply, refId: replyId);

  factory ComposerPin.tool(String itemId) =>
      ComposerPin(kind: ComposerPinKind.tool, refId: itemId);

  /// The action this pin runs, or null when it is a reply or a tool.
  ComposerAction? get asAction =>
      kind == ComposerPinKind.action ? ComposerAction.byId(refId) : null;

  /// True for a pin that must stay in the row — see [ComposerAction.isPermanent].
  bool get isPermanent => asAction?.isPermanent ?? false;

  String encode() => '${kind.name}:$refId';

  /// Parses a stored id, or null when this build cannot honour it.
  ///
  /// A payload with no separator is a `composer_actions_v1` entry from before
  /// the row could hold anything but actions; those were bare action ids.
  static ComposerPin? decode(String raw) {
    final separator = raw.indexOf(':');
    if (separator < 0) {
      final action = ComposerAction.byId(raw);
      return action == null ? null : ComposerPin.action(action);
    }
    final name = raw.substring(0, separator);
    final refId = raw.substring(separator + 1);
    if (refId.isEmpty) return null;
    for (final kind in ComposerPinKind.values) {
      if (kind.name != name) continue;
      if (kind == ComposerPinKind.action &&
          ComposerAction.byId(refId) == null) {
        return null;
      }
      return ComposerPin(kind: kind, refId: refId);
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ComposerPin && other.kind == kind && other.refId == refId;

  @override
  int get hashCode => Object.hash(kind, refId);

  @override
  String toString() => encode();
}

/// Lets the drawer run a [ComposerAction] whose card it is showing.
///
/// Attach / guidance act on the composer's own controllers, which
/// only [ChatInputBar] holds. The composer registers itself here on mount; the
/// Actions tab looks the handler up when one of those cards is tapped. A plain
/// holder rather than notifier state because nothing rebuilds on it — the
/// composer is always mounted whenever the drawer is open.
class ComposerActionBridge {
  void Function(ComposerAction action)? _run;

  void register(void Function(ComposerAction action) run) => _run = run;

  /// Identity-checked so a composer that is being replaced (a session switch
  /// re-keys [ChatInputBar]) cannot unregister its successor.
  void unregister(void Function(ComposerAction action) run) {
    if (identical(_run, run)) _run = null;
  }

  bool get isAvailable => _run != null;

  void run(ComposerAction action) => _run?.call(action);
}

final composerActionBridgeProvider = Provider<ComposerActionBridge>(
  (ref) => ComposerActionBridge(),
);
