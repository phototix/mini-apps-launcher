# Demo apps

Ready-to-try demo builds of apps that work with Mini Apps Launcher. Each package is a self-contained zip containing only the files needed to run the app — no accounts, secret keys, settings, logs, or other user data.

| App | Download | Size | Notes |
| --- | --- | --- | --- |
| TOTP Manager | [`totp-manager/TOTP-Manager-demo.zip`](totp-manager/TOTP-Manager-demo.zip) | 10.3 MB | TOTP authenticator with manual URL sync; starts with an empty account list |

Each zip has a matching `.sha256` file next to it for verifying the download.

## TOTP Manager demo

A portable Windows authenticator for any number of TOTP accounts. It stays offline unless you use the manual **Sync** button, and needs no Python installed.

### Try it

1. Download [`TOTP-Manager-demo.zip`](totp-manager/TOTP-Manager-demo.zip).
2. Extract it to a writable folder such as `%USERPROFILE%\Tools\TOTP-Manager`.
   The zip contains `TOTP.exe` and `README.txt` at its root.
3. Run `TOTP.exe`. The account list starts empty because no accounts are bundled.
4. To pull account changes from a cloud feed, click **Sync**, paste the HTTPS JSON URL (for example one ending in `&format=json`), review the New / Update / Local only / Unchanged preview, and click **Apply changes**. Nothing is fetched until you click, and the previous `accounts.json` is backed up as `accounts.json.pre-sync.bak`. The URL may contain a private token; it is kept in memory for the current session only and is never written to disk.
5. Optional — add it to Mini Apps Launcher's `apps.json`:

```json
{
  "id": "totp-demo",
  "name": "TOTP Manager (demo)",
  "path": "%USERPROFILE%\\Tools\\TOTP-Manager\\TOTP.exe",
  "arguments": "",
  "workingDirectory": "%USERPROFILE%\\Tools\\TOTP-Manager",
  "icon": "%USERPROFILE%\\Tools\\TOTP-Manager\\TOTP.exe",
  "category": "Security",
  "runAsAdmin": false,
  "enabled": true,
  "singleInstance": true
}
```

Save `apps.json`, then choose **Reload apps** from the tray menu.

### Verify the download (optional)

```powershell
Get-FileHash .\TOTP-Manager-demo.zip -Algorithm SHA256
Get-Content .\TOTP-Manager-demo.zip.sha256
```

The hashes should match.

### What is not in the zip

- `accounts.json` — TOTP Manager creates this next to `TOTP.exe` the first time you save an account. It stores secret keys in **plain text**.
- `totp.ini` — legacy import file that can also contain secrets.
- Any sync URL/token, user settings, logs, backups, tests, or source files.

The demo starts with an empty account list. If you add real accounts, treat the folder as sensitive: back it up, do not share it, and never commit `accounts.json` to this repository (it is ignored by `.gitignore`).

`TOTP.exe` is unsigned, so Windows SmartScreen may warn on first launch: choose **More info**, then **Run anyway**.

For usage, import format, and storage details, see the `README.txt` inside the zip.

## Adding another demo app

1. Put each demo in its own folder under `demo-apps/<app>/`.
2. Package an allowlist of files into a flat zip (the executable plus its README). Never include account files, config containing secrets, logs, or backups.
3. Add a matching `tools/package-<app>-demo.ps1` packager that stages only allowlisted files, verifies the zip entries and executable hash, and writes a `.sha256` sidecar.
4. Add the app and its instructions to this README.

To rebuild and verify the TOTP demo from a local TOTP build:

```powershell
.\tools\package-totp-demo.ps1
.\tools\package-totp-demo.ps1 -VerifyOnly
```

The packager defaults to `%USERPROFILE%\totp-tool`; pass `-TotpDir` to point it at another checkout.
