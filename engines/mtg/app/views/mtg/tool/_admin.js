/* ===== Running the event: only on the admin's page ===== */

/* Says how something went, like _page.html.haml does. It stays in view for 5 seconds wherever the page is
   scrolled to, or for a problem until the next message. */
let following = null;
function flash(text, failed = false) {
  const message = $("<p>", { text, class: `alert alert-${failed ? "danger" : "success"}`, role: failed ? "alert" : "status" });
  $("#flash").addClass("follow").empty().append(message);
  clearTimeout(following);
  if (!failed) following = setTimeout(() => $("#flash").removeClass("follow"), 5000);
}

/* The same titles as in show.html.haml, for when an event starts or is discarded. */
function setTitle(title) {
  const heading = $("#mtg-draft-tool h1");
  document.title = document.title.replace(heading.text(), title);
  heading.text(title);
}

/* ----- submitting changes ----- */
let sender = null;
function connect(live) {
  setTitle("Event in Progress");
  sender = shown = newSender({ live, request: data => ask("PATCH", data) });
  show(live);
}

/* Submits what `edit` does to the event, or the timer in `clock`, and says how it went. The page only
   changes once the server has it. Anything else on the page that wasn't submitted stays as it is. */
async function submit(message, { edit, clock }) {
  const event = JSON.parse(saved), change = {};
  if (edit) {
    edit(event);
    change.state = JSON.stringify(event);
  }
  if (clock) {
    change.running = clock.running;
    change.elapsed = elapsedOf(clock, limit(), Date.now());
  }
  const answer = await sender.submit(change);
  if (!answer) return false;
  if (answer.status === 410) return leave(answer.body); // it was saved or discarded on another device
  if (answer.status === 409) show(answer.body);
  if (answer.status !== 200) {
    flash(problemOf(answer.status), true);
    return false;
  }
  if (edit) saved = change.state;
  if (clock) timer = clock;
  flash(message);
  return true;
}

/* What was entered but not submitted yet. */
function newColors() {
  const { players } = JSON.parse(saved);
  return ev.players.filter((player, i) => (player.colors || "") !== (players[i].colors || ""));
}
function hasNewResults() {
  const rd = openRound();
  return !!rd && JSON.stringify(rd) !== JSON.stringify(JSON.parse(saved).roundsData.find(other => other.num === rd.num));
}
const isBusy = () => !!ev && (sender.sending || newColors().length > 0 || hasNewResults() || $("#finishDialog").prop("open"));
setInterval(() => check(isBusy), CHECK_EVERY);

/* ----- the form for a new event ----- */
const nameFields = $("#names input").get(), knownPlayers = $("#knownPlayers option").get().map(option => option.value);
const chosen = field => $(`#${field}`).val().trim();
const chosenNumber = () => ({ season: Number(chosen("season")), group: Number(chosen("group")), game: Number(chosen("game")) });
const playerCount = () => Number(chosen("playerCount"));
const isMultiplayer = () => chosen("matchType") === "multiplayer";
const isFullSwiss = () => !isMultiplayer() && $("#fullSwiss").prop("checked");

/* The names in the fields that are showing, spelled the way they are in the standings. */
const enteredNames = () => nameFields.slice(0, playerCount()).map(field => {
  const name = field.value.trim().replace(/\s+/g, " ");
  return knownPlayers.find(known => known.toLowerCase() === name.toLowerCase()) || name;
});

/* Shows a name field for each player. A name in a field that is hidden is kept, in case it shows again. */
function showNames() {
  const count = playerCount();
  nameFields.forEach((field, i) => {
    field.required = i < count;
    field.parentElement.hidden = i >= count;
  });
  $("#names").css("grid-template-rows", `repeat(${Math.ceil(count / 2)}, auto)`);
  limitRounds();
}

/* Keeps the number of rounds within what the players can support, and suggests one until it is changed.
   Full Swiss locks it at the most, so that everyone plays everyone else. That is only for 1v1. */
let typedRounds = null;
function limitRounds() {
  const count = playerCount(), max = maxRounds(count), min = Math.min(1, max), multiplayer = isMultiplayer();
  const full = isFullSwiss(), rounds = full ? max : typedRounds ?? (multiplayer || count < 5 ? 2 : 3);
  $("#rounds").attr({ min, max }).prop("disabled", full).val(Math.max(min, Math.min(rounds, max)));
  $("#maxRounds").text(`(Max ${max})`);
  $("#fullSwiss").parent().prop("hidden", multiplayer);
}
$("#rounds").on("input", () => { typedRounds = Number(chosen("rounds")); });
$("#playerCount").on("change", showNames);
$("#matchType, #fullSwiss").on("change", limitRounds);

/* The number starts as the next game in the group of the season's latest event. */
function suggestGame() {
  const { season, group } = chosenNumber();
  $("#game").val(nextGame(season, group, TAKEN));
}
function suggestGroup() {
  $("#group").val(LAST_GROUPS[chosen("season")] || 0);
  suggestGame();
}
$("#season").on("change", suggestGroup);
$("#group").on("input", suggestGame);

