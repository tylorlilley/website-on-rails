/* Shrinks the text of each table that is wider than the page until it fits, and does it again when
   the window changes size. Without this, such a table scrolls sideways instead. An event's tables
   all get the size of the smallest one, so that its rounds match its standings. */
function fitTables() {
  const tables = [...document.querySelectorAll(".mtg .table-responsive > .table")], smallest = Math.min(...tables.map(fitTable));
  if (!document.querySelector("#mtg-draft-event, #mtg-draft-tool")) return;
  tables.forEach(table => { table.style.fontSize = `${smallest}px`; });
}

/* Returns the size of the table's text. */
function fitTable(table) {
  const box = table.parentElement, size = () => parseFloat(getComputedStyle(table).fontSize);
  table.style.fontSize = "";
  // The table's lines don't shrink with its text, so it can take more than one try.
  for (let tries = 0; tries < 5 && box.scrollWidth > box.clientWidth; tries++) {
    table.style.fontSize = `${size() * box.clientWidth / box.scrollWidth}px`;
  }
  return size();
}
fitTables();
window.addEventListener("resize", fitTables);
document.fonts.addEventListener("loadingdone", fitTables); // text changes width when the site's font loads
