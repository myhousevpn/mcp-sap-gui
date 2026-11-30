# Getting started

This page takes you from nothing to a first answer from SAP in your AI assistant, with the server installed locally on your Windows PC. It takes about ten minutes once SAP GUI Scripting is allowed.

> **Install from this repository, not from PyPI.** The `mcp-sap-gui` package on PyPI is the upstream project ([kts982/mcp-sap-gui](https://github.com/kts982/mcp-sap-gui)). It does not have this fork's additions: `--auto-save`, the Windows confirmation dialog, SE16N open by default and the SE16N, SPRO and generic transaction guides. A client started with `uvx mcp-sap-gui ... --auto-save` fails with "unrecognized arguments". Use the commands on this page.

## What you need

- **Windows 10 or 11** with **SAP GUI for Windows** installed (8.10 verified, 8.00 works), and SAP Logon running.
- **SAP GUI Scripting allowed**, in your SAP GUI options and on the SAP system. The second one is up to your Basis team: [Preparing SAP](SAP_SETUP.md) has what to ask for.
- **An AI assistant that supports MCP servers** (Claude Code, Claude desktop app, GitHub Copilot, Codex, Cursor, Windsurf, Cline, Gemini CLI, Antigravity, ...). Setup for each: [Clients](CLIENTS.md).

## 1. Install uv

[uv](https://docs.astral.sh/uv/) installs Python and the server for you; nothing else is needed (no separate Python, no git). In PowerShell:

```powershell
winget install --id=astral-sh.uv -e
```

Without winget, use uv's own installer:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
```

Close the terminal and open a new one, so `uv` is on the path. Check it with `uv --version`.

## 2. Install the server

Pick one of the two ways. Both install a program called `mcp-sap-gui.exe` that every MCP client can start.

**A. Straight from GitHub (recommended).** One command, no clone:

```powershell
uv tool install --reinstall "mcp-sap-gui[screenshots,apps] @ https://github.com/myhousevpn/mcp-sap-gui/archive/refs/heads/master.zip"
```

**B. From a local copy of the repository.** For when you want to read or change the code. Clone it (or download the ZIP from GitHub and unpack it), then install from that folder:

```powershell
git clone https://github.com/myhousevpn/mcp-sap-gui.git C:\tools\mcp-sap-gui
cd C:\tools\mcp-sap-gui
uv tool install --reinstall ".[screenshots,apps]"
```

The extras in square brackets: `screenshots` makes screenshots 70-90% smaller, `apps` lets VS Code show the `sap_preview` card. Both are recommended.

## 3. Find the program and check it

```powershell
uv tool dir --bin
```

This prints the folder with the program, normally `C:\Users\<you>\.local\bin`. Check that the server starts:

```powershell
& "$(uv tool dir --bin)\mcp-sap-gui.exe" --help
```

The help lists the options, among them `--auto-save` and `--no-windows-dialog`. If it does, the server is installed.

To start it by name (`mcp-sap-gui`) from any terminal, put that folder on your path once, then sign out of Windows and in again:

```powershell
uv tool update-shell
```

**In the client configuration, use the full path** (`C:\Users\<you>\.local\bin\mcp-sap-gui.exe`). Desktop apps such as the Claude desktop app, Cursor or VS Code do not always see a changed path, and the full path always works. In JSON files write each backslash twice: `"C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe"`.

## 4. Add the server to your assistant

Every client needs the same thing:

```text
Command:   C:\Users\<you>\.local\bin\mcp-sap-gui.exe
Arguments: (none, or options such as --read-only)
Transport: stdio
```

For example, in the Claude Code CLI:

```powershell
claude mcp add sap-gui --scope user -- "$(uv tool dir --bin)\mcp-sap-gui.exe"
```

Ready-made snippets for every client: [Clients](CLIENTS.md). Restart the client (or reload its MCP servers) after adding the server.

## 5. Log on to SAP

Open SAP Logon and log on as usual. The server attaches to the session that is already open, so your password never passes through the assistant. (`sap_connect` can open an SAP Logon entry and take credentials from environment variables, but logging on yourself is the safer way.)

## 6. Ask something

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

Run the install command from step 2 again: `--reinstall` fetches the latest version. With a local copy, run `git pull` in its folder first. Then restart your assistant. What changed: [CHANGELOG](../CHANGELOG.md).

Close every MCP client before you update: a running server keeps its files locked, and the update then fails with "Access is denied".

## Uninstalling

```powershell
uv tool uninstall mcp-sap-gui
```

Then remove the `sap-gui` entry from your clients' configuration.

## If something does not work

[Troubleshooting](TROUBLESHOOTING.md) covers the usual causes: the program not found, SAP Logon not running, scripting not allowed, the tools not showing up in the client, an action that is blocked.
