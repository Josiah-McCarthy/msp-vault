// Service worker: the privileged context. Holds the API token and talks to the vault API.
import { credentialsForPage } from "./origin-match.mjs";

// Keep settings (incl. the API token) out of page-renderer contexts. Content
// scripts run inside web pages; without this they could read chrome.storage.local.
chrome.runtime.onInstalled.addListener(() => {
  chrome.storage.local.setAccessLevel?.({ accessLevel: "TRUSTED_CONTEXTS" });
});

async function settings() {
  return chrome.storage.local.get(["serverUrl", "apiToken"]);
}

async function fetchCredentials() {
  const { serverUrl, apiToken } = await settings();
  if (!serverUrl || !apiToken) return [];
  const res = await fetch(`${serverUrl.replace(/\/$/, "")}/api/v1/autofill`, {
    headers: { Authorization: `Bearer ${apiToken}` }
  });
  if (!res.ok) return [];
  return res.json();
}

// Names/companies/URLs only. Secrets never leave the worker except to autofill
// the exact matching origin.
function withoutSecrets(list) {
  return list.map(({ id, name, company, url }) => ({ id, name, company, url }));
}

async function handle(message, sender) {
  // Only our own content scripts, popup and options page may call in.
  if (!sender || sender.id !== chrome.runtime.id) return { error: "forbidden" };

  switch (message.type) {
    case "credentialsForPage": {
      // Trust the sender's real frame URL, never a URL supplied in the message,
      // and only the top frame (manifest sets all_frames:false as well).
      if (sender.frameId !== 0) return [];
      const pageUrl = sender.url || sender.origin;
      const all = await fetchCredentials();
      return credentialsForPage(all, pageUrl);
    }
    case "listForPopup":
      return withoutSecrets(await fetchCredentials());
    default:
      return { error: "unknown message" };
  }
}

// Only our own extension pages and content scripts. No onMessageExternal:
// external web pages must not be able to reach the vault.
chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  handle(message, sender).then(sendResponse);
  return true;
});
