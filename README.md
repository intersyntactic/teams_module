# is_teams_module

The Teams module for intersyntactic. It lets a Microsoft Teams chat take part
in a mission: what a mission shows a person arrives as a message or a card,
and what they say and press there comes back as nodes on its trajectory. The
modules on that trajectory never learn Teams exists; a module that wants a person's review
or approval plugs into this one rather than speaking Teams itself.

## Shape

```
Teams ──POST (Bot Framework JWT)──▶ Teams relay ──event, with content────▶ receiver
                                     │  checks the token against            │  writes nodes,
                                     │  Microsoft's public keys; records    │  feeds the mission
                                     │  a projection, then responds; a card ▼
                                     │  action gets "Got it"         Bot Connector REST
                                     │                               (posts and edits cards)
```

Four things about it are forced by Teams:

- **The relay holds no secret.** Microsoft signs with a private key and the
  relay checks against the published public keys, so all it needs is the
  bot's app id.
- **An event carries the message and what was submitted.** A card
  submission exists nowhere but the request that delivers it, and the bot
  can't read a chat back, so there is nothing to fetch later.
- **An activity can carry a credential** in fields the module never reads:
  a person's access token in a sign-in invoke or on a card press, a
  pre-authorised download link on a file. So the relay records a closed
  projection of each activity, `TeamsEvent`, never its body: only the
  fields the module reads, each typed, with no open subtree. An activity
  of a kind `TeamsEvent` has no case for is refused with a 403, recorded
  nowhere. Words a person types are kept, on purpose.
- **Repeats are ordinary traffic.** Teams re-sends anything it gets no
  response to within 15 seconds. The relay records every authentic copy
  and responds 200 only to a copy it recorded, inside 12 seconds; the
  projection keeps the activity's id, so the docking station decides each
  event once, by the reading's key. The serving and recording are
  is_relay's projecting `RelayServer`; the Teams check is
  `TeamsDeliveryCheck`.

v1 mirrors what is addressed to the bot: card actions, form submissions and
@-mentions, which in a one-to-one chat is every message. It asks for no Graph
permissions, so an organisation's IT has one thing to do: upload the app.

## What Teams sends, and how it is read

The docking station gives this module's reading every event the relay recorded,
in the logbook's order, and the reading says what each one is: something
said, a conversation joined, or nothing to admit. These are the facts about
Teams that reading rests on. Each says whether it was **measured** (seen in
bytes Teams really sent, with where) or is **unmeasured** (from Microsoft's
documentation or inference only).

**Conversations and threads.**

- A one-to-one chat's conversation id is `a:…`. Measured, in Hart's tenant.
  A group chat's is `19:…@thread.v2` by Microsoft's documentation; none is
  in the logbook, so unmeasured here.
- In a channel, every message names its *thread*, not the channel:
  `conversation.id` is `<channel id>;messageid=<the thread's first post>`.
  A new post's thread is itself: its id and the `messageid` are the same.
  A reply carries its thread's first post's id. `channelData.replyChain.id`
  repeats that id, and `channelData.channel.id` is the channel. Measured on
  15 Nov in the "AI Forensic Agents" team, Hart's tenant, for a new post and
  a reply.
- So each thread is a conversation of its own, and an answer sent back to
  its id lands in the thread. The reading names the channel as the
  conversation the thread sits within.
- A reply in a channel has `replyToId` null and no `quotedReply` entity:
  the thread is the reply. Measured, 15 Nov. In a chat, a Reply is
  different: `replyToId` is null too, but a `quotedReply` entity names the
  message quoted, and the text starts with `<quoted messageId=…/>`.
  Measured in a one-to-one chat on 14 Nov. A Reply in a group chat is
  unmeasured.
- A Teams message id is the millisecond it was posted (`1794736789259` is
  09:59:49.259 UTC on 15 Nov), unique only within its conversation. So a
  message is named by both: `<conversation>|<message id>`. Measured.