/* Shows an empty form for the next event, with the last one's players. */
function newSetup(names) {
  const today = new Date(), twoDigits = number => String(number).padStart(2, "0");
  setTitle("Create a New Event");
  $("#setup").prop("hidden", false)[0].reset();
  $("#date").val([today.getFullYear(), twoDigits(today.getMonth() + 1), twoDigits(today.getDate())].join("-"));
  suggestGroup();
  nameFields.forEach((field, i) => { field.value = names[i] || ""; });
  if (names.length) $("#playerCount").val(names.length);
  typedRounds = null;
  showNames();
}

const takenError = number => `Event ${number} already exists. Choose another game number.`;
function setupError(names) {
  const problem = namesProblem(names), number = numberOf(chosenNumber());
  if (problem) return problem;
  if (isMultiplayer() && names.length < 3) return "A multiplayer event needs at least 3 players.";
  return TAKEN.includes(number) ? takenError(number) : "";
}

function newEvent(names) {
  const event = {
    players: names.map(name => ({ name, colors: "" })),
    seats: shuffleArr(names.map((_, i) => i)),
    ...chosenNumber(),
    multiplayer: isMultiplayer(),
    rounds: Number(chosen("rounds")),
    fullSwiss: isFullSwiss(),
    minutes: Number(chosen("minutes")),
    firstMode: chosen("firstMode"),
    finalMode: chosen("finalMode"),
    date: chosen("date"),
    format: chosen("format"),
    packs: chosen("packs") === "actual",
    location: chosen("location"),
    roundsData: []
  };
  event.roundsData.push(buildRound1For(event));
  return event;
}

$("#setup").on("submit", async e => {
  e.preventDefault();
  const names = enteredNames(), error = setupError(names);
  if (error) return flash(error, true);
  const event = newEvent(names);
  $("#startBtn").prop("disabled", true);
  const { status, body } = await ask("POST", { state: JSON.stringify(event) });
  $("#startBtn").prop("disabled", false);
  if (!body) return flash(status === 409 ? takenError(numberOf(event)) : problemOf(status), true); // saved since this page was opened
  $("#setup").prop("hidden", true);
  connect(body);
  if (status === 201) flash(`Started event ${numberOf(ev)} with ${ev.players.length} players and made the round 1 pairings.`);
  else flash(`Nothing was started, because event ${numberOf(ev)} is already being played.`, true);
});

/* ----- buttons ----- */
function updateButtons() {
  const rd = openRound(), last = !rd || isLastRound(ev, rd.num), matches = ev.roundsData.flatMap(round => round.matches);
  const settled = matches.every(m => isSettled(m, ev.multiplayer));
  $("#colorsBtn").prop("disabled", !newColors().length);
  $("#reseatBtn").prop("hidden", ev.roundsData.length > 1 || !rd || matches.some(isEntered));
  $("#resultsBtn").prop({ hidden: last, disabled: !hasNewResults() }); // Finish Event does it all in the last round
  $("#lockBtn").prop({ hidden: last, disabled: !settled });
  $("#finishBtn").prop({ hidden: !last, disabled: !settled || !matches.flatMap(countedAs).length }); // an event without any matches can only be discarded
  $("#reopenBtn").prop("disabled", !ev.roundsData.some(round => round.locked));
}
const isEntered = m => dropsIn(m).length > 0 || (m.players.length > 1 && entryOf(m, ev.multiplayer).some(Boolean));

/* ----- drafted colors ----- */
$("#seatList").on("change", "input", e => {
  const { player, color } = e.target.dataset, before = colorsOf(player);
  ev.players[player].colors = Object.keys(COLORS).filter(c => c === color ? e.target.checked : before.includes(c)).join("");
  updateButtons();
});
$("#colorsBtn").on("click", async () => {
  const list = newColors().map(player => `${player.name} (${player.colors || "none"})`).join(", ");
  if (await submit(`Saved colors for ${list}.`, { edit: putColors })) updateButtons();
});

/* Puts the drafted colors in `event`. */
const putColors = event => event.players.forEach((player, i) => { player.colors = colorsOf(i); });

/* ----- scores and drops ----- */
$("#roundsHost").on("input", "[data-score]", e => {
  const { match, score } = e.target.dataset, m = openRound().matches[match];
  m.entry = entryOf(m, ev.multiplayer).slice();
  m.entry[score] = e.target.value;
  m.result = readEntry(m.entry, ev.multiplayer).result || null;
  matchChanged(m, match);
});
$("#roundsHost").on("change", "[data-dropped]", e => {
  const { match, dropped } = e.target.dataset, m = openRound().matches[match], others = dropsIn(m).filter(i => i !== Number(dropped));
  m.dropped = e.target.checked ? [...others, Number(dropped)] : others;
  matchChanged(m, match);
});
function matchChanged(m, i) {
  const outcomes = outcomeTexts(m);
  m.players.forEach((_, k) => $(`#out${openRound().num}-${i}-${k}`).html(outcomeHtml(outcomes[k])));
  $(`#notes${openRound().num}`).text(notesOf(openRound()));
  updateButtons();
}

