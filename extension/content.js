// Runs in the top frame of pages and fills a login form only when a stored
// credential's origin exactly matches this page (decided in the service worker).

(async function autofill() {
  const passwordField = document.querySelector('input[type="password"]');
  if (!passwordField) return;

  // No pageUrl is sent: the worker uses the message sender's real origin, so a
  // page cannot lie about who it is.
  const matches = await chrome.runtime.sendMessage({ type: "credentialsForPage" });
  if (!Array.isArray(matches) || matches.length === 0) return;

  const credential = matches[0];
  const form = passwordField.form || document;
  const userField = form.querySelector(
    'input[type="email"], input[type="text"], input[name*="user" i], input[name*="login" i]'
  );

  if (userField) userField.value = credential.username || "";
  passwordField.value = credential.secret || "";
  passwordField.dispatchEvent(new Event("input", { bubbles: true }));
})();
