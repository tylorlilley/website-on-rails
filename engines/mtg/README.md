# MTG drafts

Everything for the draft tool, the standings and their database tables. The rest of the site only
loads it, with one line in `config/application.rb`.

| Page | Address |
| --- | --- |
| Draft tool | `/mtg/event` |
| Standings | `/mtg/standings` |
| One event | `/mtg/standings/5.0.3` |
| One player | `/mtg/standings/players/pat-smith` |
| Import a CSV | `/mtg/import` |

"Events" in the site's menu goes to the draft tool. Every page is drawn inside `app/views/mtg/_page.html.haml`
and styled by `app/assets/stylesheets/mtg.scss`.

## Signing in

Every page asks for one of two passwords, which are only kept in the server's environment variables:

- `MTG_DRAFT_VIEWER` shows the pages.
- `MTG_DRAFT_ADMIN` also runs, saves and imports events.

There are no user accounts. The device gets an encrypted cookie that says which of the two it gave, and
stays signed in for 30 days. Changing a password signs out every device that used it. When one isn't
set, nobody can sign in with it. See `app/controllers/mtg/application_controller.rb`.

## The event being played

The admin starts an event in the draft tool. While it runs, the tool's address shows it to every viewer,
who can't change anything, and their pages ask for news every 5 seconds. The server answers from its memory
unless something changed, so that open pages don't keep the database awake. There can only be one at a time,
in `mtg_live_events`. In its last round, Finish Event saves it to the standings, which ends it and
sends everyone to its page. Discard Event ends it without saving. Files can't be
imported until then, so nothing else can take its number.

A saved event has when it started and finished, and when each of its rounds started. A round starts when
its timer is started from the beginning, or when its pairings were made if the timer wasn't used. These
are in `started_at` and `finished_at`, and aren't shown anywhere. Imported events don't have them.

An event has 2 to 8 different players, or 3 to 8 in multiplayer. It can have as many rounds as it takes
for everyone to play everyone else once: one less than the number of players, or the same number when it
is odd, because then everyone also has a bye. Ticking Full Swiss in the form for a 1v1 event picks that
number and locks it, and is saved with the event. Each 1v1 round is paired so that the rounds after it
don't need a rematch either, unless someone drops.

Every change is submitted with a button, and a flash message says whether it was saved. Nothing is kept on
the device or sent again later. If another device changed the event first, the change is refused and the
page shows the latest version.

The round timer counts down from the event's minutes. At the end it sounds an alarm for 8 seconds and
then counts up. With 0 minutes it only counts up. It stops after counting up for 8 hours. Browsers allow
sound only after a tap on the page, so viewers have to turn the alarm on.

## Drops

A player ticked as dropped isn't paired again. If they played that round, their score counts. If
the score is left blank, the match isn't recorded, and an opponent who stays gets a bye. The event
ends early when fewer than 2 players are left.

## A player's totals

Everything in the box on a player's page is for the events that the filters include. Total W-L-D adds up
the W-L-D of those events' standings, where a bye is a win. Match Win % and Game Win % leave byes out.

Total Opponent Match Win % and Total Opponent Game Win % are worked out like an event's. Each opponent's
match points in all of the included events are divided by the most they could have had, which is 3 for
every match. A bye counts as a 2-0 win, and less than 33% counts as 33%. The total is the average of that,
with each opponent once, however often they met. Game points work the same way.

A star means that estimates from old drafts with missing records were used for that total. The records and
game points that a group's old drafts add up to are exact, so those estimates only count when the filters
leave some of the group's drafts out. See `app/helpers/mtg/players_helper.rb`.

## Tables

All start with `mtg_`.

- `mtg_events` has many `mtg_event_sets`, `mtg_decks` and `mtg_rounds`.
- `mtg_sets` has many `mtg_event_sets`.
- `mtg_players` has many `mtg_decks`.
- `mtg_rounds` has many `mtg_matches`.
- `mtg_matches` and `mtg_decks` each have many `mtg_match_decks`, which hold the deck's result.

Everyone in an event has one deck, even when its colors weren't recorded. The deck also has their
place and points, so an event's decks are its standings. Its `bye` and `dropped` columns say
whether it had a bye and whether its player left early. The rounds show when.

Old drafts with missing records have `estimated` columns. In `mtg_decks` it lists which parts of
that standing are estimates, such as "Place, GP". In `mtg_rounds` it is "matches" when who played
whom is an estimate, and "scores" when some game scores are. Everything without a mark is
certain, except which round each match of 5.0.4 was in. That is a best guess and isn't marked, because
it changes nothing else.

In `mtg_events`, `group` is the middle part of an event's number, for drafts of a season that belong
together, and 0 when not used. SQL has a word `group` too, so queries need `"group"` in double quotes.
`first_pairing` and `final_pairing` say how the first and last rounds were paired, `actual_packs`
whether booster packs were opened instead of using a cube, and `round_minutes` how long a round could
take, with 0 for no limit. These and `location` are empty when they weren't recorded. `full_swiss` says
whether it was a Full Swiss event. An event's page shows everything that the form for a new event asks
for, and whether any of its rounds are estimates. The form starts with the location of the latest event
that has one, and with the group of the season's latest event.

A saved event can't be changed on the site. To correct one, delete its row in `mtg_events`, which
also deletes its decks, rounds and matches, and save or import it again.

## Tests

`bin/rails test` runs these with the rest of the site's tests. The pairing and scoring tests need
Node.
