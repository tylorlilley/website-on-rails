/* ===== Page: shows the event, to everyone ===== */
const CHECK_EVERY = 5000;

/* A player's colors are kept as letters in this order, such as "UR". */
const COLORS = { W: "White", U: "Blue", B: "Black", R: "Red", G: "Green" };

/* From Google's Material Icons (https://github.com/google/material-design-icons, Apache License 2.0). */
const ICONS = {
  play: "M8 5v14l11-7z",
  pause: "M6 19h4V5H6v14zm8-14v14h4V5h-4z",
  add: "M19 13h-6v6h-2v-6H5v-2h6V5h2v6h6v2z",
  restart: "M12 5V1L7 6l5 5V7c3.31 0 6 2.69 6 6s-2.69 6-6 6-6-2.69-6-6H4c0 4.42 3.58 8 8 8s8-3.58 8-8-3.58-8-8-8z",
  sound: "M3 9v6h4l5 5V4L7 9H3zm13.5 3c0-1.77-1.02-3.29-2.5-4.03v8.05c1.48-.73 2.5-2.25 2.5-4.02zM14 3.23v2.06c2.89.86 5 3.54 5 6.71s-2.11 5.85-5 6.71v2.06c4.01-.91 7-4.49 7-8.77s-2.99-7.86-7-8.77z",
  muted: "M16.5 12c0-1.77-1.02-3.29-2.5-4.03v2.21l2.45 2.45c.03-.2.05-.41.05-.63zm2.5 0c0 .94-.2 1.82-.54 2.64l1.51 1.51C20.63 14.91 21 13.5 21 12c0-4.28-2.99-7.86-7-8.77v2.06c2.89.86 5 3.54 5 6.71zM4.27 3L3 4.27 7.73 9H3v6h4l5 5v-6.73l4.25 4.25c-.67.52-1.42.93-2.25 1.18v2.06c1.38-.31 2.63-.95 3.69-1.81L19.73 21 21 19.73l-9-9L4.27 3zM12 4L9.91 6.09 12 8.18V4z"
};

let ev = null, timer = newTimer();
let saved = null; // the event as the server has it, as JSON

const nameOf = i => ev.players[i].name;
const colorsOf = i => ev.players[i].colors || "";
const openRound = () => ev.roundsData.find(rd => !rd.locked);
const canChange = rd => ADMIN && !rd.locked;

/* ----- the pieces that the page is made of ----- */
const esc = text => String(text).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const faded = text => `<span class="faded">[${text.toUpperCase()}]</span>`;
const nameHtml = i => `<span class="name">${esc(nameOf(i))}</span>`;

/* The icon covers two spaces, so that it grows with the text when a phone enlarges that. */
function setButton(button, icon, text) {
  $(button).html(`<span class="symbol">&emsp;&thinsp;<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${ICONS[icon]}"/></svg></span> ${esc(text)}`);
}
$("[data-icon]").each((_, button) => setButton(button, button.dataset.icon, button.textContent));

/* Styled like the tables of the saved events. Every other row is shaded, or every other group of rows. */
const linedTable = (headings, ...groups) => `<div class="table-responsive"><table class="table lined">
  <thead><tr>${headings.map(heading => `<th>${heading}</th>`).join("")}</tr></thead>
  ${groups.map(rows => `<tbody>${rows}</tbody>`).join("")}
</table></div>`;

/* ----- draft seating ----- */
/* Only the admin sees the colors, so that nobody finds out what their opponents are playing. */
function seatsHtml() {
  const rows = ev.seats.map((i, seat) => `<tr>
    ${ADMIN ? `<td>${Object.keys(COLORS).map(color => colorHtml(i, color)).join("")}</td>` : ""}
    <td>${seat + 1}</td>
    <td>${esc(nameOf(i))}</td>
  </tr>`);
  return linedTable([...(ADMIN ? ["Deck Color"] : []), "Seat", "Player"], rows.join(""));
}
function colorHtml(i, color) {
  const box = `<input type="checkbox" autocomplete="off" data-player="${i}" data-color="${color}" aria-label="${esc(nameOf(i))}: ${COLORS[color]}"${colorsOf(i).includes(color) ? " checked" : ""}>`;
  return `<label>${box} <abbr title="${COLORS[color]}">${color}</abbr></label>`;
}

