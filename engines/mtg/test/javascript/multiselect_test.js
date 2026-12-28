const { assert, load, run } = require("./test_helper");

/* Just enough of a dropdown for its code. */
const dropdownOf = (...names) => {
  const on = {}, outside = {}, listenIn = target => (event, act) => { target[event] = act; };
  const boxes = names.map(textContent => ({ checked: false, nextElementSibling: { textContent } }));
  const text = { textContent: "All" }, summary = { firstElementChild: text, focused: false, focus() { this.focused = true; } };
  const dropdown = { open: true, querySelector: () => summary, querySelectorAll: () => boxes.filter(box => box.checked),
    contains: element => element === summary || boxes.includes(element), addEventListener: listenIn(on) };
  load("_multiselect.js", [], { document: { querySelectorAll: () => [dropdown], addEventListener: listenIn(outside) }, window: { addEventListener: listenIn(outside) } });
  const tick = (...ticked) => {
    boxes.forEach((box, i) => { box.checked = ticked.includes(i); });
    on.change();
    return text.textContent;
  };
  return { dropdown, summary, boxes, on, outside, tick, text };
};

run({
  "its text says what is ticked"() {
    const { tick } = dropdownOf("Kaldheim", "Dominaria", "Time Spiral");
    assert.equal(tick(1), "Dominaria");
    assert.equal(tick(0, 2), "2 selected");
    assert.equal(tick(0, 1, 2), "3 selected");
    assert.equal(tick(), "All");
  },

  "a season is just its number where its dates don't fit"() {
    const { tick, summary, boxes } = dropdownOf("5 (Jan 2020 - Mar 2020)");
    boxes[0].value = "5";
    Object.assign(summary, { scrollWidth: 200, clientWidth: 100 });
    assert.equal(tick(0), "5");
    summary.clientWidth = 200;
    assert.equal(tick(0), "5 (Jan 2020 - Mar 2020)");
  },

  "its text is right after going back to the page"() {
    const { boxes, outside, text } = dropdownOf("Kaldheim", "Dominaria");
    boxes[0].checked = true;
    outside.pageshow();
    assert.equal(text.textContent, "Kaldheim");
  },

  "clicking or moving somewhere else closes it, but ticking doesn't"() {
    const { dropdown, boxes, on, outside } = dropdownOf("Kaldheim");
    outside.click({ target: boxes[0] });
    on.focusout({ relatedTarget: boxes[0] });
    on.focusout({ relatedTarget: null });
    assert.equal(dropdown.open, true);
    outside.click({ target: {} });
    assert.equal(dropdown.open, false);
    dropdown.open = true;
    on.focusout({ relatedTarget: {} });
    assert.equal(dropdown.open, false);
  },

  "Escape closes it and goes back to its button"() {
    const { dropdown, summary, on } = dropdownOf("Kaldheim");
    on.keydown({ key: "a" });
    assert.equal(dropdown.open, true);
    on.keydown({ key: "Escape" });
    assert.deepEqual([dropdown.open, summary.focused], [false, true]);
  },
});