- A team's first channel has the team's own id. It is created as General,
  but its owner can rename it, so the name is no guide: in the "AI
  Forensic Agents" team it is called Intelligent Reports, and a post there
  arrived with `channelData.channel.id`, `channelData.teamsChannelId` and
  `channelData.team.id` all the team's id. Measured, 15 Nov. Every channel
  message measured so far was in a team's first channel. A post in any
  other channel is unmeasured: it should arrive with that channel's id in
  `channelData.channel.id` and the team's in `channelData.team.id`.

**Joins.**

- Adding the bot to a team is one join that Teams sends as two activities
  at the same moment: a `conversationUpdate` (`channelData.eventType`
  `teamMemberAdded`, with the bot in `membersAdded`) and an
  `installationUpdate` with `action` `add`. Both arrive in the team's
  first channel, the conversation whose id is the team's. The channel the
  installer picked is in `channelData.settings.selectedChannel`; both
  times it was the first channel too, so whether the join follows a
  different pick is unmeasured. The reading takes the
  `conversationUpdate` as the join and the `installationUpdate` as nothing,
  so one join is read once. Measured on 15 Nov, for two teams in Hart's
  tenant.
- The two activities of a join can arrive in either order, under a
  millisecond apart for a team (215 ms in the one-to-one join seen): the
  `conversationUpdate` came first for one team and
  the `installationUpdate` first for the other. The reading doesn't depend
  on the order. Measured in the logbook, 15 Nov; for a one-to-one chat the
  one join seen had the `conversationUpdate` first, so whether that order
  holds there is unmeasured.
- Installing the bot in a one-to-one chat sends the same pair, and its
  `membersAdded` names both the person and the bot. Measured, 15 Nov.
- Taking the bot out sends an `installationUpdate` with `action` `remove`.
  Measured in a one-to-one chat, 15 Nov.
- The join's `from` is whoever added the bot. Measured.

**Who someone is.**

- Teams names a person to the bot by a channel id, `29:…`, which means
  nothing outside this bot, and by their Entra object id
  (`from.aadObjectId`), which is who they are across Microsoft 365. Someone
  is attributed as `teams:<tenant>/<Entra object id>`. A person Teams gives
  no Entra object id for is no one, so their message is not admitted.
  Measured: every person's message so far carried one.
- A bot is `28:<app id>` with no Entra object id, and is attributed as
  `teams:<tenant>/bot:<app id>`. To a mission, another bot is a user like
  anyone else. Measured for this bot in `membersAdded`, 15 Nov. A message
  *from* another bot is unmeasured.
- A quote names its author only by channel id and display name, never an
  Entra object id. So the author is named from earlier events: if that
  person has sent something the logbook holds, the quote is attributed to
  them; otherwise it carries the display name Teams showed. Nothing is
  asked of Teams to find out. Measured shape, 14 Nov.

**What arrives at all.**

- The app's manifest asks for no resource-specific permissions (it has no
  `authorization` block). Without them, Teams delivers only messages that
  @mention the bot in a group chat or a channel; in a one-to-one chat every
  message arrives. Mention-only is from Microsoft's documentation: every
  group or channel message in the logbook mentions the bot, but no
  unmentioned post has been sent since the bot joined, so its absence is
  unmeasured.
- To be offered in a team at all, the manifest's bot must list the `team`
  scope. Measured on 15 Nov: without it, Teams showed only About, Share and
  Uninstall, and the admin centre's Add to team was greyed out.

**Edits and deletes.** An edit is a `messageUpdate` reusing the message's
id (`channelData.eventType` `editMessage`); a delete is a `messageDelete`
(`softDeleteMessage`). Both shapes are from hand-written test bodies, so
unmeasured. So is the docking station's key planned for them,
`<type>:<id>@<timestamp>`, which rests on a redelivery keeping its
timestamp and a second edit getting a new one. A restored message
arriving as a `messageUpdate` with `undeleteMessage` is unmeasured too.
They are read as nothing to admit until there is a shape for what a
message became.

