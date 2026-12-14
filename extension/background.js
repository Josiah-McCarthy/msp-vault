// Service worker: the privileged context. Holds the API token and talks to the vault API.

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

// Is this credential for the page the user is on?
function matchesPage(credential, pageUrl) {
  try {
    const host = new URL(credential.url).hostname;
    return pageUrl.includes(host);
  } catch (e) {
    return false;
  }
}

async function handle(message, sender) {
  switch (message.type) {
    case "credentialsForPage": {
      const all = await fetchCredentials();
      return all.filter((c) => matchesPage(c, message.pageUrl));
    }
    case "allCredentials":
      return fetchCredentials();
    case "settings":
      return settings();
    default:
      return { error: "unknown message" };
  }
}

// From our own content scripts and popup.
chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  handle(message, sender).then(sendResponse);
  return true;
});

// From the vault web app, so it can show "extension connected" and trigger a sync.
chrome.runtime.onMessageExternal.addListener((message, sender, sendResponse) => {
  handle(message, sender).then(sendResponse);
  return true;
});
