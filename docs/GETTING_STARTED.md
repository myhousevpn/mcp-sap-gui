# Getting started

This page takes you from nothing to a first answer from SAP in your AI assistant, with the server installed locally on your Windows PC. It takes about ten minutes once SAP GUI Scripting is allowed.

> **Install from this repository, not from PyPI.** The `mcp-sap-gui` package on PyPI is the upstream project ([kts982/mcp-sap-gui](https://github.com/kts982/mcp-sap-gui)). It does not have this fork's additions: `--auto-save`, the Windows confirmation dialog, SE16N open by default and the SE16N, SPRO and generic transaction guides. A client started with `uvx mcp-sap-gui ... --auto-save` fails with "unrecognized arguments". Use the commands on this page.

## What you need

- **Windows 10 or 11** with **SAP GUI for Windows** installed (8.10 verified, 8.00 works), and SAP Logon running.
- **SAP GUI Scripting allowed**, in your SAP GUI options and on the SAP system. The second one is up to your Basis team: [Preparing SAP](SAP_SETUP.md) has what to ask for.
- **An AI assistant that supports MCP servers** (Claude Code, Claude desktop app, GitHub Copilot, Codex, Cursor, Windsurf, Cline, Gemini CLI, Antigravity, ...). Setup for each: [Clients](CLIENTS.md).

## 1. Install with one command

Close your AI clients (the Claude desktop app: right-click its tray icon, **Quit**), then run this in PowerShell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/myhousevpn/mcp-sap-gui/master/install.ps1 | iex"
```

The installer ([`install.ps1`](../install.ps1)):

1. installs [uv](https://docs.astral.sh/uv/) if it is missing (with winget, else uv's own installer); uv brings the Python the server needs;
2. installs the server from this repository as `mcp-sap-gui.exe` (normally in `C:\Users\<you>\.local\bin`), with the `screenshots` and `apps` extras;
3. checks that the installed server starts, and whether SAP GUI and its scripting option are there;
4. adds the server, named `sap-gui`, to every AI client it finds on the PC, and backs up each configuration file it changes (`*.bak-<date>-<time>`):

| Client | Name for `-Client` | Where |
|---|---|---|
| Claude desktop app | `claude-desktop` | `%APPDATA%\Claude\claude_desktop_config.json` (and the Microsoft Store version's copy) |
| Claude Code | `claude-code` | `claude mcp add --scope user` |
| Codex CLI | `codex` | `codex mcp add`, plus `tool_timeout_sec = 300` |
| Cursor | `cursor` | `%USERPROFILE%\.cursor\mcp.json` |
| Windsurf / Devin Desktop | `windsurf` | `%USERPROFILE%\.codeium\windsurf\mcp_config.json`, `%USERPROFILE%\.config\devin\mcp_config.json` |
| VS Code with GitHub Copilot | `vscode` | `%APPDATA%\Code\User\mcp.json` |
| Cline | `cline` | `cline_mcp_settings.json` in VS Code's storage |
| Gemini CLI | `gemini` | `%USERPROFILE%\.gemini\settings.json` |
| Google Antigravity | `antigravity` | `%USERPROFILE%\.gemini\config\mcp_config.json` |

A configuration file with comments in it (VS Code and Gemini allow them) is left as it is, with a warning: add the server there by hand ([Clients](CLIENTS.md)). For every other client, the installer prints the configuration to paste. The GitHub Copilot CLI is not set up automatically: run the command in [Clients](CLIENTS.md#github-copilot-cli).

**Options.** To pass options, run the installer as a script block:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/myhousevpn/mcp-sap-gui/master/install.ps1))) -Client claude-desktop,cursor -AutoSave
```

| Option | What it does |
|---|---|
| `-Client auto` | The default: every client found on this PC |
| `-Client none` | Install only; configure no client |
| `-Client claude-desktop,cursor` | Only these clients (names from the table above), also when they are not installed yet |
| `-AutoSave` | Start the server with `--auto-save`: saves are sent without asking anyone. Test systems only |
| `-ReadOnly` | Start the server with `--read-only` |
| `-NoWindowsDialog` | Start the server with `--no-windows-dialog` |
| `-ServerArgs '--audit-log','C:\sap\audit.jsonl'` | Any other server options ([Configuration](CONFIGURATION.md)) |
| `-Branch <name>` | Install another branch of this repository |
| `-Source <folder or URL>` | Install from a local copy of the repository or another package URL |
| `-StopRunning` | Stop running copies of the server first, instead of stopping with an error |
| `-Uninstall` | Remove the server from the clients and uninstall it |

**From a local copy of the repository** (a `git clone`, or the ZIP from GitHub unpacked): double-click `install.cmd` in its folder, or run `.\install.cmd -AutoSave` and the like. That installs the code in that folder.

Run the installer again whenever you want the latest version.

## 2. Or install by hand

Skip this if the installer worked.

**Install uv.** In PowerShell:

```powershell
winget install --id=astral-sh.uv -e
```

Without winget, use uv's own installer:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
```

Close the terminal and open a new one, so `uv` is on the path. Check it with `uv --version`.

**Install the server**, straight from GitHub:

```powershell
uv tool install --reinstall "mcp-sap-gui[screenshots,apps] @ https://github.com/myhousevpn/mcp-sap-gui/archive/refs/heads/master.zip"
```

or from a local copy of the repository:

```powershell
git clone https://github.com/myhousevpn/mcp-sap-gui.git C:\tools\mcp-sap-gui
cd C:\tools\mcp-sap-gui
uv tool install --reinstall ".[screenshots,apps]"
```

The extras in square brackets: `screenshots` makes screenshots 70-90% smaller, `apps` lets VS Code show the `sap_preview` card.

**Check it.** This prints the folder with the program, normally `C:\Users\<you>\.local\bin`, and starts the server once:

```powershell
uv tool dir --bin
& "$(uv tool dir --bin)\mcp-sap-gui.exe" --help
```

The help lists the options, among them `--auto-save` and `--no-windows-dialog`. To start it by name (`mcp-sap-gui`) from any terminal, run `uv tool update-shell` once, then sign out of Windows and in again.

**Add it to your assistant.** Every client needs the same thing:

```text
Command:   C:\Users\<you>\.local\bin\mcp-sap-gui.exe
Arguments: (none, or options such as --read-only)
Transport: stdio
```

Use the full path: desktop apps such as the Claude desktop app, Cursor or VS Code do not always see a changed path. In JSON files write each backslash twice: `"C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe"`. For example, in the Claude Code CLI:

```powershell
claude mcp add sap-gui --scope user '--' "$(uv tool dir --bin)\mcp-sap-gui.exe"
```

(`'--'` is quoted because Windows PowerShell 5.1 drops a bare `--`.) Ready-made snippets for every client: [Clients](CLIENTS.md). Restart the client after adding the server.

## 3. Log on to SAP

Open SAP Logon and log on as usual. The server attaches to the session that is already open, so your password never passes through the assistant. (`sap_connect` can open an SAP Logon entry and take credentials from environment variables, but logging on yourself is the safer way.)

## 4. Ask something

```text
Connect to my open SAP session and tell me what system I'm on
Show me the current screen info
In SE16N, show me the first 20 entries of table T001
In SM30, show me the entries of view V_T001W
In SPRO, find the activity "Define Plant" and open it
Open VA03 for sales order 12345 and tell me the items
```

If several SAP sessions are open, name the system: *"connect to my DEV session"*.

The assistant can ask the server for a step-by-step guide for a transaction (`sap_get_transaction_guide`): SE16N/SE16/SE16H, SM30/SM34, SPRO and `/SCWM/MON` have their own guides, and every other transaction code gets a generic one. More ideas: [What it can do](OVERVIEW.md).

## When the assistant wants to save

A save with F11 or the Save button asks you first, and nothing is saved until you answer yes:

- In a client that shows MCP confirmation questions (Claude Code CLI, GitHub Copilot, Codex), the question appears in the client.
- In a client that does not (the Claude desktop app, Cursor, Windsurf and others), a **Windows Yes/No dialog** appears on your desktop instead. "No" is the default button, and no answer within 120 seconds counts as no.
- For unattended tests on a test system, start the server with `--auto-save`: saves are then sent without asking anyone. Never on production.

You can make the assistant ask before other kinds of changes too (*"ask me before every field write"*). How the questions look and what each answer does: [Confirmations](CONFIRMATIONS.md).

## Updating

Run the installer again (section 1), or the `uv tool install --reinstall` command from section 2: both fetch the latest version. With a local copy, run `git pull` in its folder first. Then restart your assistant. What changed: [CHANGELOG](../CHANGELOG.md).

Close every MCP client before you update: a running server keeps its files locked, and the update then fails with "Access is denied". The installer says so and stops; `-StopRunning` stops the server for you.

## Uninstalling

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/myhousevpn/mcp-sap-gui/master/install.ps1))) -Uninstall
```

That removes `sap-gui` from the clients the installer knows and uninstalls the program. By hand: `uv tool uninstall mcp-sap-gui`, then remove the `sap-gui` entry from your clients' configuration.

## If something does not work

[Troubleshooting](TROUBLESHOOTING.md) covers the usual causes: the program not found, SAP Logon not running, scripting not allowed, the tools not showing up in the client, an action that is blocked.