**Card presses (`ShownMessageJudged`).**

- A press is an `invoke` named `adaptiveCard/action`. It names its card
  only by the card's activity id, in `replyToId`, and says which button by
  `value.action.verb`. Measured through the gate on 10 Nov, and in a group
  chat on 13 Nov in Hart's tenant, where the echo bot edited the pressed
  card by that id. No press is in the logbook yet: it
  began on 15 Nov.
- The card's own `value.action.data` comes back from the Teams client,
  which can be made to send anything, so it is never read as which node a
  card shows. That is known only to whatever sent the card.
- A card's activity id comes back in the Bot Connector's response to
  sending it. Editing a card needs it, so that much is measured. Whether
  the logbook of a send keeps it, which a press needs in order to be traced
  to its node, is being decided with the airlock.
- Teams wants an invoke answered within about 15 seconds, and sends it
  again if not. The relay answers at once with a fixed message, before
  anything is admitted, and an edit to the card can follow later. While
  the press is handled, Teams greys the card out. Measured, 10 Nov.
- A press in a channel, and a card with inputs (a typed correction), are
  unmeasured.

## Status

The way in is here: the relay (`bin/teams_relay.dart`, on is_relay's
`RelayServer`) serves `POST /api/messages`, fetches Microsoft's keys and
refreshes them behind requests (`lib/src/key_source.dart`), passes each
delivery through the gate (`lib/src/teams_gate.dart`), and records the
`TeamsEvent` projection it makes (`lib/src/teams_event.dart`). The docking
station reads each recorded projection back through `TeamsEventTranslator`
(`lib/src/teams_event_translator.dart`). The way out
is described, never sent: `lib/src/teams_requests.dart` turns a post, a
reply or an edit into a request the airlock decides and the web driver signs
and sends. The module holds no bot secret. Still to come: cards drawn from a
shape's fields.

## Installing the bot in a tenant

```
dart run tool/app_package.dart --version 0.0.1 --settings-action "<app id>=CAM"   # build/cam.zip
dart run tool/app_package.dart "<id 1>=researcher1" "<id 2>=reviewer1"           # one zip per bot
```

`--settings-action` adds "Call settings" to a message's "..." menu. Its
dialog is the Adaptive Card the relay reads from `TEAMS_SETTINGS_DIALOG`.

Set the bot's endpoint to the relay's address plus `/api/messages`, upload
the zip in the tenant's Teams, and message the bot. To replace a
package already uploaded, build it with a higher version: Teams refuses one
that isn't.

The icon is a trajectory drawn as a transit map: the trajectory in gold from
its root to its tip, two new trajectories launched from its nodes, and every node
a station coloured by who wrote it, people and agents alike.

## Running the relay

```
TEAMS_APP_IDS=<the bots' app ids, comma-separated> TEAMS_TENANT_ALLOWLIST=<tenant ids, comma-separated> \
LOGBOOK_SOCKET=<the logbook's writer's Unix socket> \
  dart run bin/teams_relay.dart
```

It listens on `127.0.0.1:8087` for a TLS proxy in front. The bot's messaging
endpoint is `https://<host>/api/messages`. Every accepted activity's
projection, never its body, is recorded with the logbook's one writer, as a
`teams-event` entry, before
Teams gets its response. The kind names the source, so the writer's sender
table, which lets only the relay's user send `teams-event`, vouches that
every such entry came through the gate. The relay keeps
nothing of its own, so it builds and runs compiled as well as from
source.
For the arm64 box:

```
mkdir -p build
dart compile exe bin/teams_relay.dart --target-os linux --target-arch arm64 \
  -o build/teams_relay-linux-arm64
```

## What the Teams relay vouches for, and the risk it carries

