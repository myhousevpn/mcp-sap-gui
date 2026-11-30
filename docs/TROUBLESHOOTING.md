# Troubleshooting

## The SAP tools do not appear in the client

- Restart the client after changing its MCP configuration, or reload its MCP servers. Most clients list the servers and their state: `/mcp` in Claude Code, Copilot CLI and Codex, the MCP view in VS Code.
- Check that the server starts: run `& "$(uv tool dir --bin)\mcp-sap-gui.exe" --help` in PowerShell. If it is not found, install it: [Getting started](GETTING_STARTED.md#1-install-with-one-command).
- Use the **full path** to `mcp-sap-gui.exe` in the client's configuration, with each backslash written twice in JSON. A desktop app that was started before the path changed does not find `mcp-sap-gui` by name.
- Installing behind a proxy: set `HTTPS_PROXY` before running `uv tool install`; with an internal package mirror, point uv at it with `UV_DEFAULT_INDEX`.
- The client's own log says why a server did not start. The Claude desktop app writes `%APPDATA%\Claude\logs\mcp-server-sap-gui.log`.
- A project-level configuration (`.mcp.json`, `.vscode/mcp.json`, `.codex/config.toml`) is only read in a folder the client trusts.

## "unrecognized arguments: --auto-save"

The client starts the `mcp-sap-gui` package from PyPI (for example with `uvx mcp-sap-gui`). That is the upstream project, which does not have this fork's options. Install from this repository and point the client at the installed program: [Getting started](GETTING_STARTED.md#1-install-with-one-command).

## "Access is denied" while installing or updating

A running server holds its files. Close every MCP client (the Claude desktop app from its tray icon), then run the install command again. The installer stops with "The SAP GUI MCP server is running" in that case; `-StopRunning` stops the server for you.

## The installer

- **"running scripts is disabled on this system"**: start it as shown, with `-ExecutionPolicy Bypass` (or double-click `install.cmd`), which applies to that one run only.
- **"is not plain JSON (it may contain comments)"**: the client's configuration file has comments, so the installer left it alone. Add the server by hand: [Clients](CLIENTS.md).
- **A client was not configured**: `-Client auto` only sets up clients whose folder exists on this PC. Name it to set it up anyway, for example `-Client cursor`. The backups of changed files sit next to them (`*.bak-<date>-<time>`).
- **"uv could not be installed"**: install uv by hand ([Getting started](GETTING_STARTED.md#2-or-install-by-hand)), open a new PowerShell window, and run the installer again.

## "Cannot connect to SAP GUI"

- SAP Logon, SAP Business Client or another SAP GUI session has to be running, and you logged on.
- Scripting has to be enabled in SAP GUI: Options → Accessibility & Scripting → Scripting → "Enable scripting".

## "Scripting disabled"

`sap_list_connections` reports such a system with `scripting_disabled: true` and no sessions. The SAP system does not allow scripting: your Basis team sets `sapgui/user_scripting` in `RZ11`. If they will not enable it for everyone, they can enable it for named users only, or read-only: [Preparing SAP](SAP_SETUP.md#where-scripting-is-restricted).

## A save or another change is refused

- **"does not support elicitation"** or **"answered ... without showing a dialog"**: your client cannot show the server's confirmation questions. For a save, the server asks in a Windows Yes/No dialog instead; this error means that dialog could not be shown either (no interactive desktop, or `--no-windows-dialog`). Other confirmation points cannot be approved in such a client. Use a client that shows the questions, or `--auto-save` on a test system: [Clients](CLIENTS.md).
- **The Windows dialog does not appear**: look behind other windows and on the taskbar; it opens on the desktop of the user who runs the client. "Nobody answered the Windows confirmation dialog" means it waited 120 seconds.
- **"declined by user"**: you, or the client, answered no. Nothing was done.
- **"changed before the answer arrived"**: the SAP screen or popup changed while the question was open. Ask again.
- **The client gives up while the question is still open** (Codex, after 60 seconds by default): raise the client's tool timeout, see [Clients](CLIENTS.md#codex-cli).

## The action is blocked

- The server may run with `--read-only`.
- The transaction policy may block the transaction: the error names the active preset. The default preset blocks basis, security and development transactions (`SU01`, `PFCG`, `SE38`, `SE80`, `SM59`, ...); SE16N, SM30, SM34, SPRO and business transactions are open. Allow it in a policy file, or pick another preset, then restart the server; the policy cannot be changed from inside a chat. See [Transaction policy](SECURITY_GUIDE.md#transaction-policy).
- The server may run with `--allowed-transactions`, which allows only the transactions listed.
- **"Function code &SAP_EDIT is refused"**: SE16N's edit mode is always refused. Change the data in the business transaction or in SM30.

## "Element not found"

Element IDs differ between SAP systems, releases and customizing. The assistant should discover them on the screen (`sap_get_screen_elements`) instead of guessing; ask it to look at the screen again.

## SAP Logon exits during a read

A SAP GUI build can fail on the server's one-call reads (`GetObjectTree`). Switch them off per call site with `MCP_SAP_GUI_DISABLE_OBJECT_TREE`, and find the call that fails with `MCP_SAP_GUI_TRACE_FILE`: [Switches for a misbehaving SAP GUI build](SAP_GUI_VERSIONS.md#switches-for-a-misbehaving-sap-gui-build).

## A new release is not picked up

Run the install command from [Getting started](GETTING_STARTED.md#updating) again (`--reinstall` fetches the latest version), then restart the client.
