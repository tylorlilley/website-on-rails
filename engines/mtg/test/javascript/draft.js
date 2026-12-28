/* The draft tool's pairing, standings and export code, with events to try it on. */
const { load } = require("./test_helper");
const draft = load("tool/_draft.js", ["tableSizes", "allTables", "buildRound1For", "generateRoundFor", "outcomesOf", "standingsOf", "rankedOf",
  "readEntry", "entryOf", "nextGame", "csvOf", "maxRounds", "namesProblem", "stillIn", "isSettled", "isLastRound", "isFinished"]);

/* An event with players named "Player 1", "Player 2" and so on, in seat order. */
const newEvent = (count, options = {}) => {
  const players = Array.from({ length: count }, (_, i) => ({ name: `Player ${i + 1}`, colors: "" }));
  return { players, seats: players.map((_, i) => i), season: 6, game: 1, multiplayer: false, rounds: 3, finalMode: "groups",
    date: "2020-12-31", format: "Dominaria", packs: true, location: "12 Main St", minutes: 50, roundsData: [], ...options };
};

const nextRound = ev => ev.roundsData.length ? draft.generateRoundFor(ev, ev.roundsData.length + 1) : draft.buildRound1For(ev);

/* Plays an event in which the player listed first at each table wins, up to `rounds`. `drops`
   has the players who leave in each round, such as { 2: [0] }. The ones in `noShows` leave
   too, and their match is left blank. */
const play = (ev, { rounds = ev.rounds, drops = {}, noShows = {} } = {}) => {
  for (let num = 1; num <= rounds; num++) {
    const round = nextRound(ev), blank = noShows[num] || [], gone = [...blank, ...(drops[num] || [])];
    round.matches.forEach(m => {
      m.dropped = m.players.filter(i => gone.includes(i));
      if (!m.result && !m.players.some(i => blank.includes(i))) m.result = { wins: m.players.map((_, i) => i ? 0 : 1), ties: m.players.map(() => 0) };
    });
    round.locked = true;
    ev.roundsData.push(round);
    if (draft.isLastRound(ev, num)) break;
  }
  return ev;
};

module.exports = { ...draft, newEvent, nextRound, play };
