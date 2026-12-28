/* ===== Submitting changes to the server (no page access in this file, so that it can be tested) =====

   Each submit either reaches the server or says why it didn't. Nothing is kept or tried again.

   - `live` is the { id, version } that this page's event is based on.
   - `request` sends a change and returns { status, body }. Its status is 0 when there is no connection.
   - `submit` returns that answer, or nothing for a second click while the first is on its way. */
function newSender({ live, request }) {
  const sender = { id: live.id, version: live.version, sending: false };
  sender.submit = async change => {
    if (sender.sending) return null;
    sender.sending = true;
    const answer = await request({ id: sender.id, version: sender.version, ...change });
    sender.sending = false;
    if (answer.body && answer.body.version) sender.version = answer.body.version; // the latest one, even when it was refused
    return answer;
  };
  return sender;
}

function problemOf(status) {
  if (status === 0) return "Nothing was saved, because there is no connection.";
  if (status === 403 || status === 422) return "Nothing was saved, because you're signed out. Reload this page and sign in again.";
  if (status === 409) return "Nothing was saved, because this page was out of date. It now shows the latest version.";
  return "Nothing was saved, because of a problem on the server.";
}
