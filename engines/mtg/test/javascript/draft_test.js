const { assert, run } = require("./test_helper");
const draft = require("./draft");
const { newEvent, nextRound, play, csvOf } = draft;

const numbers = n => [...Array(n).keys()]; // everyone in an event of n players
const matchesOf = ev => ev.roundsData.flatMap(rd => rd.matches);
const tablesOf = round => round.matches.map(m => m.players);
const seatedIn = round => tablesOf(round).flat().sort();
const byesIn = matches => matches.filter(m => m.players.length === 1).map(m => m.players[0]);
const pairingOf = m => [...m.players].sort().join();
/* The lines of each table in the export: the options, the standings and the rounds. */
const exportOf = (ev, pairing = "") => csvOf(ev, pairing).replace("\ufeff", "").split("\r\n\r\n").map(table => table.split("\r\n"));

run({
  "tables of 4 and 3 in multiplayer, with no byes"() {
    const sizes = n => draft.tableSizes(n, true);
    assert.deepEqual([3, 4, 5, 6, 7, 8].map(sizes), [[3], [4], [5], [3, 3], [4, 3], [4, 4]]);
    assert.deepEqual([6, 7, 8].map(n => draft.tableSizes(n, false)), [[2, 2, 2], [2, 2, 2], [2, 2, 2, 2]]);
  },

  "every way to split players into tables is listed once"() {
    const count = (n, sizes) => {
      const all = draft.allTables(numbers(n), sizes);
      assert.equal(new Set(all.map(t => JSON.stringify(t.map(x => [...x].sort()).sort()))).size, all.length);
      return all.length;
    };
    assert.deepEqual([count(8, [2, 2, 2, 2]), count(8, [4, 4]), count(7, [4, 3]), count(6, [3, 3]), count(5, [5])], [105, 35, 35, 10, 1]);
  },

  "round 1 seats everyone once"() {
    [true, false].forEach(multiplayer => [3, 4, 5, 6, 7, 8].forEach(n => {
      const round = nextRound(newEvent(n, { multiplayer }));
      assert.deepEqual(seatedIn(round), numbers(n));
      assert.equal(byesIn(round.matches).length, multiplayer ? 0 : n % 2);
    }));
    assert.deepEqual(tablesOf(nextRound(newEvent(8))), [[0, 4], [1, 5], [2, 6], [3, 7]]);
    assert.deepEqual(tablesOf(nextRound(newEvent(7, { multiplayer: true }))), [[0, 2, 4, 6], [1, 3, 5]]);
  },

  "round 1 can be random instead of by seat order"() {
    [[8, false], [7, false], [8, true], [7, true]].forEach(([n, multiplayer]) => {
      const seen = new Set();
      for (let i = 0; i < 60; i++) {
        const ev = newEvent(n, { multiplayer, firstMode: "random" }), round = nextRound(ev);
        assert.deepEqual(seatedIn(round), numbers(n));
        assert.deepEqual(ev.seats, numbers(n)); // the seats stay as they are
        seen.add(JSON.stringify(tablesOf(round)));
      }
      assert.ok(seen.size > 30);
      const bySeat = newEvent(n, { multiplayer, firstMode: "seats" });
      if (n === 8) assert.deepEqual(nextRound(bySeat), nextRound(newEvent(n, { multiplayer })));
    });
    assert.ok(csvOf(play(newEvent(4, { firstMode: "random" })), "Standings").includes('"50","Random","Standings",'));
  },

  "1v1 results"() {
    const read = (...entry) => draft.readEntry(entry, false);
    const outcome = (...entry) => draft.outcomesOf({ players: [0, 1], result: read(...entry).result });
    assert.deepEqual(outcome("2", "1", ""), ["Win", "Loss"]);
    assert.deepEqual(outcome("0", "1", "1"), ["Loss", "Win"]);
    assert.deepEqual(outcome("1", "1", ""), ["Draw", "Draw"]);
    assert.deepEqual(outcome("0", "0", "1"), ["Draw", "Draw"]);
    assert.deepEqual([read("2", "", ""), read("0", "0", ""), read("x", "1", "")].map(r => r.msg), ["", "Enter at least 1 game", "Use whole numbers"]);
  },

  "multiplayer results have one winner, or a draw for the players who tied"() {
    const read = (...entry) => draft.readEntry(entry, true);
    const outcome = (...entry) => draft.outcomesOf({ players: [0, 1, 2, 3], result: read(...entry).result });
    assert.deepEqual(outcome("", "1", "", "", "", "", "", ""), ["Loss", "Win", "Loss", "Loss"]);
    assert.deepEqual(outcome("", "", "", "", "1", "1", "1", "1"), ["Draw", "Draw", "Draw", "Draw"]);
    assert.deepEqual(outcome("", "", "", "", "1", "", "1", ""), ["Draw", "Loss", "Draw", "Loss"]);
    assert.deepEqual(outcome("1", "1", "", "", "", "", "", ""), ["Draw", "Draw", "Loss", "Loss"]);
    assert.deepEqual(outcome("2", "1", "", "", "", "", "", ""), ["Win", "Loss", "Loss", "Loss"]);
    assert.equal(read("", "", "", "", "", "", "", "").msg, "");
    assert.equal(read("0", "", "", "", "", "", "", "").msg, "Enter at least 1 game");
    assert.equal(read("", "", "", "", "1", "", "", "").msg, "A tie needs 2 or more players");
  },

  "a result shows what was typed"() {
    assert.deepEqual(draft.entryOf({ players: [0, 1], result: { wins: [2, 1], ties: [0, 0] } }, false), ["2", "1", "0"]);
    assert.deepEqual(draft.entryOf({ players: [0, 1, 2], result: { wins: [1, 0, 0], ties: [0, 0, 0] } }, true), ["1", "0", "0", "0", "0", "0"]);
    assert.deepEqual(draft.entryOf({ players: [0, 1, 2], result: null }, true), ["", "", "", "", "", ""]);
  },

  "1v1 standings, with a bye"() {
    const ev = newEvent(3, { rounds: 1 });
    ev.roundsData = [{ num: 1, locked: true, matches: [{ players: [0, 1], result: { wins: [2, 1], ties: [0, 0] } }, { players: [2], result: { wins: [2], ties: [0] } }] }];
    const st = draft.standingsOf(ev);
    assert.deepEqual(st.map(s => [s.mp, s.gp, s.wins, s.losses, s.draws]), [[3, 6, 1, 0, 0], [0, 3, 0, 1, 0], [3, 6, 1, 0, 0]]);
    assert.deepEqual(st.map(s => s.omw), [0.33, 1, 0.33]);
    assert.deepEqual(st.map(s => s.gw.toFixed(3)), ["0.667", "0.333", "1.000"]);
  },

  "multiplayer standings count every opponent"() {
    const ev = newEvent(7, { multiplayer: true, rounds: 1 });
    ev.roundsData = [{ num: 1, locked: true, matches: [
      { players: [0, 1, 2, 3], result: { wins: [1, 0, 0, 0], ties: [0, 0, 0, 0] } },
      { players: [4, 5, 6], result: { wins: [0, 0, 0], ties: [1, 1, 0] } }] }];
    const st = draft.standingsOf(ev);
    assert.deepEqual(st.map(s => s.mp), [3, 0, 0, 0, 1, 1, 0]);
    assert.deepEqual(st.map(s => s.gp), [3, 0, 0, 0, 1, 1, 0]);
    assert.deepEqual(st.map(s => s.opp.length), [3, 3, 3, 3, 2, 2, 2]);
    assert.equal(st[1].omw.toFixed(4), ((1 + 0.33 + 0.33) / 3).toFixed(4));
    const [first, ...others] = draft.rankedOf(ev);
    assert.deepEqual([first.idx, first.place], [0, 1]);
    assert.deepEqual(others.slice(0, 2).map(s => s.place), [2, 2]);
  },

  "a finished 1v1 event never has a rematch or a second bye it could avoid"() {
    for (let i = 0; i < 60; i++) {
      const matches = matchesOf(play(newEvent(4 + i % 5, { finalMode: i % 2 ? "power" : "groups" })));
      const pairs = matches.filter(m => m.players.length === 2).map(pairingOf), byes = byesIn(matches);
      assert.equal(new Set(pairs).size, pairs.length);
      assert.equal(new Set(byes).size, byes.length);
    }
  },

  "everyone can play everyone else once, however the matches go"() {
    assert.deepEqual([1, 2, 3, 4, 5, 6, 7, 8].map(draft.maxRounds), [0, 1, 3, 3, 5, 5, 7, 7]);
    [2, 3, 4, 5, 6, 7, 8].forEach(n => {
      for (let i = 0; i < 24; i++) {
        const ev = newEvent(n, { rounds: draft.maxRounds(n), finalMode: i % 2 ? "power" : "groups" });
        while (!draft.isFinished(ev)) {
          const round = nextRound(ev);
          round.matches.forEach(m => { m.result = m.result || { wins: Math.random() < 0.5 ? [2, 0] : [1, 2], ties: [0, 0] }; });
          round.locked = true;
          ev.roundsData.push(round);
        }
        const played = matchesOf(ev).map(pairingOf);
        assert.deepEqual([new Set(played).size, played.length], [played.length, Math.ceil(n / 2) * ev.rounds]);
      }
    });
  },

  "every player of a new event needs their own first and last name"() {
    const names = ["Pat Smith", "Sam Jones", "Ann Lee"], problem = draft.namesProblem;
    assert.deepEqual([names, names.slice(0, 2)].map(problem), ["", ""]);
    assert.equal(problem(["Pat Smith"]), "An event needs at least 2 players.");
    assert.equal(problem(["Pat Smith", "", "Ann Lee"]), "Enter a name for player 2.");
    assert.equal(problem([...names, "Kim"]), "Enter a first and last name for Kim.");
    assert.equal(problem([...names, "sam jones"]), "sam jones is entered twice. Each player can only be in the event once.");
  },

  "later multiplayer rounds put winners together and spread out rematches"() {
    for (let i = 0; i < 40; i++) {
      const [first, second] = play(newEvent(8, { multiplayer: true, rounds: 2 })).roundsData.map(tablesOf);
      const winners = first.map(t => t[0]);
      assert.ok(second.some(t => winners.every(w => t.includes(w))));
      second.forEach(t => assert.equal(t.filter(p => first[0].includes(p)).length, 2));
    }
  },

  "a multiplayer final in standings order puts the leaders at table 1"() {
    const ev = play(newEvent(7, { multiplayer: true, rounds: 2, finalMode: "power" }), { rounds: 1 });
    const order = draft.rankedOf(ev), tables = tablesOf(nextRound(ev));
    assert.deepEqual(tables.map(t => t.length), [4, 3]);
    const [leaders, others] = tables.map(t => t.map(i => order.find(s => s.idx === i).place));
    assert.ok(Math.max(...leaders) <= Math.min(...others));
  },

  "small events and events with drops pair everyone who is left, with a bye when the count is odd"() {
    [true, false].forEach(multiplayer => [3, 4, 5, 6].forEach(n => {
      const ev = play(newEvent(n, { multiplayer }));
      assert.equal(ev.roundsData.length, 3);
      ev.roundsData.forEach(round => assert.deepEqual(seatedIn(round), numbers(n)));
    }));
    [true, false].forEach(multiplayer => {
      for (let i = 0; i < 20; i++) {
        const gone = i % 8, ev = play(newEvent(8, { multiplayer }), { drops: { 1: [gone] } }), left = numbers(8).filter(p => p !== gone);
        ev.roundsData.slice(1).forEach(round => {
          assert.deepEqual(seatedIn(round), left);
          assert.equal(byesIn(round.matches).length, multiplayer ? 0 : 1);
        });
        assert.deepEqual(draft.stillIn(ev), left);
      }
    });
  },

  "a player who drops after playing keeps their score"() {
    const ev = play(newEvent(4, { rounds: 2 }), { drops: { 1: [0] } }), [a, , c] = draft.standingsOf(ev);
    assert.deepEqual([a.mp, a.gp, a.rp, a.wins, a.mw], [3, 3, 1, 1, 1]); // out of the 1 round they played
    assert.equal(c.opp[0], 0); // Player 3 lost to Player 1 in round 1
  },

  "a blank score isn't recorded when a player drops, and their opponent gets a bye"() {
    const ev = play(newEvent(6, { rounds: 1 }), { noShows: { 1: [0] } }), st = draft.standingsOf(ev);
    assert.deepEqual([st[0], st[3]].map(s => [s.mp, s.gp, s.rp, s.opp.length]), [[0, 0, 0, 0], [3, 6, 1, 0]]);
    assert.equal(st[0].omw, 0.33);
    const rounds = exportOf(ev)[2];
    assert.equal(rounds.length, 6); // the header and 5 players
    assert.ok(rounds.some(line => line.includes('"1","","Player 4","","","","2","0","0","Bye"')));
    assert.ok(!rounds.some(line => line.includes("Player 1")));
    const later = play(newEvent(6), { noShows: { 1: [0] } }); // that bye counts as Player 4's bye
    assert.ok(!byesIn(matchesOf(later)).includes(3));
  },

  "the export says who had a bye and who dropped"() {
    const flags = ev => Object.fromEntries(exportOf(ev)[1].slice(1).map(line => line.slice(1, -1).split('","'))
      .map(cells => [cells[1].slice(-1), cells.slice(-2).join()]));
    // Player 1 never plays, so Player 4 has a bye. Player 2 drops in the last round.
    const shown = flags(play(newEvent(6, { rounds: 1 }), { noShows: { 1: [0] }, drops: { 1: [1] } }));
    assert.deepEqual(shown, { 1: "No,Yes", 2: "No,Yes", 3: "No,No", 4: "Yes,No", 5: "No,No", 6: "No,No" });
    assert.equal(Object.values(flags(play(newEvent(5, { rounds: 3 })))).filter(f => f === "Yes,No").length, 3);
  },

  "nothing is recorded when both players drop with a blank score"() {
    const ev = play(newEvent(8, { rounds: 2 }), { noShows: { 1: [0, 4] } }), st = draft.standingsOf(ev);
    assert.deepEqual([st[0].rp, st[4].rp], [0, 0]);
    assert.equal(seatedIn(ev.roundsData[1]).length, 6);
    assert.ok(!exportOf(ev)[2].some(line => line.match(/Player [15]"/)));
  },

  "a round can only be finished once every score is in or not needed"() {
    const settled = (dropped, entry, players = [0, 1]) => draft.isSettled({ players, dropped, entry, result: null }, players.length > 2);
    assert.deepEqual([settled([], ["", "", ""]), settled([0], ["", "", ""]), settled([0, 1], ["", "", ""]), settled([0], ["0", "0", ""])], [false, true, true, true]);
    assert.deepEqual([settled([0], ["2", "", ""]), settled([0], ["x", "", ""])], [false, false]);
    assert.ok(draft.isSettled({ players: [0, 1], result: { wins: [2, 0], ties: [0, 0] } }, false));
    const table = Array(8).fill("");
    assert.deepEqual([settled([0], table, [0, 1, 2, 3]), settled([0, 1, 2], table, [0, 1, 2, 3])], [false, true]);
  },

  "an event ends early when fewer than 2 players are left"() {
    [true, false].forEach(multiplayer => {
      const ev = play(newEvent(4, { multiplayer }), { drops: { 2: [0, 1, 2] } });
      assert.equal(ev.roundsData.length, 2);
      assert.ok(draft.isFinished(ev));
      assert.ok(csvOf(ev, "x").includes('"2","No","50","Seating","x"'));
      const two = play(newEvent(4, { multiplayer }), { drops: { 1: [0, 1] } });
      assert.deepEqual(two.roundsData.slice(1).map(round => round.matches.map(pairingOf)), [["2,3"], ["2,3"]]);
    });
    const everyone = play(newEvent(4), { noShows: { 2: numbers(4) } }); // round 2 was never played
    assert.ok(csvOf(everyone, "x").includes('"1","No","50","Seating","x"'));
    assert.ok(!draft.isFinished(newEvent(4)));
  },

  "the next game number is after the last one used in that season"() {
    const taken = ["1.0.1", "1.0.6", "2.4.3", "5.0.0", "5.0.6", "5.0.10"];
    assert.deepEqual([[1, 0], [2, 0], [2, 4], [5, 0], [6, 0], [6, 2]].map(([season, group]) => draft.nextGame(season, group, taken)), [7, 1, 4, 11, 1, 1]);
  },

  "the export has the options, standings and every player's rounds"() {
    const ev = play(newEvent(7, { multiplayer: true, rounds: 2 })), [options, standings, rounds] = exportOf(ev, 'Say "random"');
    assert.deepEqual([options, standings, rounds].map(table => table.length), [2, 8, 15]);
    assert.equal(options[0], '"Event","Date","Format","Match type","Rounds","Full swiss","Round minutes","First round pairing","Final round pairing","Actual packs","Location"');
    assert.equal(options[1], '"6.0.1","2020-12-31","Dominaria","Multiplayer","2","No","50","Seating","Say ""random""","Yes","12 Main St"');
    assert.ok(standings[0].endsWith('"GP","Bye","Dropped"') && standings.slice(1).every(line => line.endsWith('"No","No"')));
    assert.ok(rounds[1].startsWith('"6.0.1","2020-12-31","Dominaria","1","1","Player 1","","Player 3, Player 5, Player 7","","1","0","0","Win"'));
    assert.ok(csvOf({ ...ev, group: 2 }, "").split('"6.2.1"').length > 10); // the options and every round row
    assert.ok(csvOf({ ...ev, packs: false, fullSwiss: true }, "").includes('"2","Yes","50","Seating","","No","12 Main St"\r\n'));
    assert.ok(csvOf({ ...ev, packs: undefined, location: undefined, minutes: undefined }, "").includes('"2","No","","Seating","","",""\r\n'));
  },
});
