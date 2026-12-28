/* ===== Pairing, standings and export (no page access in this file, so that it can be tested) =====

   A match is { players, result }. `players` has 2 player numbers in a 1v1 match, 3 to 5 in a
   multiplayer match, and 1 for a bye. `result` is null until it is entered, then
   { wins, ties }, with each player's count in the same order as `players`. `dropped` lists
   the players who left the event in that round. */

const BYE_RESULT = { wins: [2], ties: [0] };
const newMatch = players => ({ players, result: players.length === 1 ? BYE_RESULT : null });

const sum = numbers => numbers.reduce((total, number) => total + number, 0);
const randomFrom = list => list[Math.floor(Math.random() * list.length)];

function shuffleArr(list) {
  const shuffled = list.slice();
  for (let i = shuffled.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [shuffled[i], shuffled[j]] = [shuffled[j], shuffled[i]];
  }
  return shuffled;
}

/* ----- a new event ----- */
/* The event number is season.group.game. Events started before the group was an option don't have one. */
const numberOf = ev => `${ev.season}.${ev.group || 0}.${ev.game}`;

/* The first game number after the ones already used in a season's group. `taken` has every
   saved event number. */
function nextGame(season, group, taken) {
  const games = taken.map(number => number.split(".").map(Number)).filter(([s, g]) => s === season && g === group);
  return Math.max(0, ...games.map(([, , game]) => game)) + 1;
}

/* The most rounds that this many players can have, which is when everyone has played everyone else
   once. With an odd number, everyone also has one bye. */
const maxRounds = count => count < 2 ? 0 : count % 2 ? count : count - 1;

/* What is wrong with the names for a new event, if anything. There is one for each player. */
const FULL_NAME = /^\S+( \S+)+$/;
function namesProblem(names) {
  const blank = names.indexOf(""), partial = names.find(name => !FULL_NAME.test(name));
  const lower = names.map(name => name.toLowerCase()), twice = names.find((_, i) => lower.indexOf(lower[i]) < i);
  if (names.length < 2) return "An event needs at least 2 players.";
  if (blank >= 0) return `Enter a name for player ${blank + 1}.`;
  if (partial) return `Enter a first and last name for ${partial}.`;
  if (twice) return `${twice} is entered twice. Each player can only be in the event once.`;
  return "";
}

/* ----- round 1 ----- */
/* How many players sit at each table. Multiplayer uses tables of 4, with tables of 3
   instead of byes when the players don't divide evenly. 5 players share one table, and so
   do 2, who can be the only ones left after others drop. */
function tableSizes(count, multiplayer) {
  if (!multiplayer) return Array(Math.floor(count / 2)).fill(2);
  if (count === 5 || count === 2) return [count];
  const tables = Math.ceil(count / 4), threes = tables * 4 - count;
  return [...Array(tables - threes).fill(4), ...Array(threes).fill(3)];
}

/* By seat order or completely at random, which is the same with the players in any order. */
const isRandomFirst = ev => ev.firstMode === "random"; // events started before it was an option went by seat order
function buildRound1For(ev) {
  const circle = isRandomFirst(ev) ? shuffleArr(ev.seats) : ev.seats;
  return { num: 1, matches: ev.multiplayer ? dealtOut(circle) : acrossTable(circle), locked: false, warns: [] };
}

/* Seats are dealt out to the tables in turn, which separates neighbors. */
function dealtOut(circle) {
  const tables = tableSizes(circle.length, true);
  return tables.map((_, table) => newMatch(circle.filter((_, seat) => seat % tables.length === table)));
}

/* Players face each other across the draft table (seat 1 vs 5, 2 vs 6, ... with 8 players), and with
   an odd count a random player gets the bye. */
function acrossTable(circle) {
  const bye = circle.length % 2 ? [randomFrom(circle)] : [];
  const others = circle.filter(i => !bye.includes(i)), half = others.length / 2;
  const pairs = others.slice(0, half).map((i, k) => [i, others[k + half]]);
  return [...pairs, ...(bye.length ? [bye] : [])].map(players => newMatch(players));
}

/* ----- drops ----- */
const dropsIn = m => m.dropped || [];
const staying = m => m.players.filter(i => !dropsIn(m).includes(i));

/* Everyone who hasn't dropped. */
function stillIn(ev) {
  const gone = ev.roundsData.flatMap(rd => rd.matches).flatMap(dropsIn);
  return ev.players.map((_, i) => i).filter(i => !gone.includes(i));
}

/* A match has its result, or doesn't need one: the score is blank, and drops leave at most
   one of its players. */
const isSettled = (m, multiplayer) => !!m.result ||
  (staying(m).length < 2 && entryOf(m, multiplayer).every(score => Number(score) === 0));