is_relay leaves eight things to each source
([DESIGN.md, "What a source must supply"](https://github.com/intersyntactic/relay/blob/main/DESIGN.md#what-a-source-must-supply)).
This is how the Teams relay answers each one.

### The accepted risk: approvals rest on the token staying private

The Bot Framework token proves who sent a delivery: the Bot Connector,
for this bot, on this service URL. It says nothing about the body. With a
captured token, every field of the activity is the holder's to write,
`from` included. Two of those fields act as identities downstream.
`ShownMessageJudged.from` becomes a `NodeApproval` or `NodeCorrection` in
agent_loop, and `MessageChanged.from` drives withdrawal. So whoever holds a
captured token can approve, correct or withdraw in anyone's name.

Nick accepted this on 2026-11-24. The owners are teams_module and
agent_loop. It is accepted because a capture needs the box itself (the TLS
proxy, its logs, or the loopback hop from the proxy to the relay), and
because the token expires. The alternative, stopping a sender-only source
from emitting approvals at all, would end approvals from Teams.

### The eight points

1. **The check.** `TeamsDeliveryCheck` is a `ChecksAndProjectsDeliveries`:
   the activity body can carry credentials this module never reads (a
   sign-in token, a pre-authorised download link), so the relay records a
   closed projection, the `TeamsEvent`, and never the body. The projection
   keeps the activity's id and conversation, which the `EventKey` is built
   from, and carries `teamsProjectionVersion`. It is built from the activity
   alone, with no clock in it. An activity of a kind the module has no case
   for is refused unrecorded.
2. **The budget.** 12 seconds. Teams expects an answer within 15, which
   leaves 3 for the write and the answer.
3. **The body cap and the write rate.** The write rate is bounded at 600 a
   minute with bursts of 60. The body cap is is_relay's default of 1 MiB:
   `bin/teams_relay.dart` doesn't set `maxBodyBytes`, though a Teams
   activity is far smaller. That is a gap still to close.
4. **A delivery that gets a 5xx.** Teams resends anything it gets no
   answer to within 15 seconds, and a 5xx is expected to be resent the
   same way. That resend behaviour is what the code relies on; it has not
   been measured here. There is no sweep: Teams offers no way to ask for a
   delivery again, and a one-to-one chat can't be read back without
   permission over every chat in the tenant. A delivery Teams gives up on
   is lost.
5. **What the signature covers.** The sender only: the token's signature,
   issuer, audience (exactly one configured bot), expiry and not-before
   (with 5 minutes of clock skew), and its `serviceurl` claim, which must
   match the activity's. It covers no part of the body, so the body is the
   token holder's (the accepted risk above). The token has a time, so a
   captured token stops working when it expires; within that time, it can
   send any body.
6. **What decides what is recorded.** The check reads one header,
   `Authorization`, and only to decide authenticity. Everything recorded
   comes from the body, and the body is not covered at all. That is what the
   accepted risk above records, not a gap in the check. The tenant allowlist
   and the `msteams` channel check read the body, and refuse; they don't
   choose a label.
7. **Redelivery.** The `EventKey` is built from Teams' own activity id
   (`message:<id>`, `conversationUpdate:<id>`, `invoke:<id>`), so a resend
   of the same activity is decided once, even if its bytes differ.
8. **Configuration that fails closed.** With `TEAMS_APP_IDS`,
   `TEAMS_TENANT_ALLOWLIST` or `LOGBOOK_SOCKET` missing or malformed, the
   relay refuses to start (exit 78) rather than starting and refusing
   everything; an empty tenant list can't mean "every tenant". Microsoft's
   signing keys are fetched once at boot and then refreshed every 12 hours
   in the background, read from memory, so no request waits on a fetch.
   Until the first set arrives, every delivery is answered 503 at the door,
   and a failed refresh keeps the last set. A token signed by a key
   Microsoft published since the last fetch is refused 401 rather than
   503, so Teams doesn't resend it: also a gap still to close.

## Running the tests

```
dart pub get
dart test
```
