const { assert, load, run } = require("./test_helper");
const { newSender, problemOf } = load("tool/_submit.js", ["newSender", "problemOf"]);

/* A sender for version 1 of event 7, with what it sent. `answers` are what the server says, in order. */
function setUp(...answers) {
  const sent = [];
  return { sent, sender: newSender({ live: { id: 7, version: 1 }, request: async data => { sent.push(data); return answers.shift(); } }) };
}
const ok = version => ({ status: 200, body: { id: 7, version } });

run({
  async "each submit is based on the version before it"() {
    const { sender, sent } = setUp(ok(2), ok(3));
    assert.deepEqual(await sender.submit({ state: "a" }), ok(2));
    await sender.submit({ running: true, elapsed: 5 });
    assert.deepEqual(sent, [{ id: 7, version: 1, state: "a" }, { id: 7, version: 2, running: true, elapsed: 5 }]);
  },

  async "a second click while it is sending does nothing"() {
    const { sender, sent } = setUp(ok(2), ok(3));
    const [first, second] = await Promise.all([sender.submit({ state: "a" }), sender.submit({ state: "a" })]);
    assert.deepEqual([first, second, sent.length], [ok(2), null, 1]);
    assert.deepEqual(await sender.submit({ state: "b" }), ok(3));
  },

  async "what didn't arrive isn't sent again by itself"() {
    const { sender, sent } = setUp({ status: 0, body: null }, ok(2));
    assert.equal((await sender.submit({ state: "a" })).status, 0);
    assert.equal(sent.length, 1);
    await sender.submit({ state: "b" });
    assert.deepEqual(sent[1], { id: 7, version: 1, state: "b" });
  },

  async "after an old page is refused, the next submit is based on the latest version"() {
    const { sender, sent } = setUp({ status: 409, body: { id: 7, version: 5, state: {} } }, ok(6));
    await sender.submit({ state: "a" });
    await sender.submit({ state: "b" });
    assert.equal(sent[1].version, 5);
  },

  "every problem has its own message"() {
    const messages = [0, 403, 409, 500].map(problemOf);
    assert.equal(new Set(messages).size, 4);
    messages.forEach(text => assert.match(text, /^Nothing was saved, because .*\.$/));
    assert.equal(problemOf(422), problemOf(403));
  },
});