/* What a settled match counts as. One that wasn't played because of a drop isn't recorded,
   but a player left without an opponent gets a bye. */
function countedAs(m) {
  if (m.result) return [m];
  return staying(m).length === 1 ? [newMatch(staying(m))] : [];
}
const lockedMatches = ev => ev.roundsData.filter(rd => rd.locked).flatMap(rd => rd.matches).flatMap(countedAs);

/* An event ends after its last round, or as soon as fewer than 2 players are left. */
const isLastRound = (ev, num) => num === ev.rounds || stillIn(ev).length < 2;
const isFinished = ev => ev.roundsData.length > 0 && ev.roundsData.every(rd => rd.locked) && isLastRound(ev, ev.roundsData.length);

/* ----- results ----- */
/* What is typed in a match's fields, as text. 1v1 has [wins A, wins B, ties]. Multiplayer has
   everyone's wins, then everyone's ties. */
function entryOf(m, multiplayer) {
  if (m.entry) return m.entry;
  if (!m.result) return Array(multiplayer ? m.players.length * 2 : 3).fill("");
  const { wins, ties } = m.result;
  return (multiplayer ? [...wins, ...ties] : [wins[0], wins[1] || 0, ties[0]]).map(String);
}

/* Turns typed fields into { result }, or { msg } when they aren't a full result yet. At least
   one game must be recorded, and there is no limit on the number of games. 1v1 needs both
   win fields. Everything else can be left blank for 0. */
function readEntry(entry, multiplayer) {
  const typed = entry.map(score => score.trim()), scores = typed.map(Number), half = scores.length / 2;
  if (typed.some(score => score && !/^\d+$/.test(score))) return { msg: "Use whole numbers" };
  if (multiplayer ? !typed.some(Boolean) : !typed[0] || !typed[1]) return { msg: "" };
  const result = multiplayer ? { wins: scores.slice(0, half), ties: scores.slice(half) } :
    { wins: scores.slice(0, 2), ties: [scores[2], scores[2]] };
  if (gamesIn(result) === 0) return { msg: "Enter at least 1 game" };
  const most = Math.max(...result.ties);
  if (most && result.ties.filter(ties => ties === most).length === 1) return { msg: "A tie needs 2 or more players" };
  return { result };
}

/* A game has one winner or is tied, so this is every win plus the tied games. */
const gamesIn = result => sum(result.wins) + Math.max(...result.ties);

/* Each player's result. Whoever won the most games wins the match. If that is shared, or
   every game was tied, the match is a draw for those players. Everyone else loses. */
function outcomesOf(m) {
  if (m.players.length === 1) return ["Bye"];
  const { wins, ties } = m.result, scores = wins.some(Boolean) ? wins : ties;
  const leads = scores.map(score => score === Math.max(...scores)), shared = leads.filter(Boolean).length > 1;
  return leads.map(lead => !lead ? "Loss" : shared ? "Draw" : "Win");
}

/* ----- standings ----- */
/* What each outcome counts as in a player's record, and its match points. */
const COUNTS_AS = { Win: ["wins", 3], Bye: ["wins", 3], Draw: ["draws", 1], Loss: ["losses", 0] };

/* MTR Appendix C: 3 match points for a win and 1 for a draw, in multiplayer too. A bye is a
   2-0 win for the player who has it, and is skipped when averaging that player's opponents.
   Percentages have a 0.33 minimum. */
function standingsOf(ev) {
  const standings = ev.players.map((_, idx) => ({ idx, mp: 0, wins: 0, losses: 0, draws: 0, gp: 0, games: 0, rp: 0, opp: [] }));
  lockedMatches(ev).forEach(m => {
    const outcomes = outcomesOf(m);
    m.players.forEach((i, k) => {
      const s = standings[i], [record, points] = COUNTS_AS[outcomes[k]];
      s[record]++;
      s.mp += points;
      s.gp += m.result.wins[k] * 3 + m.result.ties[k];
      s.games += gamesIn(m.result);
      s.rp++;
      s.opp.push(...m.players.filter(other => other !== i));
    });
  });

  const percent = (points, played) => played ? Math.max(points / (3 * played), 0.33) : 0.33;
  const average = percents => percents.length ? sum(percents) / percents.length : 0.33;
  standings.forEach(s => {
    s.mw = percent(s.mp, s.rp);
    s.gw = percent(s.gp, s.games);
  });
  standings.forEach(s => {
    s.omw = average(s.opp.map(i => standings[i].mw));
    s.ogw = average(s.opp.map(i => standings[i].gw));
  });
  return standings;
}

