const fields = ["serverUrl", "apiToken"];

chrome.storage.local.get(fields).then((saved) => {
  fields.forEach((f) => (document.getElementById(f).value = saved[f] || ""));
});

function validServerUrl(raw) {
  try {
    const u = new URL(raw);
    return u.protocol === "https:" || (u.protocol === "http:" && u.hostname === "localhost");
  } catch {
    return false;
  }
}

document.getElementById("save").addEventListener("click", async () => {
  const values = Object.fromEntries(fields.map((f) => [f, document.getElementById(f).value.trim()]));
  if (!validServerUrl(values.serverUrl)) {
    document.getElementById("status").textContent = "Server URL must be https (or http://localhost).";
    return;
  }
  await chrome.storage.local.set(values);
  document.getElementById("status").textContent = "Saved";
});