/* ----- rounds ----- */
function roundHtml(rd) {
  const player = ["Player", "Wins", ...(showsDrops(rd) ? ["Drop"] : [])], matches = rd.matches.map((m, i) => matchHtml(rd, m, i));
  const table = ev.multiplayer ? linedTable(["Table", ...player, "Ties", "Result"], ...matches) :
    `<div class="one-on-one">${linedTable(["Table", ...player, ...player, "Ties", "Result"], matches.join(""))}</div>`;
  return `<h3>Round ${rd.num} of ${isFinished(ev) ? ev.roundsData.length : ev.rounds}</h3>
    ${rd.warns.map(warning => `<p>Note: ${esc(warning)}</p>`).join("")}
    ${table}
    <p id="notes${rd.num}" class="notes d-lg-none">${esc(notesOf(rd))}</p>`;
}

/* A 1v1 match is one row, and a multiplayer one has a row for each player. */
function matchHtml(rd, m, i) {
  const names = m.players.map(nameHtml), bye = names.length === 1, scores = scoreCells(rd, m, i), outcomes = outcomeTexts(m);
  const drop = k => dropCell(rd, m, i, k), outcome = k => `<td id="out${rd.num}-${i}-${k}">${outcomeHtml(outcomes[k])}</td>`;
  if (!ev.multiplayer) {
    return `<tr>
      <td>${bye ? "-" : i + 1}</td>
      <td>${names[0]}</td>${scores[0]}${drop(0)}
      <td>${bye ? faded("Bye") : names[1]}</td>${scores[1]}${drop(1)}
      ${scores[2]}${outcome(0)}
    </tr>`;
  }
  return names.map((name, k) => `<tr>
    ${k ? "" : `<td rowspan="${names.length}">${i + 1}</td>`}
    <td>${name}</td>${scores[k]}${drop(k)}${scores[names.length + k]}${outcome(k)}
  </tr>`).join("");
}

/* The wins and ties of a match, in the order of entryOf. */
function scoreCells(rd, m, i) {
  const names = m.players.map(nameOf), wins = names.map(name => `${name} wins`);
  const labels = ev.multiplayer ? [...wins, ...names.map(name => `${name} ties`)] : [...wins, `Ties, ${names.join(" vs ")}`];
  return entryOf(m, ev.multiplayer).map((score, k) => {
    if (!canChange(rd) || names.length === 1) return `<td>${esc(score || (m.result ? 0 : ""))}</td>`;
    return `<td><input class="form-control score" type="text" inputmode="numeric" autocomplete="off" data-match="${i}" data-score="${k}" value="${esc(score)}" aria-label="${esc(labels[k])}"></td>`;
  });
}

/* This column is only there if someone dropped, or still can be marked. */
const showsDrops = rd => canChange(rd) || rd.matches.some(m => dropsIn(m).length);
function dropCell(rd, m, i, k) {
  if (!showsDrops(rd)) return "";
  const player = m.players[k], dropped = dropsIn(m).includes(player);
  if (player === undefined || (!canChange(rd) && !dropped)) return "<td></td>";
  return `<td><input type="checkbox" autocomplete="off" data-match="${i}" data-dropped="${player}" aria-label="${esc(nameOf(player))} dropped"${dropped ? " checked" : ""}${canChange(rd) ? "" : " disabled"}></td>`;
}

/* What to show in a match's result cells: one for a 1v1 match, one for each player in multiplayer. */
function outcomeTexts(m) {
  if (m.result) {
    const outcomes = outcomesOf(m);
    if (ev.multiplayer) return outcomes;
    return [outcomes[0] === "Draw" ? "Draw" : `${nameOf(m.players[outcomes[0] === "Loss" ? 1 : 0])} wins`];
  }
  if (!isSettled(m, ev.multiplayer)) return [ADMIN ? readEntry(entryOf(m, ev.multiplayer), ev.multiplayer).msg : ""];
  const [left] = staying(m);
  if (ev.multiplayer) return m.players.map(i => i === left ? "Bye" : "Dropped");
  return [left === undefined ? "Not played" : `${nameOf(left)} gets a bye`];
}
const outcomeHtml = text => ["Bye", "Dropped"].includes(text) ? faded(text) : esc(text || "");

