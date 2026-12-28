const { assert, load, run } = require("./test_helper");
const { newTimer, elapsedOf, setRunning, addMinute, clockOf, alarmIn, ALARM_SECONDS } =
  load("tool/_timer.js", ["newTimer", "elapsedOf", "setRunning", "addMinute", "clockOf", "alarmIn", "ALARM_SECONDS"]);

const START = 1.8e12, minutes = n => n * 60000;
const started = setRunning(newTimer(), true, 50, START);
const textAt = (timer, limit, passed) => clockOf(timer, limit, START + passed).text;

run({
  "it counts down from the limit once it is started"() {
    assert.equal(textAt(newTimer(), 50, minutes(9)), "50:00");
    assert.deepEqual([0, 1, 1000, 1001, minutes(49.5), minutes(50) - 1].map(t => textAt(started, 50, t)), ["50:00", "50:00", "49:59", "49:59", "0:30", "0:01"]);
    assert.equal(textAt(started, 90, 0), "90:00");
  },

  "after the limit it counts how far over it is"() {
    assert.deepEqual([-1, 0, 999, 1000, minutes(2)].map(t => clockOf(started, 50, START + minutes(50) + t)),
      [["0:01", false], ["0:00", true], ["0:00", true], ["0:01", true], ["2:00", true]].map(([text, over]) => ({ text, over })));
  },

  "without a limit it only counts up, and there is no alarm"() {
    assert.deepEqual([0, 999, 1000, minutes(75)].map(t => clockOf(started, 0, START + t)), ["0:00", "0:00", "0:01", "75:00"].map(text => ({ text, over: false })));
    assert.equal(alarmIn(started, 0, START + minutes(60)), null);
  },

  "it stops after counting up for 8 hours, even when nobody pauses it"() {
    const hours = n => minutes(60 * n), months = hours(24 * 90);
    assert.deepEqual([[0, hours(8) - 1000], [0, hours(8)], [0, months], [50, months]].map(([limit, passed]) => textAt(started, limit, passed)), ["479:59", "480:00", "480:00", "480:00"]);
    const paused = setRunning(started, false, 50, START + months);
    assert.equal(paused.elapsed, minutes(50) + hours(8));
    assert.equal(textAt(addMinute(paused, 50, START + months), 50, months), "479:00");
    assert.equal(alarmIn(started, 50, START + months), null);
  },

  "pausing keeps the time, and starting goes on from there"() {
    const paused = setRunning(started, false, 50, START + minutes(10)), again = setRunning(paused, true, 50, START + minutes(30));
    assert.equal(textAt(paused, 50, minutes(25)), "40:00");
    assert.equal(textAt(again, 50, minutes(31)), "39:00");
    assert.equal(elapsedOf(again, 50, START + minutes(31)), minutes(11));
  },

  "a minute can be added before, during and after the round"() {
    assert.equal(textAt(addMinute(newTimer(), 50, START), 50, 0), "51:00");
    assert.equal(textAt(addMinute(started, 50, START + minutes(10)), 50, minutes(10)), "41:00");
    const late = addMinute(started, 50, START + minutes(50.5));
    assert.deepEqual(clockOf(late, 50, START + minutes(50.5)), { text: "0:30", over: false });
    assert.equal(alarmIn(late, 50, START + minutes(50.5)), 30);
  },

  "the alarm sounds for 8 seconds from when time is up, unless it is paused"() {
    assert.equal(ALARM_SECONDS, 8);
    assert.equal(alarmIn(started, 50, START), 3000);
    assert.equal(alarmIn(started, 50, START + minutes(50)), 0);
    assert.equal(alarmIn(started, 50, START + minutes(50) + 5000), -5);
    assert.equal(alarmIn(started, 50, START + minutes(50) + ALARM_SECONDS * 1000), null);
    assert.equal(alarmIn(setRunning(started, false, 50, START + minutes(49)), 50, START + minutes(49)), null);
  },
});
