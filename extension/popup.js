(async function render() {
  const list = document.getElementById("list");
  // Secret-free projection; the popup only shows names.
  const credentials = await chrome.runtime.sendMessage({ type: "listForPopup" });

  if (!Array.isArray(credentials) || credentials.length === 0) {
    list.textContent = "No credentials. Check Settings.";
    return;
  }

  list.replaceChildren();
  for (const c of credentials) {
    const row = document.createElement("div");
    row.className = "cred";
    const name = document.createElement("strong");
    name.textContent = c.name || "";               // textContent, never innerHTML
    const meta = document.createElement("span");
    meta.className = "muted";
    meta.textContent = `${c.company || ""} · ${c.url || ""}`;
    row.append(name, document.createElement("br"), meta);
    list.append(row);
  }
})();