/* Puts the open round's results in `event`, the way they were entered, and the colors. */
function putResults(event) {
  putColors(event);
  const rd = JSON.parse(JSON.stringify(openRound()));
  event.roundsData[rd.num - 1] = rd;
  return rd;
}
$("#resultsBtn").on("click", async () => {
  if (await submit(`Saved round ${openRound().num} results${newColors().length ? " and the new colors" : ""}.`, { edit: putResults })) updateButtons();
});

/* ----- rounds ----- */
/* After the rounds change, the timer is ready for the one to play next. */
async function changeRounds(message, edit) {
  if (!await submit(message, { edit, clock: newTimer() })) return;
  const { players } = ev; // with any colors that weren't submitted
  ev = { ...JSON.parse(saved), players };
  render();
}
$("#lockBtn").on("click", () => {
  const { num } = openRound();
  showSeating = false;
  changeRounds(`Saved round ${num} results${newColors().length ? " and the new colors," : ""} and made the round ${num + 1} pairings.`, event => {
    putResults(event).locked = true;
    event.roundsData.push(generateRoundFor(event, num + 1));
  });
});
$("#reseatBtn").on("click", () => changeRounds("Reshuffled the seats and made new round 1 pairings.", event => {
  event.seats = shuffleArr(event.seats);
  event.roundsData = [buildRound1For(event)];
}));
$("#reopenBtn").on("click", () => {
  const { num } = ev.roundsData.filter(rd => rd.locked).pop(), next = num < ev.roundsData.length;
  if (next && !confirm(`Reopen round ${num}? The round ${num + 1} pairings will be discarded and made again.`)) return;
  changeRounds(`Reopened round ${num}${next ? ` and discarded the round ${num + 1} pairings` : ""}.`, event => {
    event.roundsData = event.roundsData.slice(0, num);
    event.roundsData[num - 1].locked = false;
  });
});

/* ----- round timer ----- */
async function changeTimer(message, next) {
  if (await submit(message, { clock: next })) updateTimer();
}
function updateTimerButtons() {
  setButton("#timerBtn", timer.running ? "pause" : "play", timer.running ? "Pause Timer" : timer.elapsed > 0 ? "Continue Timer" : "Start Timer");
  $("#minuteBtn").prop("hidden", !limit());
  $("#restartBtn").prop("disabled", !timer.running && !timer.elapsed); // not started yet
}
$("#timerBtn").on("click", () => {
  const message = timer.running ? "Paused the timer." : timer.elapsed > 0 ? "Continued the timer." : "Started the timer.";
  changeTimer(message, setRunning(timer, !timer.running, limit(), Date.now()));
});
$("#minuteBtn").on("click", () => changeTimer("Added a minute to the timer.", addMinute(timer, limit(), Date.now())));
$("#restartBtn").on("click", () => {
  if (confirm("Put the timer back to the beginning of the round and pause it?")) changeTimer("Restarted the timer. It is paused until you start it.", newTimer());
});

/* ----- the whole event ----- */
$("#discardBtn").on("click", async () => {
  if (!confirm("Discard this event for everyone? It hasn't been saved to the standings.")) return;
  const { status, body } = await ask("DELETE", { id: sender.id });
  if (status === 410) return leave(body);
  if (status !== 204) return flash(problemOf(status).replace("saved", "discarded"), true);
  const names = ev.players.map(player => player.name), number = numberOf(ev);
  ev = saved = sender = shown = null;
  updateTimer();
  $("#event").prop("hidden", true);
  newSetup(names);
  flash(`Discarded event ${number}.`);
});

const eventCsv = () => csvOf(ev, ev.finalMode === "power" ? "Standings" : "Random (Order by Match Points Only)");
$("#csvBtn").on("click", () => {
  const href = URL.createObjectURL(new Blob([eventCsv()], { type: "text/csv" }));
  $("<a>", { href, download: `draft-${numberOf(ev)}${ev.date && `-${ev.date}`}.csv` })[0].click();
});

/* Finishing the event saves it to the standings and ends it for everyone. */
$("#finishBtn").on("click", () => {
  $("#finishNumber").text(numberOf(ev));
  $("#saveBtn").prop("disabled", false);
  $("#finishDialog")[0].showModal();
});
$("#saveNoBtn").on("click", () => $("#finishDialog")[0].close());

/* The last round's results and the colors are submitted first, so that they are only saved if no other
   device changed the event. If the server then can't save the event, Finish Event can be tried again. */
$("#saveForm").on("submit", async e => {
  e.preventDefault();
  $("#saveBtn").prop("disabled", true);
  const finish = event => {
    if (openRound()) putResults(event).locked = true;
    else putColors(event);
  };
  if (!await submit("Finished the event.", { edit: finish, clock: newTimer() })) return $("#finishDialog")[0].close();
  ev = JSON.parse(saved);
  $("#csv").val(eventCsv());
  $("#live").val(sender.id);
  e.target.submit();
});

/* ----- start with the event being played, if there is one ----- */
if (LIVE) connect(LIVE);
else newSetup(LAST_NAMES);
