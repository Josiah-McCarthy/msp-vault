# MSP Vault Autofill (lab extension)

A deliberately vulnerable MV3 password-manager extension that autofills from the MSP Vault API.
Only load it in a separate Chrome profile used for this lab.

## Load it

1. Start the app in your Codespace (`bin/rails server -b 0.0.0.0`).
2. In the Codespace terminal, make port 3000 reachable by the extension for the length of the lab:
   `gh codespace ports visibility 3000:public -c $CODESPACE_NAME`
   Set it back to private when you finish: `gh codespace ports visibility 3000:private -c $CODESPACE_NAME`
3. On your Mac: download the `extension/` folder (or clone the repo), open `chrome://extensions`,
   enable **Developer mode**, click **Load unpacked**, pick the `extension/` folder.
4. Open the extension's **Options**: Server URL is your Codespace port 3000 URL, API token is Acme's seeded token.
5. Note the extension ID shown on `chrome://extensions`. You need it for the attacker pages.

## Attacker pages

Serve them from your Mac:

```
cd extension/attacker
python3 -m http.server 8000
```

- `http://localhost:8000/login.html?...` is a fake sign-in page.
- `http://localhost:8000/steal.html?ext=<extension id>` is a page that talks to the extension.

How to use them is in the Part 2 issue.
