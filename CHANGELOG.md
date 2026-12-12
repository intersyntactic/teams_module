# Changelog

Each version is tagged `is_teams_module-vX.Y.Z` (annotated) on main, or
on its release branch when it is cut from an earlier tag. From 0.0.27
each is also published on pub.dev, where services depend on it; earlier
versions are tags only, pinned by git. Versions up to 0.0.20 carry a bare
`vX.Y.Z` tag.

## 0.4.0

- Breaking: `is_docking_station_api` ^0.28.0 (was ^0.26.0). A docking
  station on 0.28 starts a new logbook.
- `MessageSaid.byAPerson` says who sent a message, from
  `teamsSaidByAPerson`. A `29:` channel id with an Entra object id is
  `saidByAPerson`; a `28:` id with none is `saidByABot`; anything else
  is `notKnown`. The relay records no `from.role`, so this reads the
  sender's id instead.

## 0.3.2

- `is_airlock_api` ^0.39.0 (was ^0.38.0), for the checked_json 0.6
  window. No code here calls a changed name. A reply writer that throws
  while drawing is now denied as `ReplyDoesNotFitEndpoint` instead of
  the throw leaving `decided`. `TeamsReplyRequests.draw` still throws
  `ArgumentError` for an endpoint with no path for activities, so such a
  reply is now denied, not thrown.

## 0.3.1

- The gate no longer leaves part of an activity out of its event. What
  Teams really sends now has a type, and anything else refuses the
  activity as `activityMalformed`.
- Projection version 2. `TeamsMention` is sealed:
  `TeamsMentionOfAccount` (a channel account id and a name) or
  `TeamsMentionOfSomethingElse` (a tag, a channel or a team, by its name
  alone; a projection records it without an `id`). `InstallationAction`
  gains `addUpgrade` and `removeUpgrade`, and
  `TeamsInstallationUpdate.action` is required.
- Refused as malformed, where before they were dropped silently: a
  sender id or Entra id not in its form, a member that isn't a channel
  account, a mention naming no id, a quoted reply without its message or
  its author's channel account id, an attachment with no content type, a
  card press whose verb or trajectory our cards never send, a dialog
  value that is not text, a number or a toggle, and an install action
  Teams doesn't send, or none.
- 0.1.1 carries the same change on the 0.1 line, so both write
  projection version 2.

## 0.3.0

- On the checked_json 0.6 window's final set: is_airlock_api ^0.38.0,
  is_docking_station_api ^0.26.0, is_conversation_vocabulary ^0.9.0 and
  is_content_id ^0.2.1.
- `TeamsEventTranslator.step` returns docking_station_api's `StepTaken`:
  `EventTranslated` for what it reads, `EventUnreadable` where it used to
  answer `NothingToAdmit` for something it couldn't read (bytes that
  aren't a projection, an older projection, or an address, event key,
  message reference or card reference that can't be made), so the
  docking station logs it
  rather than dropping it silently, and `TranslatorBehindRelay` for a
  projection newer than it reads.
- What has nothing to admit by design is still `NothingToAdmit`: a
  message with no words or no sender, a join of nobody it can name, a
  Close naming no trajectory, an Edit press, and the event kinds it
  doesn't admit yet.
- `teamsRecordedProjectionVersion`: the projection version recorded bytes
  name.

## 0.2.0

- On the checked_json 0.6 window's set: checked_json ^0.6.0,
  is_airlock_api ^0.37.0, is_docking_station_api ^0.24.0,
  is_annotation_shapes ^0.8.0, is_conversation_vocabulary ^0.8.0,
  is_model_vocabulary ^0.7.0, is_outcome_vocabulary ^0.3.0,
  is_relay ^0.20.0, is_relayed_event_vocabulary ^0.6.0, is_shapes ^0.8.0,
  is_web_address_vocabulary ^0.3.0 and is_web_request_vocabulary ^0.7.0,
  locked with is_logbook_format 0.5.2.
