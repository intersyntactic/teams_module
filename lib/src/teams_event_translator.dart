import 'package:is_annotation_shapes/is_annotation_shapes.dart'
    show ApprovedVerdict, HeldOffVerdict, VerdictOnShownMessage;
import 'package:is_conversation_vocabulary/is_conversation_vocabulary.dart'
    show AddressInExternalSystem, ConversationKind, RepliesUnderWebAddress;
import 'package:is_docking_station_api/is_docking_station_api.dart';
import 'package:is_relayed_event_vocabulary/is_relayed_event_vocabulary.dart'
    show EventKey, RelayedEvent, RelayedEventSource;

import 'teams_event.dart';
import 'teams_gate.dart';
import 'teams_ids.dart';
import 'teams_requests.dart';
import 'teams_said.dart';

/// The source the Teams relay records its events under, so they are
/// `teams-event` entries, and the one this translator reads.
final teamsEventSource = RelayedEventSource.parse('teams')!;

/// The Teams module's translator, for the docking station: what each event
/// the Teams relay recorded is, in the docking station's terms, in the
/// logbook's order.
///
/// It describes and decides nothing, since the docking station is what
/// admits events under trajectories (RULINGS): a message is [MessageSaid]
/// with the [UserSaid] made from it, CAM or a person added to a
/// conversation is [ActorsJoinedAddress], a press of Approve or Not yet on a
/// card is [ShownMessageJudged] for that card, a press of a reply's "Close
/// trajectory" is [PersonAskedToCloseTrajectory] naming that reply and the
/// trajectory its data names, and everything else is [NothingToAdmit] for
/// now:
///
/// - a Close whose data names no trajectory. That id is the one thing read
///   from a card's own data, which the client sends back and could forge;
///   the docking station closes it only while it is the trajectory open at
///   the press's address, so a forged one reaches only what the presser
///   could close anyway;
/// - a message action's dialog opening, or its submission, such as call
///   settings';
/// - an `installationUpdate`, which Teams sends beside the
///   `conversationUpdate` of the same join, so one join is read once;
/// - an edit or a delete, until conversation_shapes has a shape for what a
///   message became;
/// - a press of Edit, which only reopens the choice on a card, and any verb
///   the cards don't send. No card takes a typed correction yet; when one
///   does, what was typed goes into [ProposedCorrectionVerdict] as text, and
///   the crux reads it as the shown shape's value.
///
/// An address is Teams' conversation id as Teams sends it. In a channel
/// that names a thread, `<channel>;messageid=<the thread's first post>`, so
/// each thread is an address of its own, and an answer sent back to it
/// lands in the thread; its [AdmissibleEvent.containingAddress] is its channel, the
/// mission whose trajectory it is (Nick, 15 Nov 21:00 and 21:03).
///
/// Event keys: `message:<id>` for something said,
/// `conversationUpdate:<id>` for a join, and `invoke:<id>` for a press. Teams
/// sends a redelivery with the same activity id, so the two events it makes
/// share a key; two activities have two.
final class TeamsEventTranslator
    implements TranslatesRelayedEvents<TeamsEventTranslatorState> {
  const TeamsEventTranslator();

  @override
  RelayedEventSource get source => teamsEventSource;

  @override
  TeamsEventTranslatorState get start => TeamsEventTranslatorState.empty;

  @override
  StepTaken<TeamsEventTranslatorState> step(
    TeamsEventTranslatorState state,
    RelayedEvent recorded,
  ) {
    final TeamsEvent event;
    try {
      event = teamsRecordedEvent(recorded.bytes);
    } on FormatException {
      // A newer projection is for a newer translator; anything else is a
      // body no version of this one reads.
      return switch (teamsRecordedProjectionVersion(recorded.bytes)) {
        final version? =>
          TranslatorBehindRelay.of(
                readsVersion: teamsProjectionVersion,
                eventVersion: version,
              ) ??
              const EventUnreadable(),
        null => const EventUnreadable(),
      };
    }
    // Learnt first, so a person quoting themselves is named even when this
    // is the first the logbook has heard from them.
    final next = state.learnt(event);
    return switch (_read(event, next)) {
      final translated? => EventTranslated(next, translated),
      null => const EventUnreadable(),
    };
  }

  /// What [event] is, [NothingToAdmit] where there is nothing to admit by
  /// design, or null where a part it needs (its address, key or card) can't
  /// be read.
  static TranslatedEvent? _read(
    TeamsEvent event,
    TeamsEventTranslatorState state,
  ) {
    final address = AddressInExternalSystem.parse(
      'teams:${event.conversation}',
    );
    if (address == null) return null;
    // A thread sits inside its channel. A team-wide event arrives in the
    // team's first channel itself, which sits inside nothing.
    final containingAddress = switch (event.channel) {
      final c? when c != event.conversation => AddressInExternalSystem.parse(
        'teams:$c',
      ),
      _ => null,
    };
    // The gate held the token's audience to the activity's recipient, so
    // this is the bot Teams verified it was sent to.
    final addressedTo = teamsBotActor(event.tenant, event.bot);
    // The gate held serviceUrl to the token's `serviceurl` claim, so the
    // origin is the one Microsoft signed for; the path is the conversation.
    // Teams' Bot Connector takes a reply under a web address that names
    // the conversation.
    final replyEndpoint = switch (teamsReplyEndpoint(
      event.serviceUrl,
      event.conversation,
    )) {
      final prefix? => RepliesUnderWebAddress(prefix),
      null => null,
    };
    switch (event) {
      case TeamsMessage():
        final key = EventKey.parse('message:${event.id}');
        // A message it can't refer to is one it can't read. Past that,
        // teamsSaid is null for a sender with no Entra id (a person the
        // trajectory can't name) or no words and no quote: nothing to admit.
        if (key == null || event.ref == null) return null;
        final node = teamsSaid(event, entraOf: state.entraIdOf);
        if (node == null) return const NothingToAdmit();
        return MessageSaid(
          addressInExternalSystem: address,
          containingAddress: containingAddress,
          addressedTo: addressedTo,
          replyEndpoint: replyEndpoint,
          conversationKind: teamsConversationKind(event.conversationType),
          // The app asks for no permission to read every message, so Teams
          // delivers a bot only its one-to-one chats and what @mentions it.
          forTheAgent: WhetherForTheAgent.everyMessageHereIsForTheAgent,
          byAPerson: teamsSaidByAPerson(event),
          key: key,
          node: node,
        );
      case TeamsConversationUpdate():
        final key = EventKey.parse('conversationUpdate:${event.id}');
        if (key == null) return null;
        // A join of nobody this translator can name is nothing to admit.
        return ActorsJoinedAddress.of(
              addressInExternalSystem: address,
              containingAddress: containingAddress,
              addressedTo: addressedTo,
              replyEndpoint: replyEndpoint,
              from: event.actor,
              key: key,
              joiners: [
                for (final user in event.added)
                  ?teamsActor(
                    event.tenant,
                    user: user,
                    entra: state.entraIdOf(user),
                  ),
              ],
            ) ??
            const NothingToAdmit();
      case TeamsCardAction(:final card?, :final actor?):
        final key = EventKey.parse('invoke:${event.id}');
        final to = TeamsMessageRef.of(event.conversation, card)?.source;
        if (key == null || to == null) return null;
        ShownMessageJudged judged(VerdictOnShownMessage verdict) =>
            ShownMessageJudged(
              addressInExternalSystem: address,
              containingAddress: containingAddress,
              addressedTo: addressedTo,
              replyEndpoint: replyEndpoint,
              from: actor,
              key: key,
              to: to,
              verdict: verdict,
            );
        return switch (event.verb) {
          CardActionVerb.approve => judged(const ApprovedVerdict()),
          CardActionVerb.notYet => judged(const HeldOffVerdict()),
          // A Close names the trajectory its reply was in; one that names
          // none closes nothing.
          CardActionVerb.close => switch (event.trajectory) {
            final trajectory? => PersonAskedToCloseTrajectory(
              addressInExternalSystem: address,
              containingAddress: containingAddress,
              addressedTo: addressedTo,
              replyEndpoint: replyEndpoint,
              from: actor,
              key: key,
              message: to,
              trajectory: trajectory,
            ),
            null => const NothingToAdmit(),
          },
          // Edit only reopens the choice on a card.
          CardActionVerb.edit || null => const NothingToAdmit(),
        };
      case TeamsCardAction() ||
          TeamsMessageUpdate() ||
          TeamsMessageDelete() ||
          TeamsMessageActionOpen() ||
          TeamsMessageActionSubmit() ||
          TeamsInstallationUpdate():
        return const NothingToAdmit();
    }
  }
}

