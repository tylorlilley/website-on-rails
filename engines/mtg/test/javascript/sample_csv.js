/* Prints the CSV of a whole event in which the player listed first at each table wins.
   Its options are given as JSON, such as {"names": ["Pat Smith"], "multiplayer": true}. */
const { play, csvOf, newEvent } = require("./draft");
const { names = ["Pat Smith", "Sam Jones", "Ann Lee", "Kim Park"], unfinished, drops, noShows, pairing = "Random (Order by Match Points Only)", ...options } = JSON.parse(process.argv[2]);

const ev = play(newEvent(names.length, { players: names.map(name => ({ name, colors: "UR" })), rounds: 2, ...options }), { drops, noShows });
if (unfinished) {
  const last = ev.roundsData[ev.roundsData.length - 1];
  last.locked = false;
  last.matches.filter(m => m.players.length > 1).forEach(m => { m.result = null; });
}
process.stdout.write(csvOf(ev, pairing));
