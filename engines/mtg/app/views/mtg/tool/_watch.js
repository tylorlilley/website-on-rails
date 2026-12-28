/* ===== Watching the event, or waiting for one to start ===== */
if (LIVE) show(LIVE);
setInterval(check, CHECK_EVERY);
$(document).on("visibilitychange", () => check());
