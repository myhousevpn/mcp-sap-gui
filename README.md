# MCP SAP GUI Server

<!-- mcp-name: io.github.kts982/mcp-sap-gui -->

An [MCP](https://modelcontextprotocol.io/) server that lets AI assistants work in **SAP GUI for Windows**: ask in plain language, and the assistant reads screens and tables, fills in fields, runs transactions and handles popups, through SAP's own Scripting API. A save with F11 or the Save button waits for your yes ([what asks](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CONFIRMATIONS.md)).

It works with any MCP client that can start a local server: Claude Code, the Claude desktop app, GitHub Copilot, Codex, Cursor, Windsurf, Cline, Gemini CLI, Google Antigravity and others.

This repository is a fork of [kts982/mcp-sap-gui](https://github.com/kts982/mcp-sap-gui). It adds `--auto-save` for unattended tests, a Windows Yes/No dialog for saves in clients that cannot show the server's questions, SE16N open by default (display only), and guides for SE16N, SPRO and any other transaction. **Install it from this repository** (below), not from PyPI: the PyPI package is the upstream project.

<img src="https://raw.githubusercontent.com/myhousevpn/mcp-sap-gui/master/docs/images/sap-preview-card.png" alt="sap_preview card in VS Code Copilot Chat: the SAP screen and the values about to be written" width="640">

## What it does

- **Looks things up:** display transactions, fields, ALV grids, table controls, classic report lists and trees, read in full however long they are.
- **Fills in and changes:** fields, checkboxes, dropdowns, whole forms, table cells, F4 value help, table maintenance and IMG activities.
- **Navigates:** any transaction (SE16N, SM30, SM34, SPRO, VA03, ME23N, ...), buttons, function keys, menus, tabs, SPRO and other trees.
- **Handles popups**, recognising questions, warnings, F4 lists and SAP messages in any logon language.
- **Shows before it saves:** a preview of the screen and the values about to be written, and screenshots on request.

More, with example prompts and clear limitations: [What it can do](docs/OVERVIEW.md).

**Recommended for** end-to-end testing (UAT, functional testing), simple configuration work, and assisted SAP GUI flows. Not intended as fully unattended production automation.

## Requirements

- Windows with SAP GUI for Windows (8.10 verified, 8.00 works; [SAP GUI versions](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/SAP_GUI_VERSIONS.md)), and SAP Logon running.
- SAP GUI Scripting allowed in SAP GUI and on the SAP system: [Preparing SAP](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/SAP_SETUP.md).
- [uv](https://docs.astral.sh/uv/), which installs the server (and the Python it needs).
- An MCP client.

## Quick start

On the Windows PC with SAP GUI, close your AI clients, then run in PowerShell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/myhousevpn/mcp-sap-gui/master/install.ps1 | iex"
```

The installer ([install.ps1](https://github.com/myhousevpn/mcp-sap-gui/blob/master/install.ps1)) installs uv if needed, installs the server as `mcp-sap-gui.exe`, checks that it starts, and adds it to the AI clients it finds: the Claude desktop app, Claude Code, Codex, Cursor, Windsurf, VS Code, Cline, Gemini CLI and Google Antigravity. It backs up every configuration file it changes. In a local copy of the repository, double-click `install.cmd` instead.

Then restart your client, log on to SAP in SAP Logon, and ask: *"Connect to my open SAP session and tell me what system I'm on."*

Options (`-AutoSave`, `-ReadOnly`, `-Client`, `-Uninstall`, ...), installing by hand, updating: [Getting started](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/GETTING_STARTED.md). Setting up a client by hand: [Clients](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CLIENTS.md).

## Safety

- **Saves wait for your yes.** F11, the Save button and popup answers that may save ask first: in the client when it shows MCP confirmation questions, otherwise in a native Windows Yes/No dialog ("No" is the default; no answer in 120 seconds is no). `--auto-save` turns this off for unattended tests on test systems: [Confirmations](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CONFIRMATIONS.md).
- **A transaction policy** decides which transactions the assistant may start; read-only mode and profiles limit it further. SE16N is open for display; its edit mode (`&SAP_EDIT`) is always refused.
- **An audit log** records every call, question and answer.
- **Everything runs as the logged-on SAP user**, under that user's authorizations, which remain the real boundary.

Details for admins, Basis and security teams: [Security guide](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/SECURITY_GUIDE.md).

## Which clients show the confirmation questions

Tested on 2026-10-28: the **Claude Code CLI**, the **GitHub Copilot CLI**, **VS Code with GitHub Copilot** and the **Codex CLI** show them. The **Claude desktop app** does not; there, and in any other client that does not, a save asks in the Windows dialog instead. The full table: [Clients](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CLIENTS.md#which-clients-show-the-confirmation-questions).

## Documentation

| Page | For |
|---|---|
| [Getting started](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/GETTING_STARTED.md) | Installing it and the first questions |
| [What it can do](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/OVERVIEW.md) | What to ask, and what is covered |
| [Clients](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CLIENTS.md) | Setup per MCP client, and which ones show the confirmation questions |
| [Confirmations](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CONFIRMATIONS.md) | What asks, and what each answer does |
| [Troubleshooting](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/TROUBLESHOOTING.md) | When something does not work |
| [Preparing SAP](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/SAP_SETUP.md) | Enabling scripting, also for named users or read-only; SAP Business Client |
| [Configuration](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/CONFIGURATION.md) | Every option and environment variable; profiles, HTTP, code mode |
| [Security guide](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/SECURITY_GUIDE.md) | Safeguards, the transaction policy, the audit log, a recommended setup |
| [SAP GUI versions](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/SAP_GUI_VERSIONS.md) | Which SAP GUI releases work, and how |
| [Tools](https://github.com/myhousevpn/mcp-sap-gui/blob/master/docs/TOOLS.md) | Every tool the assistant can call |
| [CHANGELOG](https://github.com/myhousevpn/mcp-sap-gui/blob/master/CHANGELOG.md) | What changed in each release |

## What's new

**In this fork (unreleased):** a Windows dialog asks before a save when the client cannot, `--auto-save` and `--no-windows-dialog`, SE16N open by default with its edit mode refused, transaction guides for SE16N, SPRO and any other transaction code, and screenshots that capture the SAP window even when another window covers it. Upstream **0.6.1** sends a save only to the screen you approved it for. Every change: [CHANGELOG](https://github.com/myhousevpn/mcp-sap-gui/blob/master/CHANGELOG.md).

## Contributing

Bug reports and pull requests are welcome: [CONTRIBUTING](https://github.com/myhousevpn/mcp-sap-gui/blob/master/CONTRIBUTING.md). Security issues: [SECURITY](https://github.com/myhousevpn/mcp-sap-gui/blob/master/SECURITY.md).

## License

MIT. See [LICENSE](https://github.com/myhousevpn/mcp-sap-gui/blob/master/LICENSE).

## Disclaimer

This project is not affiliated with, endorsed by, or sponsored by SAP SE. SAP, SAP GUI, and other SAP products mentioned are trademarks of SAP SE.

Use of this software with SAP systems should comply with your SAP licensing agreement and your organization's security policies.
