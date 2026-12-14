// Decides which stored credential may be autofilled on a given page.
//
// SECURITY: a password must only be offered to the exact origin it belongs to.
// Origin = scheme + host + port. Anything looser (substring, host-only, or
// trusting a path/query/fragment) lets a look-alike or attacker page harvest it.

export function originMatches(credentialUrl, pageUrl) {
  let cred, page;
  try {
    cred = new URL(credentialUrl);
    page = new URL(pageUrl);
  } catch {
    return false;
  }
  // Only ever autofill real web pages, and only from web credentials.
  const web = (u) => u.protocol === "https:" || u.protocol === "http:";
  if (!web(cred) || !web(page)) return false;
  // Exact origin match. This also blocks http->https downgrades, since the
  // scheme is part of the origin.
  return cred.origin !== "null" && cred.origin === page.origin;
}

export function credentialsForPage(credentials, pageUrl) {
  return (credentials || []).filter((c) => originMatches(c.url, pageUrl));
}