/* Phones have no room for a 1v1 match's result. What its score doesn't say goes below the table there,
   such as who gets a bye. */
const notesOf = rd => ev.multiplayer ? "" : rd.matches.map((m, i) => m.result ? "" : outcomeTexts(m)[0])
  .map((text, i) => text && `Table ${i + 1}: ${text}.`).filter(Boolean).join("\n");

/* ----- standings ----- */
function standingsHtml() {
  if (!lockedMatches(ev).length) return "";
  const here = stillIn(ev), standings = rankedOf(ev), percent = x => `${(x * 100).toFixed(1)}%`;
  const rows = standings.map(s => `<tr>
    <td>${s.place}</td>
    <td>${nameHtml(s.idx)}${here.includes(s.idx) ? "" : ` <span class="text-nowrap">- ${faded("Dropped")}</span>`}</td>
    <td class="record">${s.wins}-${s.losses}-${s.draws}</td>
    <td>${s.mp}</td><td>${percent(s.omw)}</td><td>${percent(s.gw)}</td><td>${percent(s.ogw)}</td><td>${s.gp}</td>
  </tr>`);
  const table = linedTable(["Place", "Player", `<span class="record">W-L-D</span>`, "MP", "OMW%", "GW%", "OGW%", "GP"], rows.join(""));
  if (!isFinished(ev)) return `<h3>Standings After Round ${ev.roundsData.filter(rd => rd.locked).length}</h3>${table}`;
  const winners = standings.filter(s => s.place === 1).map(s => esc(nameOf(s.idx)));
  return `<h3>Final Standings</h3><p><strong>${winners.length > 1 ? "Tied for First" : "Winner"}: ${winners.join(", ")}</strong></p>${table}`;
}

/* ----- the whole page ----- */
/* People watching see the round being played first. The admin has every round in order. */
function render() {
  const now = ADMIN ? null : openRound();
  $("#event").prop("hidden", false);
  $("#eventName").text([numberOf(ev), ev.format].filter(Boolean).join(" - "));
  $("#seatList").html(seatsHtml());
  $("#nowHost").html(now ? `${roundHtml(now)}<hr>` : "");
  $("#roundsHost").html(ev.roundsData.filter(rd => rd !== now).map(rd => `<hr>${roundHtml(rd)}`).join(""));
  $("#standingsHost").html(standingsHtml());
  updateTop();
  updateTimer();
  if (ADMIN) updateButtons();
}

/* Standings and draft seating share the top of the page. Until a round is finished there are no
   standings, so seating shows without tabs. */
let showSeating = false;
function updateTop() {
  const hasStandings = lockedMatches(ev).length > 0, seating = showSeating || !hasStandings;
  $("#topTabs").prop("hidden", !hasStandings);
  $("#standingsTab").attr("aria-pressed", !seating);
  $("#seatingTab").attr("aria-pressed", seating);
  $("#standingsHost").prop("hidden", seating);
  $("#seatingHost").prop("hidden", !seating);
  fitTables();
}
$("#topTabs").on("click", ".btn", e => {
  showSeating = e.target.id === "seatingTab";
  updateTop();
});

/* ----- round timer ----- */
const limit = () => (ev && ev.minutes) || 0;

/* Firefox on Android can leave a thin line at the edge of what it redraws. There the whole card is
   redrawn with the clock, by changing its color to one that looks the same, to keep that edge off the timer. */
const REDRAWS_CARD = /Android.*Firefox/.test(navigator.userAgent);
function showClock(text) {
  if ($("#clock").text() === text) return;
  $("#clock").text(text);
  if (REDRAWS_CARD) $(".jumbotron").toggleClass("redrawn");
}

function tick() {
  if (!ev || !openRound()) return;
  const { text, over } = clockOf(timer, limit(), Date.now());
  showClock(text);
  $("#timer").toggleClass("over", over);
  $("#timeUp").prop("hidden", !over);
}
setInterval(tick, 200);

/* After anything about the timer or the round changes. */
function updateTimer() {
  const rd = ev && openRound();
  $("#timer").prop("hidden", !rd);
  $("#timerRound").text(rd ? `Round ${rd.num}` : "");
  $("#alarmPart").prop("hidden", !limit());
  if (ADMIN) updateTimerButtons();
  tick();
  setAlarm();
}

