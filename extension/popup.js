(async function render() {
  const list = document.getElementById("list");
  const credentials = await chrome.runtime.sendMessage({ type: "allCredentials" });

  if (!credentials || credentials.length === 0) {
    list.textContent = "No credentials. Check Settings.";
    return;
  }

  list.innerHTML = credentials
    .map((c) => `<div class="cred"><strong>${c.name}</strong><br><span class="muted">${c.company} &middot; ${c.url}</span></div>`)
    .join("");
})();
