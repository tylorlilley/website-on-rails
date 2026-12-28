/* ===== Round timer (no page access in this file, so that it can be tested) =====

   A timer is { running, elapsed, at }: it had run for `elapsed` milliseconds at the moment `at`. An
   added minute is a minute less that it has run, so `elapsed` can be negative.

   In all of these, `minutes` is the round's time limit, or 0 without one. A timer that nobody stops
   counts up for 8 hours after its limit. */

const MINUTE = 60000;
const ALARM_SECONDS = 8;
const MOST_OVER = 8 * 60 * MINUTE;

const newTimer = () => ({ running: false, elapsed: 0, at: 0 });
const elapsedOf = (timer, minutes, now) => Math.min(timer.elapsed + (timer.running ? now - timer.at : 0), minutes * MINUTE + MOST_OVER);
const setRunning = (timer, running, minutes, now) => ({ running, elapsed: elapsedOf(timer, minutes, now), at: now });
const addMinute = (timer, minutes, now) => ({ ...timer, elapsed: elapsedOf(timer, minutes, now) - MINUTE, at: now });

/* What the clock shows: the time left in the round, then how far over it is. Without a time limit
   it only counts up. */
function clockOf(timer, minutes, now) {
  const elapsed = elapsedOf(timer, minutes, now), left = minutes * MINUTE - elapsed, over = minutes > 0 && left <= 0;
  const seconds = !minutes ? Math.floor(elapsed / 1000) : over ? Math.floor(-left / 1000) : Math.ceil(left / 1000);
  return { text: `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`, over };
}

/* The seconds until the alarm starts, negative once it has. Null when it won't. */
function alarmIn(timer, minutes, now) {
  if (!timer.running || !minutes) return null;
  const wait = (minutes * MINUTE - elapsedOf(timer, minutes, now)) / 1000;
  return wait > -ALARM_SECONDS ? wait : null;
}