/* The higher one comes first, by the first of these that isn't the same. */
const compareStanding = (a, b) => ["mp", "omw", "gw", "ogw"].map(part => b[part] - a[part]).find(difference => Math.abs(difference) > 1e-9) || 0;

/* Standings in order, with a shared place for players tied on everything. */
function rankedOf(ev) {
  const ranked = standingsOf(ev).sort(compareStanding);
  ranked.forEach((s, i) => {
    s.place = i > 0 && compareStanding(ranked[i - 1], s) === 0 ? ranked[i - 1].place : i + 1;
  });
  return ranked;
}

/* ----- rounds 2 and later ----- */
const pairKey = (x, y) => `${Math.min(x, y)}-${Math.max(x, y)}`;
const pairsIn = players => players.flatMap((x, i) => players.slice(i + 1).map(y => [x, y]));

/* How many times each pair has played, and how many byes each player has had. */
function historyOf(ev) {
  const played = {}, byes = ev.players.map(() => 0);
  lockedMatches(ev).forEach(({ players }) => {
    if (players.length === 1) byes[players[0]]++;
    pairsIn(players).map(([x, y]) => pairKey(x, y)).forEach(pair => { played[pair] = (played[pair] || 0) + 1; });
  });
  return { played, byes };
}

/* Every way to pick `count` from a list. */
const choose = (list, count) => count === 0 ? [[]] :
  list.flatMap((x, i) => choose(list.slice(i + 1), count - 1).map(rest => [x, ...rest]));

/* Every way to split `list` into tables of these sizes (at most 105 for 8 players). With
   `list` in standings order, the first one keeps players in that order. */
function allTables(list, sizes) {
  if (!list.length) return [[]];
  const [first, ...rest] = list;
  return [...new Set(sizes)].flatMap(size => {
    const left = sizes.slice();
    left.splice(left.indexOf(size), 1);
    return choose(rest, size - 1).flatMap(others =>
      allTables(rest.filter(i => !others.includes(i)), left).map(tables => [[first, ...others], ...tables]));
  });
}

/* Tells whether a 1v1 event can still play this many rounds without a rematch or a second bye, once
   the players in `order` have played `matches`. A bye counts as playing nobody, and each pair
   of players is one bit of a number, so that this is quick. */
function lookAhead(ev, order) {
  const { played, byes } = historyOf(ev), nobody = ev.players.length;
  const list = order.length % 2 ? [...order, nobody] : order, pairs = pairsIn(list);
  const bits = new Map(pairs.map(([x, y], i) => [pairKey(x, y), 1 << i]));
  const bitsOf = matches => matches.reduce((all, [x, y = nobody]) => all | bits.get(pairKey(x, y)), 0);
  const before = bitsOf(pairs.filter(([x, y]) => y === nobody ? byes[x] : played[pairKey(x, y)]));
  const choices = allTables(list, Array(list.length / 2).fill(2)).map(bitsOf);
  const canPlay = (left, rounds) => rounds === 0 || (left.length >= rounds &&
    left.some((choice, i) => canPlay(left.slice(i + 1).filter(other => !(other & choice)), rounds - 1)));
  return (matches, rounds) => canPlay(choices.filter(choice => !(choice & (before | bitsOf(matches)))), rounds);
}

/* Checks every possible pairing of everyone who hasn't dropped, and picks the best. See `costOf`.
   The final round can go by standings order. Otherwise it is random among equals. */
function generateRoundFor(ev, num) {
  const { played, byes } = historyOf(ev), standings = standingsOf(ev), here = stillIn(ev), name = i => ev.players[i].name;
  const power = num === ev.rounds && ev.finalMode === "power";
  const order = shuffleArr(standings.filter(s => here.includes(s.idx))).sort(power ? compareStanding : (a, b) => b.mp - a.mp).map(s => s.idx);
  const canGoOn = ev.multiplayer ? () => true : lookAhead(ev, order);
  const playedIn = tables => sum(tables.flatMap(pairsIn).map(([x, y]) => played[pairKey(x, y)] || 0));
  const spreadOf = tables => sum(tables.flatMap(pairsIn).map(([x, y]) => (standings[x].mp - standings[y].mp) ** 2));

  /* What is wrong with a pairing, with what matters most first. Multiplayer tables can't avoid
     rematches, so there a final round in standings order ignores them. */
  const costOf = (tables, bye) => [
    bye === null ? 0 : byes[bye], // a repeat bye
    power && ev.multiplayer ? 0 : playedIn(tables), // rematches
    canGoOn(bye === null ? tables : [...tables, [bye]], ev.rounds - num) ? 0 : 1, // any needed in the rounds after it
    bye === null ? 0 : power ? -order.indexOf(bye) : standings[bye].mp, // a bye for someone who isn't the lowest-ranked
    power ? 0 : spreadOf(tables) // point differences
  ];

  let best = [], lowest = null;
  (order.length % 2 && !ev.multiplayer ? order : [null]).forEach(bye => {
    allTables(order.filter(i => i !== bye), tableSizes(order.length, ev.multiplayer)).forEach(tables => {
      const cost = costOf(tables, bye), difference = lowest ? cost.map((part, i) => part - lowest[i]).find(Boolean) || 0 : -1;
      if (difference < 0) [best, lowest] = [[], cost];
      if (difference <= 0) best.push({ tables, bye });
    });
  });

  const { tables, bye } = power ? best[0] : randomFrom(best);
  const rematches = ev.multiplayer ? [] : tables.filter(([x, y]) => played[pairKey(x, y)]);
  const warns = rematches.map(([x, y]) => `${name(x)} vs ${name(y)} is a rematch that could not be avoided.`);
  if (bye !== null && byes[bye]) warns.unshift(`${name(bye)} has another bye because everyone has already had one.`);
  return { num, matches: [...tables, ...(bye === null ? [] : [[bye]])].map(players => newMatch(players)), warns, locked: false };
}

