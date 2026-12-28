/* Sorts a table by the heading that is clicked, and the other way when it is clicked again.
   Rows that are equal in that column stay in the order they started in, and empty ones go last. */
document.querySelectorAll("table.sortable").forEach(table => {
  const headings = [...table.tHead.rows[0].cells];
  // In a grouped table, each group is sorted by its first row and keeps its other rows.
  const grouped = "grouped" in table.dataset;
  const parent = grouped ? table : table.tBodies[0], items = [...(grouped ? table.tBodies : parent.rows)];
  const valueOf = (item, column) => {
    const cell = (grouped ? item.rows[0] : item).cells[column];
    return (cell.dataset.value ?? cell.textContent).trim();
  };

  headings.forEach((heading, column) => heading.firstElementChild.addEventListener("click", () => {
    const now = heading.getAttribute("aria-sort");
    const up = now ? now === "descending" : !("highestFirst" in heading.dataset);
    headings.forEach(other => other.removeAttribute("aria-sort"));
    heading.setAttribute("aria-sort", up ? "ascending" : "descending");
    parent.append(...[...items].sort((a, b) => {
      const [x, y] = [valueOf(a, column), valueOf(b, column)];
      if (!x || !y) return !x - !y;
      return x.localeCompare(y, undefined, { numeric: true }) * (up ? 1 : -1);
    }));
  }));
});