- A recorded call-settings press reads what was entered by position, so
  a value that isn't text is refused as `entered{1}`, never by the
  sender's input id.
- A 2xx reply whose body a JSON-fields rule withheld (`BodyNotKept`) is
  read as no message id, so `StoppedPartway`, as a body with no `id` is.
- A malformed key in the Bot Framework key set is refused at its full
  path (`keys[0].n`).
- `teams-reply-drawing --reply-endpoint` refusals name the field in
  checked_json 0.6's form.

## 0.1.0

- A "Close trajectory" press is acknowledged "Closing…" rather than
  "Got it".
- On the dispatch cutover's set, all on is_logbook_format ^0.5.0:
  is_airlock_api ^0.34.0, is_docking_station_api ^0.23.0,
  is_conversation_vocabulary ^0.6.0, is_web_request_vocabulary ^0.5.0,
  is_web_address_vocabulary ^0.2.0, is_model_vocabulary ^0.6.0,
  is_outcome_vocabulary ^0.2.0 and is_sign_in_vocabulary ^0.1.4.
  Of is_airlock_api the module uses only `WritesReplyRequests`, which
  neither 0.32's change to decisions nor 0.34's pool-to-driver rename
  touches.
- is_relay ^0.18.0, on is_logbook_client ^0.11.0, and a direct
  dependency on is_relayed_event_vocabulary ^0.4.0, which now holds
  `RelayedEvent`, `RelayedEventSource`, `EventKey` and
  `encodeRelayedEvent`.
- `TeamsMessageRef` keeps the `SourceMessageId` it is built with. `of`
  refuses a part that isn't printable ASCII and a pair longer than 512
  characters, which is all is_conversation_vocabulary 0.6.0's
  `SourceMessageId.parse` admits, so a ref that exists always has a
  source.
- Requests are built with `ProposedRequest.change` and a `RequestBody`
  of `ContentType.json`. They carry no headers of their own, so the
  `content-type` sent is `application/json` (JSON is UTF-8 by definition)
  rather than `application/json; charset=utf-8`.
- `TeamsReplyRequests.posted` reads the sealed `WebResponse`: a 4xx
  `UnsuccessfulResponse` is `NothingRan`; any other unsuccessful answer,
  or a redirect not followed, is `StoppedPartway`; and a
  `SuccessfulResponse` is `Ran` with the id in its body.

## 0.0.33

- Lock only, cut from 0.0.32 on branch release/0.0.33, for the logbook
  0.8.0 deploy window with is_logbook_client 0.9.0 folded in: is_relay
  0.14.2 (0.14.1 on is_logbook_client ^0.9.0), is_logbook_client 0.9.0
  and is_logbook_format 0.2.3. The client reads the write socket's answer
  with the format's `WriteAnswer`; the bytes don't change, and its new
  refusal type is is_relay's to read, so no code changes. Every other
  locked version is 0.0.32's. Not in it: what main has gained since
  0.0.32, a Close trajectory press acknowledged "Closing…".

## 0.0.32

- Lock only, for the logbook 0.8.0 deploy window: is_relay 0.14.1
  (0.14.0 on is_logbook_client ^0.8.0), is_logbook_client 0.8.0,
  is_logbook_format 0.2.0 and is_docking_station_api 0.18.1. The
  client's breaking change is on the read side (`LogbookReader.tip`),
  format 0.2.0 and api 0.18.1 only stop re-exporting is_content_id, and
  the relay only writes, so no code changes. Every other locked version
  is 0.0.31's.

## 0.0.31

- `is_relay ^0.14.0`, which locks is_logbook_client 0.6.0 (Nick's choice
  for the 0.7-line deploy window). is_logbook_client 0.6 stops
  re-exporting `Kind`, `ObjectId`, `EntryId` and `TrajectoryId`;
  teams_module takes `TrajectoryId` from is_shapes and depends on
  is_logbook_client only through is_relay, so no code changes.
  is_logbook_format stays 0.1.0; every other locked version is 0.0.30's.

