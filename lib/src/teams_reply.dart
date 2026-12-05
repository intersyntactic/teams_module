/// The Teams drawing of a reply: how a reply shows in a Teams conversation,
/// going out.
///
/// A reply is drawn as an Adaptive Card per message, its text in it, and at
/// the bottom a footer saying the turn and how full the model's context is,
/// with "Close trajectory" in the card's menu. A reply too long for one
/// message is split across several, in order, and only the last carries
/// the footer, the menu and any note that the reply was cut off.
///
/// teams_module is the one place these bytes are made: [drawTeamsReply]
/// draws them, and `TeamsReplyRequests` turns them into the requests that
/// post them, to the conversation's reply endpoint as the logbook recorded
/// it.
library;

import 'dart:convert';

import 'package:is_model_vocabulary/is_model_vocabulary.dart'
    show CutOffReply, ModelReply, ModelUsage;
import 'package:is_shapes/is_shapes.dart' show TrajectoryId;

import 'teams_event.dart' show CardActionVerb;
import 'teams_reply_markdown.dart';

/// The most a message may weigh, encoded, by Microsoft's docs: about 28 KB.
/// Not yet measured against Teams.
const teamsMessageByteCap = 28000;

/// The most messages one reply goes out as. Past it the reply is cut off at
/// the last message, which says so: each message is up to
/// [teamsMessageByteCap], and every byte sent is kept in the logbook too.
const teamsReplyMaxMessages = 10;

/// [reply] as the Teams messages it goes out as, in posting order, each
/// [teamsMessageByteCap] or less once encoded, at most
/// [teamsReplyMaxMessages], the last closing [trajectory]. Always at least
/// one.
List<Map<String, Object?>> teamsReplyActivities(
  ModelReply reply, {
  required TrajectoryId trajectory,
  int byteCap = teamsMessageByteCap,
}) => drawTeamsReply(
  reply.text,
  trajectory: trajectory,
  footer: switch (reply.usage) {
    final usage? => contextFooter(usage),
    null => null,
  },
  cutOff: reply is CutOffReply,
  byteCap: byteCap,
  maxMessages: teamsReplyMaxMessages,
);

/// The reply [text] drawn for Teams: the messages it shows as, in posting
/// order, each [byteCap] or less once encoded, the last carrying [footer],
/// the menu that closes [trajectory] and, when [cutOff] or when it takes
/// more than [maxMessages], a note that it was cut off. Always at least
/// one. The last shows [closeState]; which state it shows never changes how
/// the reply is split. Pure: the same inputs draw the same bytes.
///
/// Throws an [ArgumentError] when [maxMessages] is below one, or when
/// [byteCap] can't hold the card with [footer] and a piece cut down to one
/// character.
List<Map<String, Object?>> drawTeamsReply(
  String text, {
  required TrajectoryId trajectory,
  String? footer,
  bool cutOff = false,
  int byteCap = teamsMessageByteCap,
  int? maxMessages,
  ReplyCardCloseState closeState = ReplyCardCloseState.closeOffered,
}) {
  if (maxMessages != null && maxMessages < 1) {
    throw ArgumentError.value(maxMessages, 'maxMessages', 'is below one');
  }
  bool fitsAsLast(List<ReplyMarkdownBlock> body, {required bool cut}) =>
      ReplyCardCloseState.values.every(
        (state) =>
            utf8
                .encode(
                  jsonEncode(
                    _activity(
                      body,
                      closes: trajectory,
                      cutOff: cut,
                      footer: footer,
                      closeState: state,
                    ),
                  ),
                )
                .length <=
            byteCap,
      );
  // Every message is weighed as the last would be in each close state,
  // footer and all, and with the cut-off note whenever the reply could be
  // cut, so one that fits stays fitting wherever it lands, the last place
  // included, and an edit of the last splits the reply as its post did.
  final weighCut = cutOff || maxMessages != null;
  bool fits(ReplyMarkdownBlock block) => fitsAsLast([block], cut: weighCut);
  final pieces = [
    for (final block in replyMarkdownBlocks(text))
      ...(fits(block) ? [block] : block.splitToFit(fits)),
  ];
  var messages = <List<ReplyMarkdownBlock>>[];
  var body = <ReplyMarkdownBlock>[];
  for (final piece in pieces) {
    if (body.isNotEmpty && !fitsAsLast([...body, piece], cut: weighCut)) {
      messages.add(body);
      body = [];
    }
    body.add(piece);
  }
  messages.add(body);
  var cut = cutOff;
  if (maxMessages != null && messages.length > maxMessages) {
    cut = true;
    messages = messages.sublist(0, maxMessages);
  }
  return [
    for (var i = 0; i < messages.length; i++)
      i == messages.length - 1
          ? _activity(
              messages[i],
              closes: trajectory,
              cutOff: cut,
              footer: footer,
              closeState: closeState,
            )
          : _activity(messages[i], closes: null, cutOff: false, footer: null),
  ];
}

