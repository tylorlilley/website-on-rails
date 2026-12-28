const { assert, load, run } = require("./test_helper");

/* A table's text is normally 20px, and the table can't be narrower than `letters` times its text and
   9px of lines. */
const tableOf = (width, letters) => {
  const table = { style: { fontSize: "" }, text: () => parseFloat(table.style.fontSize || 20), least: () => table.text() * letters + 9 };
  table.parentElement = { clientWidth: width, get scrollWidth() { return Math.round(Math.max(this.clientWidth, table.least())); } };
  return table;
};

/* Just enough of a page for the code, with a table for each number of letters. */
const pageOf = (width, letters = [30], isEvent = false) => {
  const on = {}, listen = (event, act) => { on[event] = act; }, tables = letters.map(number => tableOf(width, number));
  load("_fit.js", [], { document: { querySelectorAll: () => tables, querySelector: () => isEvent ? {} : null, fonts: { addEventListener: listen } },
    window: { addEventListener: listen }, getComputedStyle: table => ({ fontSize: `${table.text()}px` }) });
  return { tables, table: tables[0], box: tables[0].parentElement, on };
};

run({
  "a table that fits keeps its size"() {
    assert.equal(pageOf(609).table.style.fontSize, "");
    assert.equal(pageOf(1200).table.style.fontSize, "");
  },

  "a table that is too wide shrinks just enough to fit"() {
    [600, 500, 300, 200].forEach(width => {
      const { table, box } = pageOf(width);
      assert.equal(box.scrollWidth, width);
      assert.ok(table.least() > width * 0.98, `${table.least()} is much less than ${width}`);
    });
  },

  "an event's tables all get the size of the smallest one, and other tables their own"() {
    const sizes = isEvent => pageOf(609, [30, 40, 35], isEvent).tables.map(table => table.text()), smallest = sizes(false)[1];
    assert.deepEqual(sizes(false).map(size => size > smallest), [true, false, true]);
    assert.deepEqual(sizes(true), [smallest, smallest, smallest]);
  },

  "it follows the window's size, both ways"() {
    const { table, box, on } = pageOf(400), small = table.text();
    box.clientWidth = 300;
    on.resize();
    assert.ok(table.text() < small);
    assert.equal(box.scrollWidth, 300);
    box.clientWidth = 700;
    on.resize();
    assert.equal(table.style.fontSize, "");
  },

  "it fits again when the site's font loads"() {
    const { table, box, on } = pageOf(609);
    table.least = () => table.text() * 35 + 9;
    on.loadingdone();
    assert.equal(box.scrollWidth, 609);
  },
});