/* The alarm is given to the browser's sound system ahead of time, because a page in the background
   can be up to a minute late. Browsers only allow sound after a click or tap on the page. */
let audio = null, ringing = null, alarmOn = ADMIN, awake = null;
const canRing = () => alarmOn && !!audio && audio.state === "running";
function setAlarm() {
  if (ringing) {
    ringing.stop();
    ringing.disconnect();
    ringing = null;
  }
  const wait = ev && openRound() ? alarmIn(timer, limit(), Date.now()) : null;
  if (canRing() && wait !== null) {
    const sound = ringing = ring(audio.currentTime + Math.max(wait, 0), audio.currentTime + wait + ALARM_SECONDS);
    sound.addEventListener("ended", () => { if (ringing === sound) setAlarm(); });
  }
  stayAwake(alarmOn && wait !== null);
  setButton("#alarmBtn", canRing() ? "sound" : "muted", canRing() ? "Turn Off Alarm" : "Turn On Alarm"); // the icon is what it is now
  $("#alarmBtn").toggleClass("inverted", !canRing());
}
function ring(from, until) {
  const sound = audio.createOscillator(), volume = audio.createGain();
  sound.type = "square";
  sound.frequency.value = 880;
  volume.gain.value = 0;
  for (let t = from; t < until; t += 1) { // two beeps each second
    [[0, 0.25], [0.15, 0], [0.25, 0.25], [0.4, 0]].forEach(([after, level]) => volume.gain.setValueAtTime(level, t + after));
  }
  sound.connect(volume).connect(audio.destination);
  sound.start(from);
  sound.stop(until);
  return sound;
}
function allowSound() {
  if (!audio) {
    audio = new (window.AudioContext || window.webkitAudioContext)();
    audio.addEventListener("statechange", setAlarm);
  }
  if (audio.state !== "running") audio.resume();
}
$("#alarmBtn").on("click", e => {
  e.stopPropagation();
  alarmOn = !canRing();
  if (alarmOn) {
    allowSound();
    ring(audio.currentTime + 0.05, audio.currentTime + 0.5); // to hear that it works
  }
  setAlarm();
});
$(document).on("click", () => { if (alarmOn) allowSound(); });

/* A phone that locks its screen can't sound the alarm, so it stays on until then, where it can. */
function stayAwake(wanted) {
  if (!navigator.wakeLock || !!awake === wanted) return;
  if (wanted) {
    awake = navigator.wakeLock.request("screen").catch(() => null);
  } else {
    awake.then(lock => lock && lock.release());
    awake = null;
  }
}
$(document).on("visibilitychange", () => {
  awake = null; // the browser lets the screen turn off again when the page is hidden
  if (!document.hidden && ev) setAlarm();
});

/* ----- the server ----- */
/* Its answer to a request. The status is 0 when there is no connection. */
const ask = (method, data) => new Promise(answer => $.ajax(LIVE_URL, {
  method,
  data: method === "GET" ? data : JSON.stringify(data),
  contentType: "application/json",
  dataType: "json",
  headers: { "X-CSRF-Token": $("meta[name=csrf-token]").attr("content") || "" },
  timeout: 15000,
  complete: response => answer({ status: response.status, body: response.responseJSON })
}));

/* Shows the event as the server has it. */
function show(live) {
  ev = live.state;
  saved = JSON.stringify(ev);
  timer = { ...live.timer, at: Date.now() };
  render();
}

/* Once the event is saved, its own page has everything. */
function leave(body) {
  if (body && body.url) location.assign(body.url);
  else location.reload();
}

/* Asks for the latest version of what this page shows. */
let shown = LIVE;
async function check(isBusy = () => false) {
  if (document.hidden || isBusy()) return;
  const { status, body } = await ask("GET", shown ? { id: shown.id, version: shown.version } : {});
  if (status === 403) return location.reload(); // signed out
  if (status !== 200 || isBusy() || (!body.id && !shown)) return;
  if (!body.id || !shown || body.id !== shown.id) return leave(body);
  if (body.version <= shown.version) return;
  shown.version = body.version;
  show(body);
}