/// The footer under a reply: `3.7 · context 152k of 200k (76%)`, with each
/// part only when given, or null when none is. [turn] and [step] are as
/// shown, and together read `turn.step`; either alone is named, `turn 3` or
/// `step 7`. A turn is a person's message through to its final reply; a step
/// is one model call within that turn and what it caused.
String? replyFooter({
  int? turn,
  int? step,
  int? contextTokens,
  int? contextWindow,
}) {
  final parts = [
    ?switch ((turn, step)) {
      (final t?, final s?) => '$t.$s',
      (final t?, null) => 'turn $t',
      (null, final s?) => 'step $s',
      (null, null) => null,
    },
    if (contextTokens != null) contextFooterOf(contextTokens, contextWindow),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// How full the model's context is after the call [usage] reports, such as
/// `context 152k of 200k (76%)`, or `context 152k` when the model's window
/// isn't known. Rounded up, never down: it is a warning.
String contextFooter(ModelUsage usage) =>
    contextFooterOf(usage.context, usage.contextWindow);

/// [used] tokens of a [window], as [contextFooter] says it.
String contextFooterOf(int used, int? window) {
  if (window == null || window <= 0) return 'context ${tokenCount(used)}';
  final percent = (used * 100 + window - 1) ~/ window;
  return 'context ${tokenCount(used)} of ${tokenCount(window)} ($percent%)';
}

/// [tokens] in thousands below a million and millions above, rounded up:
/// `152k`, `1.1M`, `2M`.
String tokenCount(int tokens) {
  final thousands = (tokens + 999) ~/ 1000;
  if (thousands < 1000) return '${thousands}k';
  final tenthsOfMillions = (tokens + 99999) ~/ 100000;
  final whole = tenthsOfMillions ~/ 10;
  final tenth = tenthsOfMillions % 10;
  return tenth == 0 ? '${whole}M' : '$whole.${tenth}M';
}

/// [text] in parts that each [fits], in order, which joined back with what
/// was cut between them give [text] again. Cut at a blank line where one
/// does, else at a line break, else between characters, never inside one.
/// One part when [text] fits whole, empty or not. Throws an
/// [ArgumentError] when a part would have to be less than one character.
List<String> splitToFit(String text, bool Function(String part) fits) {
  if (fits(text)) return [text];
  final parts = <String>[];
  for (final paragraph in _pack(text.split('\n\n'), '\n\n', fits)) {
    if (fits(paragraph)) {
      parts.add(paragraph);
      continue;
    }
    for (final line in _pack(paragraph.split('\n'), '\n', fits)) {
      parts.addAll(fits(line) ? [line] : _byCharacters(line, fits));
    }
  }
  return parts;
}

/// [pieces] joined by [separator] into as few runs as [fits] allows. A
/// piece too big on its own is its own run, left for the caller to cut.
List<String> _pack(
  List<String> pieces,
  String separator,
  bool Function(String) fits,
) {
  final runs = <String>[];
  String? run;
  for (final piece in pieces) {
    final joined = run == null ? piece : '$run$separator$piece';
    if (fits(joined)) {
      run = joined;
    } else {
      if (run != null) runs.add(run);
      run = piece;
    }
  }
  if (run != null) runs.add(run);
  return runs;
}

/// [line] cut between characters into the longest runs that [fits]. A
/// character is a Unicode code point, so no cut lands inside one.
List<String> _byCharacters(String line, bool Function(String) fits) {
  final characters = line.runes.toList();
  final runs = <String>[];
  var start = 0;
  while (start < characters.length) {
    // The longest run from start that fits, found by halving.
    var low = start + 1, high = characters.length;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (fits(String.fromCharCodes(characters, start, mid))) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    final run = String.fromCharCodes(characters, start, low);
    if (!fits(run)) {
      throw ArgumentError.value(
        run,
        'fits',
        'refuses even one character, so nothing can be cut to fit it',
      );
    }
    runs.add(run);
    start = low;
  }
  return runs;
}

/// What a reply's last card shows about closing its trajectory. A reply is
/// posted [closeOffered]; the card is edited to one of the others once a
/// press of "Close trajectory" is decided, or isn't in time.
enum ReplyCardCloseState {
  /// "Close trajectory" in the card's menu.
  closeOffered(null),

  /// The trajectory was closed. No menu.
  closed('Trajectory closed.'),

  /// The close was refused: the trajectory the card names was not the one
  /// open at its address, whether it had closed, belongs to another
  /// address, or nothing was open there. No menu, since pressing again
  /// can't change that.
  notOpenAtAddress('Not open here'),

  /// No decision came within the airlock's time limit. A Retry button sends
  /// the same close, and a later decision can still make it [closed].
  noDecisionInTime("Couldn't close");

  const ReplyCardCloseState(this.note);

  /// The line under the footer saying how the close went; null while the
  /// close is still on offer.
  final String? note;
}

/// The last message of reply [text] as drawn with [closeState]: the card
/// [drawTeamsReply] posted last, with the same arguments, for editing in
/// place once a close of [trajectory] is decided. Every reply is drawn
/// weighed for every state, so this weighs no more than [byteCap].
Map<String, Object?> drawTeamsReplyLastCard(
  String text, {
  required TrajectoryId trajectory,
  required ReplyCardCloseState closeState,
  String? footer,
  bool cutOff = false,
  int byteCap = teamsMessageByteCap,
  int? maxMessages,
}) => drawTeamsReply(
  text,
  trajectory: trajectory,
  footer: footer,
  cutOff: cutOff,
  byteCap: byteCap,
  maxMessages: maxMessages,
  closeState: closeState,
).last;

/// One message: an Adaptive Card 1.5, the shape that rendered in every
/// tenant tried, holding [blocks], then the cut-off note and the [footer]
/// when there are any. A reply's last message [closes] its trajectory, as
/// [closeState] shows: on offer, "Close trajectory" is a secondary action,
/// which Teams draws in the card's overflow menu rather than as a button,
/// its data naming the trajectory; after, a note under the footer, and for
/// [ReplyCardCloseState.noDecisionInTime] a Retry button sending the same
/// close. A press of either is read as [CardActionVerb.close].
Map<String, Object?> _activity(
  List<ReplyMarkdownBlock> blocks, {
  required TrajectoryId? closes,
  required bool cutOff,
  required String? footer,
  ReplyCardCloseState closeState = ReplyCardCloseState.closeOffered,
}) => {
  'type': 'message',
  'attachments': [
    {
      'contentType': 'application/vnd.microsoft.card.adaptive',
      'content': {
        r'$schema': 'http://adaptivecards.io/schemas/adaptive-card.json',
        'type': 'AdaptiveCard',
        'version': '1.5',
        'body': [
          for (final block in blocks) block.cardElement,
          if (cutOff)
            {
              'type': 'TextBlock',
              'text': '(reply cut off)',
              'wrap': true,
              'isSubtle': true,
            },
          if (footer != null)
            {
              'type': 'TextBlock',
              'text': footer,
              'wrap': true,
              'isSubtle': true,
            },
          if (closes != null && closeState.note != null)
            {
              'type': 'TextBlock',
              'text': closeState.note,
              'wrap': true,
              if (closeState == ReplyCardCloseState.noDecisionInTime)
                'color': 'Attention',
            },
        ],
        if (closes != null)
          ...switch (closeState) {
            ReplyCardCloseState.closeOffered => {
              'actions': [
                {
                  'type': 'Action.Execute',
                  'title': 'Close trajectory',
                  'verb': CardActionVerb.close.asSent,
                  'data': {'trajectory': closes.hex},
                  'mode': 'secondary',
                },
              ],
            },
            ReplyCardCloseState.noDecisionInTime => {
              'actions': [
                {
                  'type': 'Action.Execute',
                  'title': 'Retry',
                  'verb': CardActionVerb.close.asSent,
                  'data': {'trajectory': closes.hex},
                },
              ],
            },
            ReplyCardCloseState.closed ||
            ReplyCardCloseState.notOpenAtAddress => const <String, Object?>{},
          },
      },
    },
  ],
};
