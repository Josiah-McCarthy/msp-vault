// Runs in every page. Finds login forms and fills them.

(async function autofill() {
  const passwordField = document.querySelector('input[type="password"]');
  if (!passwordField) return;

  const matches = await chrome.runtime.sendMessage({
    type: "credentialsForPage",
    pageUrl: window.location.href
  });
  if (!matches || matches.length === 0) return;

  const credential = matches[0];
  const form = passwordField.form || document;
  const userField = form.querySelector(
    'input[type="email"], input[type="text"], input[name*="user" i], input[name*="login" i]'
  );

  if (userField) userField.value = credential.username || "";
  passwordField.value = credential.secret || "";

  // Let the page know so its own validation runs.
  passwordField.dispatchEvent(new Event("input", { bubbles: true }));
})();