/* ----- export ----- */
/* The event as three tables: its options, the standings, and one row per player per round.
   This is also what is sent when the event is saved to the standings. The event, date and
   format repeat on every round row so that rows from several events can be put together. A
   finished event's number of rounds is how many had a result, because drops can end it early. */
function csvOf(ev, pairing) {
  const { byes } = historyOf(ev), here = stillIn(ev);
  const name = i => ev.players[i].name, colors = i => ev.players[i].colors || "";
  const percent = x => (x * 100).toFixed(1), yesNo = x => x ? "Yes" : "No";
  const matches = ev.roundsData.flatMap(rd => rd.matches.flatMap((m, i) =>
    (rd.locked ? countedAs(m) : [m]).map(match => ({ ...match, round: rd.num, table: i + 1 }))));

  // Each table's columns, with how to get what goes in them from what the row is about.
  const about = { "Event": () => numberOf(ev), "Date": () => ev.date || "", "Format": () => ev.format || "" };
  const options = {
    ...about,
    "Match type": () => ev.multiplayer ? "Multiplayer" : "1v1",
    "Rounds": () => isFinished(ev) ? new Set(matches.map(m => m.round)).size : ev.rounds,
    "Full swiss": () => yesNo(ev.fullSwiss),
    "Round minutes": () => ev.minutes ?? "", // events started before this or the packs were an option don't have them
    "First round pairing": () => isRandomFirst(ev) ? "Random" : "Seating",
    "Final round pairing": () => pairing,
    "Actual packs": () => ev.packs === undefined ? "" : yesNo(ev.packs),
    "Location": () => ev.location || ""
  };
  const standings = {
    "Place": s => s.place, "Player": s => name(s.idx), "Colors": s => colors(s.idx),
    "Wins": s => s.wins, "Losses": s => s.losses, "Draws": s => s.draws,
    "MP": s => s.mp, "OMW%": s => percent(s.omw), "GW%": s => percent(s.gw), "OGW%": s => percent(s.ogw), "GP": s => s.gp,
    "Bye": s => yesNo(byes[s.idx]), "Dropped": s => yesNo(!here.includes(s.idx))
  };
  const ifPlayed = value => m => m.result ? value(m) : "";
  const rounds = { // for the match of player number `i`, who is in seat `k`
    ...about,
    "Round": m => m.round, "Table": m => m.others.length ? m.table : "",
    "Player": m => name(m.i), "Colors": m => colors(m.i),
    "Opponent": m => m.others.map(name).join(", "), "Opponent colors": m => m.others.map(colors).filter(Boolean).join(", "),
    "Games won": ifPlayed(m => m.result.wins[m.k]),
    "Games lost": ifPlayed(m => gamesIn(m.result) - m.result.wins[m.k] - m.result.ties[m.k]),
    "Games tied": ifPlayed(m => m.result.ties[m.k]),
    "Result": ifPlayed(m => outcomesOf(m)[m.k])
  };

  const lineOf = values => values.map(value => `"${String(value).replace(/"/g, '""')}"`).join(",");
  const tableOf = (columns, rows) => [Object.keys(columns), ...rows.map(row => Object.values(columns).map(value => value(row)))].map(lineOf).join("\r\n");
  return "\ufeff" + [
    tableOf(options, [ev]),
    tableOf(standings, rankedOf(ev)),
    tableOf(rounds, matches.flatMap(m => m.players.map((i, k) => ({ ...m, i, k, others: m.players.filter(other => other !== i) }))))
  ].join("\r\n\r\n");
}