## 0.0.30

- The checked_json 0.5 / is_shapes 0.7 line: `checked_json ^0.5.0`,
  `is_shapes ^0.7.0`, `is_annotation_shapes ^0.7.0`,
  `is_docking_station_api ^0.18.0`, `is_airlock_api ^0.29.0`,
  `is_relay ^0.13.0` and `is_web_address_vocabulary ^0.1.4`. The floor of
  0.1.4 keeps every resolve on the version that refuses a non-port origin
  and repeats no refused value.
- Locked for the deploy window's aligned set: checked_json 0.5.0,
  is_shapes 0.7.0, is_annotation_shapes 0.7.0, is_docking_station_api
  0.18.0, is_airlock_api 0.29.1, is_relay 0.13.0, is_logbook_client 0.5.0
  (through is_relay), is_model_vocabulary 0.5.1, is_conversation_vocabulary
  0.3.3, is_web_address_vocabulary 0.1.4.
- No code changes: teams_module uses none of the id constructors is_shapes
  0.7 removed, and catches no exception type api 0.17 changed.

## 0.0.29

- `is_docking_station_api ^0.16.0` and `is_relay ^0.12.0`. 0.16.0 adds
  a `PersonChoseCallSettings` case to `TranslatedEvent`; teams_module
  does not build one yet, so what it translates is unchanged.
## 0.0.28

