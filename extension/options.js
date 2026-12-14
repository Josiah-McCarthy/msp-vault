const fields = ["serverUrl", "apiToken"];

chrome.storage.local.get(fields).then((saved) => {
  fields.forEach((f) => (document.getElementById(f).value = saved[f] || ""));
});

document.getElementById("save").addEventListener("click", async () => {
  const values = Object.fromEntries(fields.map((f) => [f, document.getElementById(f).value.trim()]));
  await chrome.storage.local.set(values);
  document.getElementById("status").textContent = "Saved";
});
