const { assert, load, run } = require("./test_helper");

/* Just enough of a table for the sorting code. A cell is its text, or [text, value to sort by].
   A heading that starts with "-" sorts from the highest first. */
const tableOf = (headings, rows, grouped = false) => {
  const clicks = [];
  const parent = items => ({ items, append(...moved) { this.items = [...this.items.filter(item => !moved.includes(item)), ...moved]; } });
  const cells = row => row.map(cell => [].concat(cell)).map(([textContent, value]) => ({ textContent, dataset: value === undefined ? {} : { value } }));
  const heads = headings.map(name => {
    const attributes = {};
    return { dataset: name.startsWith("-") ? { highestFirst: "" } : {}, attributes, getAttribute: key => attributes[key] || null,
      setAttribute(key, value) { attributes[key] = value; }, removeAttribute(key) { delete attributes[key]; },
      firstElementChild: { addEventListener: (_, click) => clicks.push(click) } };
  });
  const lines = rows.map(row => ({ cells: cells(row) }));
  const holder = parent(grouped ? lines.map(line => ({ rows: [line, { cells: cells(["details"]) }] })) : lines);
  const table = { dataset: grouped ? { grouped: "" } : {}, tHead: { rows: [{ cells: heads }] } };
  if (grouped) {
    Object.defineProperty(table, "tBodies", { get: () => holder.items });
    table.append = (...moved) => holder.append(...moved);
  } else {
    Object.defineProperty(holder, "rows", { get: () => holder.items });
    table.tBodies = [holder];
  }
  load("_sort.js", [], { document: { querySelectorAll: () => [table] } });
  const first = () => holder.items.map(item => (grouped ? item.rows[0] : item).cells[0].textContent.trim());
  return { click: column => { clicks[column](); return first(); }, sorted: () => heads.map(head => head.attributes["aria-sort"]), holder };
};

run({
  "clicking a heading sorts by it, and clicking again turns it around"() {
    const table = tableOf(["Name", "-Points"], [["Bo", "9"], ["Al", "10"], ["Cy", "2"]]);
    assert.deepEqual(table.click(0), ["Al", "Bo", "Cy"]);
    assert.deepEqual(table.sorted(), ["ascending", undefined]);
    assert.deepEqual(table.click(0), ["Cy", "Bo", "Al"]);
    assert.deepEqual(table.click(1), ["Al", "Bo", "Cy"]);
    assert.deepEqual(table.sorted(), [undefined, "descending"]);
    assert.deepEqual(table.click(1), ["Cy", "Bo", "Al"]);
  },

  "equal rows stay in the order they started in, both ways"() {
    const table = tableOf(["Name", "-Points"], [["Bo", "3"], ["Al", "3"], ["Cy", "4"]]);
    assert.deepEqual(table.click(1), ["Cy", "Bo", "Al"]);
    assert.deepEqual(table.click(1), ["Bo", "Al", "Cy"]);
  },

  "empty cells go last, both ways"() {
    const table = tableOf(["Name", "Deck"], [["Bo", ["--", ""]], ["Al", ["WR", "WR"]], ["Cy", "  "], ["Di", ["BG", "BG"]]]);
    assert.deepEqual(table.click(1), ["Di", "Al", "Bo", "Cy"]);
    assert.deepEqual(table.click(1), ["Al", "Di", "Bo", "Cy"]);
  },

  "a cell's own value is used instead of its text"() {
    const table = tableOf(["Name", "-Record"], [["Bo", ["2-1-0", "2 999 0"]], ["Al", ["2-0-0*", "2 1000 0"]], ["Cy", ["10-9-0", "10 991 0"]]]);
    assert.deepEqual(table.click(1), ["Cy", "Al", "Bo"]);
  },

  "rows in a group move together"() {
    const table = tableOf(["Name", "-Matches"], [["Bo", "1"], ["Al", "12"]], true);
    assert.deepEqual(table.click(1), ["Al", "Bo"]);
    assert.ok(table.holder.items.every(group => group.rows.length === 2));
    const one = tableOf(["Name", "-Matches"], [["Bo", "1"]], true);
    assert.deepEqual(one.click(1), ["Bo"]);
    assert.equal(one.holder.items[0].rows[1].cells[0].textContent, "details");
  },
});