/// The kind of conversation Teams' `conversationType` names. A channel is
/// [ConversationKind.notKnown], never public: a bot's activity doesn't say
/// whether a channel is standard or private, and calling it public would
/// claim what the translator can't see. A type Teams doesn't name, or none,
/// is not known either.
ConversationKind teamsConversationKind(String? conversationType) =>
    // wire-ok: Teams' conversationType, read once here.
    switch (conversationType) {
      'personal' => ConversationKind.oneToOne,
      'groupChat' => ConversationKind.groupChat,
      _ => ConversationKind.notKnown,
    };

/// What the Teams translator carries from one event to the next: which Entra
/// user each Teams channel id belongs to, as far as the logbook says. A
/// quote names its author only by channel id, and so does a join, so
/// either is named only if that person has been heard from.
///
/// Never changed: [learnt] gives a new one when there is something new,
/// and this one otherwise, which is almost always.
final class TeamsEventTranslatorState {
  const TeamsEventTranslatorState._(this._entraIds);

  /// Before any event.
  static const empty = TeamsEventTranslatorState._({});

  final Map<TeamsUserId, EntraObjectId> _entraIds;

  /// The Entra object id of the person Teams calls [user], or null when
  /// they haven't been heard from.
  EntraObjectId? entraIdOf(TeamsUserId user) => _entraIds[user];

  /// This, with who sent [event], when Teams named both their channel id
  /// and their Entra object id.
  TeamsEventTranslatorState learnt(TeamsEvent event) {
    if ((event.from, event.fromAadObjectId) case (final from?, final entra?)
        when _entraIds[from] != entra) {
      return TeamsEventTranslatorState._(
        Map.unmodifiable({..._entraIds, from: entra}),
      );
    }
    return this;
  }
}

/// Whether a person or a bot sent [event], from the two patterns seen in
/// what the relay records: a person's channel id `29:…` with an Entra
/// object id, and a bot's `28:<app id>` with none. Anything else, such as a
/// sender with no id, is [WhetherSaidByAPerson.notKnown], never a guess.
WhetherSaidByAPerson teamsSaidByAPerson(TeamsEvent event) =>
    switch ((event.from, event.fromAadObjectId)) {
      (final from?, _?) when !from.isBot => WhetherSaidByAPerson.saidByAPerson,
      (final from?, null) when from.isBot => WhetherSaidByAPerson.saidByABot,
      _ => WhetherSaidByAPerson.notKnown,
    };