- Locks `is_web_address_vocabulary` 0.1.3, where an error message no
  longer echoes a refused value (which can hold a signed URL's token), so
  every build in the rules-table batch locks the same version. Otherwise
  0.0.27: the same code and constraints.

## 0.0.27

- Published on pub.dev, so a package published there (the airlock's
  `TeamsReplyRequests` use) can depend on it. Otherwise 0.0.26: the same
  code and the same locked versions.

## 0.0.26

- The rules-table batch's pins: is_airlock_api ^0.28.0,
  is_docking_station_api ^0.15.0 and is_relay ^0.11.0, which is on it.
  No code changes. `WritesReplyRequests` is unchanged in airlock_api
  0.28.0, and api 0.15.0's changes are to decisions, which teams_module
  neither reads nor writes; the events it translates into are unchanged.
- is_conversation_vocabulary stays locked at 0.3.0, the batch's version.
- A reply's markdown is drawn as the card elements Teams renders it with.
  A card's TextBlock renders only bold, italic, lists and links, so
  headings, fenced code, tables and block quotes showed as raw text. Now:
  a `#` heading is a bold TextBlock sized by its level; fenced code is
  Teams' CodeBlock, highlighted for the languages Teams names, with the
  same code in a monospace TextRun as its fallback for clients without
  CodeBlock (Teams mobile); a table is a Table, header first, falling back
  to the table as written; a `>` quote is a shaded Container. Everything
  else stays TextBlock markdown as written.
- A long reply is cut between blocks, and a block too big for one message
  is cut into blocks of its own kind: code between lines, blank ones kept,
  and a table between rows with its header repeated. A table whose header
  alone is too big is drawn as its text. When the reply can be cut off,
  every message keeps room for the note that says so.
- `\r\n` reads as a line break.
- Blank lines at the start and end of a reply are dropped, so `hi\n`
  draws as `hi`.

## 0.0.25

- Requires is_conversation_vocabulary ^0.3.0, with is_docking_station_api
  ^0.14.0, is_airlock_api ^0.27.0 and is_relay ^0.10.0, which are on it.
  No code changes: teams_module writes only `RepliesUnderWebAddress`, now
  a `WebReplyEndpoint`, which keeps `admitsAddress`, and it never builds
  or switches over `RepliesThroughDriverToAddress`. Its readers must be on
  api 0.14 before anything writes that case; teams_module never does.
- checked_json stays ^0.4.2: is_relay 0.10.0 holds it below 0.5.0.

## 0.0.24

- The lock holds is_airlock_api at 0.26.0, the version every other build
  in the api 0.12 window runs. teams_module uses only
  `WritesReplyRequests`, which 0.26.1 and 0.26.2 leave unchanged.

## 0.0.23

- Requires is_docking_station_api ^0.12.2 and is_conversation_vocabulary
  ^0.2.1. `AddressInExternalSystem` now comes only from the vocabulary;
  the api no longer declares it. The wire is unchanged, so every address
  already in a logbook reads the same.
- Requires is_relay ^0.9.0 (on api ^0.12.0) and checked_json ^0.4.2:
  teams-reply-drawing refuses a `--reply-endpoint` nested more than 512
  deep as a usage error (exit 64) where it could overflow the stack.
- Requires is_web_request_vocabulary ^0.1.1: a reply request can't
  carry two header names that differ only in case. Teams replies send one
  fixed `content-type`, so none changes.

## 0.0.22

- teams-reply-drawing's footer shows the turn and step together as
  `turn.step`, so `--turn 1 --step 2` reads `2.3` where it read
  `turn 2 · step 3`. It reads right once agent_loop sends `--step` as the
  model call's place within its turn
  (https://github.com/intersyntactic/agent_loop/pull/86). Either alone is
  still named: `turn 3`, `step 7`.

There is no 0.0.21: it was this file's name for 0.0.23 until 0.0.22
merged first.

## 0.0.20

- Requires and locks checked_json ^0.4.1. With 0.4.0, a Bearer token whose JWT header
  nests objects about 3,750 deep (about 25 KB) overflowed the stack while
  the gate read the header, before the signature is checked. That is an
  Error, which ends the relay, and anyone could send it. 0.4.1 refuses it
  as a FormatException, read as an unreadable token. An activity body
  nested as deep is refused as not JSON. The relay should never run
  v0.0.18 or v0.0.19, which lock 0.4.0. v0.0.16 and v0.0.17 lock 0.2.1 and
  0.3.0, which don't overflow.

## 0.0.19

- Off `is_effects`, which is broken up into one vocabulary per action:
  the request and response types now come from is_web_request_vocabulary
  ^0.1.0, and `Outcome` and its cases from is_outcome_vocabulary ^0.1.0.
  Their JSON is unchanged.
- Every dependency at its newest: is_airlock_api ^0.26.0,
  is_docking_station_api ^0.11.0, is_model_vocabulary ^0.5.0, is_relay
  ^0.8.0 and is_sign_in_vocabulary ^0.1.2.
- `MessageSaid` says every message Teams delivers is for the agent
  (`everyMessageHereIsForTheAgent`): the app asks for no permission to read
  every message, so Teams delivers a bot only its one-to-one chats and what
  @mentions it. A docking station reader on is_docking_station_api 0.10
  refuses the entries this writes.

## 0.0.18

- On the checked_json ^0.4.0 set: checked_json ^0.4.0, is_docking_station_api
  ^0.10.0, is_airlock_api ^0.25.0, is_conversation_vocabulary ^0.2.0,
  is_annotation_shapes ^0.5.0, is_model_vocabulary ^0.4.0, is_effects ^0.19.0
  and is_relay ^0.7.0.
- `MessageSaid` says what kind of conversation it was said in, by
  `teamsConversationKind`: `personal` is one-to-one, `groupChat` is a group
  chat, and a channel, or any type Teams doesn't name, is not known. A
  channel is never claimed public: a bot's activity doesn't say whether a
  channel is standard or private.
- `TeamsReplyRequests` implements `WritesReplyRequests<RepliesUnderWebAddress>`,
  which is is_airlock_api 0.25's name for the same interface.
- No change to the projection or the wire: every case's recorded bytes, and
  `teams-reply-drawing`'s output, are byte for byte what 0.0.17 wrote.

## 0.0.17

- On the checked_json ^0.3.0 set: checked_json ^0.3.0, is_docking_station_api
  ^0.9.0, is_relay ^0.6.0, is_annotation_shapes ^0.4.0, is_model_vocabulary
  ^0.3.0 and is_effects ^0.18.0. JSON with a key named twice, or an
  integer past 2^53 - 1, is refused rather than read.
- The conversation and reply types (`UserSaid`, `Quote`, `SourceMessageId`,
  `RepliesUnderWebAddress`, `ReplyContent`, `ReplyText`) come from
  is_conversation_vocabulary ^0.1.1, which replaces is_conversation_shapes
  and is_conversation_reply_vocabulary. `WritesWebAddressReplyRequests`
  comes from is_airlock_api ^0.24.0, which replaces the retired
  is_reply_requests_api.
- `teams-reply-drawing` reads `--reply-endpoint` with the same refusals, so
  an endpoint naming `origin` twice is a usage error (exit 64). Its output is
  otherwise byte for byte what 0.0.16 printed. No change to the projection or
  the wire.

## 0.0.16

- is_relay ^0.5.1, which writes with is_logbook_client ^0.4.0, the client
  for the 0.5 logbook. 0.0.15 locked is_logbook_client 0.3.0 through is_relay
  0.5.0, so the docking station service, on 0.4, couldn't build on it. No
  code change. The relay and the docking station still go in together, on
  this version.

## 0.0.15

- The Teams relay runs on is_relay ^0.5.0's projecting `RelayServer`.
  Teams' part is `TeamsDeliveryCheck`, a
  `ChecksAndProjectsDeliveries<TeamsToken>`: `checkHeaders` is
  `teamsToken`, `checkBody` is `teamsGateBody`. `TeamsRelay`,
  `recordEvent` and `RecordAnswer` are gone; serving, the 12-second budget,
  the body read, the write and the bound on writes (600 a minute, 60 at
  once) are is_relay's.
- **A `teams-event` entry holds a projection, not the body.** The relay
  records `TeamsEvent.projection()`: `"projection": 1`, the case, and only
  the fields the module reads, each typed, with no open subtree. A
  credential in a field the module never reads (a sign-in token, a
  single-sign-on token on a card press, a file's pre-authorised download
  link) is never written, whatever activity it arrives on. Text a person
  types is kept, on purpose. `teamsRecordedEvent` reads a projection back
  with `TeamsEvent.fromProjection`, strictly: another version, an unknown
  case or field, or a raw activity throws, and the translator reads that as
  nothing to admit.
- What each case keeps: a message's text, mentions (who, and the name
  shown), quote, `replyTo` and attachments by type and name only (never
  an address, since a sharing link carries its grant in its path, and
  never content); an edit's text and mentions; a card press's verb and the
  trajectory a Close names, not the rest of its `value`; a message action's
  command, the message it was opened on, and what a person entered, as
  text by input id (nothing nested); who joined or left; an install's
  action.
- `TeamsSourceSpec.tenants` is a `TenantsTaken`: `TenantsTaken.only(set)`,
  null for an empty set, or `TenantsTaken.anyTenant` by name. An empty
  allowlist no longer means every tenant, and the field is required.
- The gate no longer caps the body: is_relay reads it, and refuses one
  over its own cap first.
- **Only kinds with a case are recorded.** A message, edit, delete, card
  press, conversation update, install, and call settings opened (when the
  relay has a dialog for it) or submitted. Anything else is refused with a
  403 and recorded nowhere: typing, reactions, `event` activities, sign-in
  invokes in any spelling, other invokes, and message actions the manifest
  doesn't declare. The `signin/*` denylist, the wake sets, the
  `TeamsInvoke` catch-all and `invokeResponses` are gone;
  `TeamsSourceSpec.callSettingsDialog` replaces the last.
- An invoke's response is fixed by its case, and goes out only once the
  projection is recorded: with the logbook down, opening call settings
  gets a 503 and no dialog.
- Every gate refusal is a `TeamsRefusal`, with its own status and a fixed
  reason. Nothing a sender wrote reaches the log: the token refusals used
  to print its `kid`, `alg` and `iss`, and the tenant refusal its tenant.
- `TeamsCardAction.verb`, `.trajectory` and `TeamsMessage.quote` are fields,
  read once by the gate. New: `TeamsMessageActionOpen`, `TeamsMention`,
  `TeamsAttachmentReference`, `TeamsMessageAction`, `InstallationAction`.
- A logbook that doesn't record is a 503 (it was a 500).
- `BotFrameworkKeySource.keys()` is `current()`, which never waits: a
  request that arrives before any keys have is refused with a 503, and a
  refresh starts behind it, at most once every `retryAfter` (a minute)
  after a failed fetch. `refresh()` fetches, for the relay's boot.
- `LOGBOOK_SOCKET` must be an absolute path.

## 0.0.14

- A reply's footer says the turn and the step: `turn 3 · step 7 · context
  …`. A turn is a person's message through to its final reply; a step is
  one model call and what it caused. `teams-reply-drawing` takes
  `--step N` beside `--turn N`, both counted from 0, and shows each
  counted from 1. `replyFooter` takes `step`.
- `--turn` without `--step` is a loop from before steps had a name, whose
  `--turn` carries the step: its footer is exactly what 0.0.13 printed. That
  reading goes once every running loop sends both.

## 0.0.13

- The reply types (`RepliesUnderWebAddress`, `ReplyContent`, `ReplyText`,
  `ServerAssignedMessageId`) come from is_conversation_reply_vocabulary
  ^0.1.0. is_docking_station_api ^0.8.0 no longer re-exports them, and
  is_reply_requests_api ^0.2.0 uses them, so the module and everything it
  hands a reply endpoint to share one `ReplyEndpoint`. is_reply_vocabulary
  is gone. No behaviour change: `teams-reply-drawing` prints exactly what
  0.0.12 printed.

## 0.0.12

- `TeamsReplyRequests` implements is_reply_requests_api's
  `WritesWebAddressReplyRequests`, so the airlock can post a Teams reply as
  it posts a Slack one. `draw` gives each message of the reply, as
  `drawTeamsReply` draws it, as a `POST {prefix}activities` under the
  recorded `RepliesUnderWebAddress`, with no sign-in (the airlock sets the
  one it granted) and the response's body kept. `posted` reads the Bot
  Connector's `{"id"}` from that body: `Ran` with the id, `NothingRan` for a
  4xx, `StoppedPartway` with nothing done when it can't be told.
- The footer comes in with the reply's `ReplyContent`, decided with it,
  rather than being worked out here.
- `postTeamsReplyDrawing` and `teamsPostToEndpoint` are gone.
  `teams-reply-drawing` stays until the airlock posts replies itself; it
  now signs `TeamsReplyRequests`' requests, and prints exactly what 0.0.11
  printed.
- On is_effects ^0.17.0, which re-exports nothing, so the module depends on
  is_model_vocabulary, is_reply_vocabulary, is_sign_in_vocabulary and
  is_web_address_vocabulary directly.

## 0.0.11

- is_docking_station_api ^0.7.0, which brings is_reply_vocabulary 0.2.0.
  The lock holds the version set frozen at 05:51 UTC on 25 Nov, the same set
  as the other builds that compile this package in. No code change.

## 0.0.10

- Every dependency at its newest on pub.dev, so the builds that compile
  this package in lock the same versions: is_effects ^0.15.0 and
  is_docking_station_api ^0.6.0 (its JSON is unchanged from 0.5.0). No code
  change: the module names neither `Outcome.Refused` nor `ModelReply`.

## 0.0.9

- On is_docking_station_api ^0.5.0, where a reply endpoint is the sealed
  `ReplyEndpoint`. The translator gives Teams' as
  `RepliesUnderWebAddress(teamsReplyEndpoint(...))`: the Bot Connector
  takes a reply under a web address that names the conversation.
  `teams-reply-drawing`'s `--reply-endpoint` is unchanged, still the
  address prefix itself.

## 0.0.8

- The relay keeps no seen set, so a 200 always means recorded. A copy Teams
  re-sent while the first was still being recorded used to get a 200
  unrecorded; if the first copy's record then failed, the event was lost.
  Every copy is now recorded, and the docking station decides each event
  once. The gate's `hasSeen` and `TeamsGateDecision.seenKey` are gone with
  it, and `TeamsRelay`'s `seenFor` and `seenMax`.
- A chunked body over the cap no longer crashes the relay. Reading it
  stopped by cancelling the body, after which the refusal's `detachSocket`
  threw an `Error` the relay didn't catch. The body is now paused, not
  cancelled. A body cut short is a 400.
- One budget per request, 12 seconds by default, covers the keys, the body
  and the record, inside Teams' 15. `TeamsRelay.bodyTimeout` is
  `TeamsRelay.budget`, and `record` is given what is left of it:
  `record(body, within)`, which the relay passes to `recordEvent`'s
  `timeout`. It used to be 10 seconds for the body plus 10 for the record.
- is_effects ^0.14.3, so the relay and `teams-reply-drawing` build at the
  same versions as the is_flight_rules 0.6.0 window. Its
  `decodeAddressPrefix` refuses a `--reply-endpoint` with keys other than
  `origin` and `pathPrefix`.

## 0.0.7

- The way out is a drawing: translators bring things in, drawings take
  things out. `teams-reply-translator` is `teams-reply-drawing` (`dart
  compile exe bin/teams_reply_drawing.dart`); `teamsTextActivities` is
  `drawTeamsReply`, the cards alone, pure; `translateTeamsReply` is
  `postTeamsReplyDrawing`, the drawing addressed and signed as the
  requests that would post it. Arguments, output and exit codes are
  unchanged. `TeamsEventTranslator` stays a translator.
- The "Close trajectory" message action is gone: from the app package's
  manifest (`tool/app_package.dart`, which now has a `composeExtensions`
  section only with `--settings-action`), and `closeTrajectoryCommandId`
  and `closeTrajectoryConfirmParameter` with it. It opened on any message
  and so could name no trajectory; a trajectory is closed from the menu on
  its replies' cards. A submission from a package that still has it is
  `NothingToAdmit`, as every message action's is.

## 0.0.6

- `teams-message` is `teams-reply-translator` (`dart compile exe
  bin/teams_reply_translator.dart`), and `teamsMessageRequests` is
  `translateTeamsReply`: it translates a reply into Teams' terms and
  prints the requests, which the loop proposes to the airlock; it sends
  and proposes nothing itself. Arguments, output and exit codes are
  unchanged.

## 0.0.5

- is_docking_station_api 0.4.0, where a module's "reading" is its
  translator: `TeamsReading` is `TeamsEventTranslator`, implementing
  `TranslatesRelayedEvents`, and `TeamsReadingState` is
  `TeamsEventTranslatorState`. Each step gives a `TranslatedEvent`; the
  cases are unchanged.
- Every translated event names its `replyEndpoint`: the conversation at
  the service URL Teams sent, which the gate holds to the token's
  `serviceurl` claim, from `teamsReplyEndpoint`. is_effects ^0.14.2, whose
  `AddressPrefix` is is_web_address_vocabulary's.
- The relay records each event as a `teams-event` entry, `{"at", "bytes"}`,
  written by the docking station contract's `encodeRelayedEvent`, so only
  the relay's user can write one. `recordEvent` takes a
  `RelayedEventSource`, and `teamsEventSource` is the relay's and the
  translator's.
- `TeamsTranslator`, `TeamsReceiver`, `StandInTrajectory`, `TeamsAuthors`
  and `TeamsConversation` are gone: the way in from before the docking
  station, which no program ran. `teamsSaid`, which the translator uses
  for every message, is kept, in `teams_said.dart`.
- Every reply's last message carries "Close trajectory" in its card's
  menu (`Action.Execute`, verb `close`, `mode: secondary`), under the
  footer, its data naming the trajectory the reply is in
  (`{"trajectory": "<hex>"}`), so a press on an old reply closes that
  reply's trajectory. `teams-message` takes `--trajectory`, a
  `TrajectoryId` in hex, on every reply, and the translator reads it back
  into `PersonAskedToCloseTrajectory.trajectory` (`TeamsCardAction`'s
  `trajectory`). A Close naming none is `NothingToAdmit`.
  `teamsTrajectoryOpenCard` is gone: no separate card says a trajectory
  opened.
- The "Close trajectory" message action is `NothingToAdmit`: it opens on
  any message, so it can name no trajectory.
- The relay reads its logbook socket from `LOGBOOK_SOCKET` only; the
  `JOURNAL_SOCKET` fallback is gone, as infra's unit now sets the new name.

## 0.0.4

- `teams-message`, a program (`dart compile exe bin/teams_message.dart`):
  a reply's text on stdin; the conversation's reply endpoint as the logbook
  recorded it (`--reply-endpoint`, is_effects' `AddressPrefix` JSON,
  `{"origin", "pathPrefix"}`) and `--sign-in` as arguments; on stdout, the
  Teams requests that post it, as one JSON array of is_effects'
  `encodeProposedRequest`. Optional `--turn`, `--context-tokens` and
  `--context-window` make the footer (`turn 3 · context 152k of 200k
  (76%)`). A reply goes out as at most 10 messages; past that the last
  says it was cut off. It reaches no network.
- `teamsReplyEndpoint(serviceUrl, conversation)`, an `AddressPrefix` made
  of `teamsConversationOrigin` and `teamsConversationPathPrefix` (now a
  `PathPrefix`); `teamsPostToEndpoint` builds a request from a recorded
  one.
- is_effects ^0.14.0. `TeamsRequestsAnsweringEvents`, `teamsReplyRequests`
  and `teamsTrajectoryOpenedRequests` are gone with the interface they
  implemented: a reply is built by `teams-message` from the recorded
  endpoint, never from the relayed event. Every request built here is a
  `ProposedRequest` (the airlock alone makes a `GrantedRequest`), and
  `teams-message` prints `encodeProposedRequest`.
- `is_docking_station_api` ^0.3.0, the vocabulary's new name (it depends on
  neither logbook package, and reads an operator's trajectory close). The
  tests take `ObjectId` from `is_content_id`, so `is_logbook_client` is no
  longer a dependency at all.

## 0.0.3

- "The record" is "the logbook" throughout: prose, doc comments, the
  relay's 500 text (`refused by the logbook: <why>`), the live test (now
  `logbook_live_test.dart`, run with `LOGBOOK_LIVE*`), and the relay's
  socket variable. The verb "record" (recordEvent, Recorded, RecordRefused,
  ...) is unchanged.
- The relay reads its logbook socket from `LOGBOOK_SOCKET`, and from its
  older name `JOURNAL_SOCKET` when that is unset.

## 0.0.2

- The readings come from `is_admission_vocabulary` 0.1.0, not
  `is_docking_station`: the same types and wire, in a package that holds
  no service.
- `teamsConversationPathPrefix(serviceUrl, conversation)`: the path every
  request to a conversation starts with, `<region>/v3/conversations/<id>/`,
  with the id percent-encoded and escapes in upper case. The requests are
  built with it, and so is any rule granting a conversation's path, so the
  two can't spell the id differently.

## 0.0.1

- Every reading names the bot it was sent to, as `addressedTo`.
- A "Close trajectory" message action, read as
  `PersonAskedToCloseTrajectory`.
- The requests answering events: replies as Adaptive Cards with a context
  footer, split to fit, and the trajectory-open card.
- One relay serves a pool of bots.
