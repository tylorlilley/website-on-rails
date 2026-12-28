/* Keeps the text of each dropdown the same as what is ticked in it, and closes it when something
   else is clicked or Escape is pressed. Without this, the dropdowns still open and can be ticked. */
document.querySelectorAll("details.multiselect").forEach(dropdown => {
  const summary = dropdown.querySelector("summary"), text = summary.firstElementChild;
  const show = () => {
    const ticked = [...dropdown.querySelectorAll("input:checked")];
    text.textContent = ticked.length > 1 ? `${ticked.length} selected` : ticked.length ? ticked[0].nextElementSibling.textContent : "All";
    // a season is just its number where its dates don't fit
    if (ticked.length === 1 && summary.scrollWidth > summary.clientWidth) text.textContent = ticked[0].value;
  };
  dropdown.addEventListener("change", show);
  window.addEventListener("pageshow", show); // the browser's back button can bring ticks back
  document.addEventListener("click", e => { if (!dropdown.contains(e.target)) dropdown.open = false; });
  dropdown.addEventListener("focusout", e => { if (e.relatedTarget && !dropdown.contains(e.relatedTarget)) dropdown.open = false; });
  dropdown.addEventListener("keydown", e => {
    if (e.key !== "Escape" || !dropdown.open) return;
    dropdown.open = false;
    summary.focus();
  });
});
