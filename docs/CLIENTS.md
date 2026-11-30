# Clients

The server works with any MCP client that can start a local `stdio` server.

**The installer configures these clients for you:** the Claude desktop app, Claude Code, Codex, Cursor, Windsurf / Devin Desktop, VS Code, Cline, Gemini CLI and Google Antigravity ([Getting started](GETTING_STARTED.md#1-install-with-one-command)). This page is for setting a client up by hand, for a client the installer does not know, or for checking what it wrote.

In every snippet, replace `<you>` with your Windows user name, or use the folder that `uv tool dir --bin` prints. JSON files need each backslash written twice; TOML files take the path in single quotes as it is. In PowerShell, `'--'` is quoted because Windows PowerShell 5.1 drops a bare `--` before it reaches the program.

## The launch definition

Every client needs the same thing:

```text
Command:   C:\Users\<you>\.local\bin\mcp-sap-gui.exe
Arguments: (none; options such as --read-only go here)
Transport: stdio
```

Options go in the arguments, for example `--read-only`, `--auto-save`, or `--confirm field_writes --audit-log C:\sap\audit.jsonl`. Every option: [Configuration](CONFIGURATION.md).

Restart the client, or reload its MCP servers, after changing the configuration.

## Which clients show the confirmation questions

A save asks you first, and so does every action at a confirmation point you switched on ([Confirmations](CONFIRMATIONS.md)). Clients differ in whether they show the server's question. Tested on 2026-10-28:

| Client | Version tested | MCP protocol | Confirmation questions |
|---|---|---|---|
| Claude Code CLI | 2.1.312 | 2026-07-28 | Shown: a checkbox ("Yes, save") and Accept |
| GitHub Copilot CLI | 1.0.105 | 2026-07-28 | Shown: Yes / No |
| VS Code with GitHub Copilot | 1.143.1 | 2025-11-25 | Shown: True / False and Submit |
| Codex CLI | 0.165.0 | 2025-06-18 | Shown: True / False |
| Claude desktop app, Code tab | 2.1.308 (bundled Claude Code) | 2026-07-28 | Not shown: the app declines at once, without showing anything |
| Claude desktop app, Chat and Cowork | | 2025-11-25 | Not supported |

**In a client that does not show them, a save still works:** the server asks the same question in a **Windows Yes/No dialog** on your desktop. "No" is the default button, and no answer within 120 seconds counts as no. That covers F11, the Save button and popup answers that may save. Other confirmation points (`transactions`, `field_writes`, ...) are still refused in such a client, so do not switch them on there. Cursor, Windsurf, Cline, Gemini CLI and Antigravity are untested: if no question appears in the client, the Windows dialog appears instead.

Two alternatives: `--auto-save` sends saves without asking anyone (test systems only), and `--read-only` stops the assistant from changing anything.

## Claude Code CLI

For every project:

```powershell
claude mcp add sap-gui --scope user '--' "C:\Users\<you>\.local\bin\mcp-sap-gui.exe"
```

With options, add them at the end: `... mcp-sap-gui.exe" --read-only`.

For one project only, put a `.mcp.json` in its root (Claude Code asks once whether to trust it):

```json
{
  "mcpServers": {
    "sap-gui": {
      "type": "stdio",
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": []
    }
  }
}
```

`/mcp` in Claude Code shows whether the server is connected.

## Claude desktop app

The app has three tabs: Chat, Cowork and Code.

**Chat and Cowork** read `%APPDATA%\Claude\claude_desktop_config.json`. Open it from the app with **Settings → Developer → Edit Config**, and add the server (keep any other entries already in `mcpServers`):

```json
{
  "mcpServers": {
    "sap-gui": {
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": []
    }
  }
}
```

Quit the app completely (right-click its tray icon → Quit) and start it again. The SAP tools then appear under the tools button of the chat box.

The app does not show the server's confirmation questions, so a save asks in the Windows dialog on your desktop. For unattended tests on a test system, use `"args": ["--auto-save"]`; for read-only work, `"args": ["--read-only"]`.

**Code** is Claude Code: it uses the same configuration as the Claude Code CLI above.

## VS Code with GitHub Copilot

Create `.vscode/mcp.json` in your workspace, or run **MCP: Add Server** from the Command Palette to add it for every workspace:

```json
{
  "servers": {
    "sap-gui": {
      "type": "stdio",
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": []
    }
  }
}
```

Then open Copilot Chat, switch to Agent mode, and start the server from the tools list. VS Code also shows `sap_preview` as a rendered card with the screenshot and the values about to be written (the `apps` extra, installed by the commands in [Getting started](GETTING_STARTED.md); see [Configuration](CONFIGURATION.md#preview-cards)).

## GitHub Copilot CLI

```powershell
copilot mcp add sap-gui '--' "C:\Users\<you>\.local\bin\mcp-sap-gui.exe"
```

That writes your user configuration (`~/.copilot/mcp-config.json`). Copilot CLI also reads a `.mcp.json` (the same format as for Claude Code) or `.github/mcp.json` in a folder you trust. `/mcp` lists the servers.

Copilot CLI puts a server's instructions into its system prompt only for servers on its allowlist. Our instructions tell the assistant how to discover SAP screens and how to treat a declined question; to include them, start Copilot CLI with `--allow-all-mcp-server-instructions`.

## Codex CLI

```powershell
codex mcp add sap-gui '--' "C:\Users\<you>\.local\bin\mcp-sap-gui.exe"
```

That writes `~/.codex/config.toml`. Add a longer tool timeout there by hand: Codex waits for a confirmation question inside the tool call, and its default of 60 seconds can cut you off while you read the question.

```toml
[mcp_servers.sap-gui]
command = 'C:\Users\<you>\.local\bin\mcp-sap-gui.exe'
args = []
tool_timeout_sec = 300
```

For one project only, put the same section in `.codex/config.toml` in that folder; Codex reads it once you trust the folder.

## Cursor

Global: `%USERPROFILE%\.cursor\mcp.json`. One project: `.cursor\mcp.json` in its folder. Or **Settings → MCP → Add new MCP server**, which opens the same file.

```json
{
  "mcpServers": {
    "sap-gui": {
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": []
    }
  }
}
```

Use the Agent mode of the chat. The server's entry in the MCP settings turns green when it started.

## Windsurf (Devin Desktop)

Open the raw MCP configuration from the app's MCP settings (in Cascade: the MCP servers panel → **View raw config**). Depending on the version, the file is `%USERPROFILE%\.codeium\windsurf\mcp_config.json` (Windsurf) or `%USERPROFILE%\.config\devin\mcp_config.json` (Devin Desktop); a project can have its own `.devin\mcp_config.json`.

```json
{
  "mcpServers": {
    "sap-gui": {
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": []
    }
  }
}
```

Refresh the MCP servers panel after saving.

## Cline (VS Code extension)

Open the **MCP Servers** view of Cline → **Installed** → **Configure MCP Servers**. That opens `cline_mcp_settings.json`:

```json
{
  "mcpServers": {
    "sap-gui": {
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": [],
      "disabled": false
    }
  }
}
```

If Cline stops waiting while the Windows save dialog is open, raise the server's request timeout in the same view.

## Gemini CLI

`%USERPROFILE%\.gemini\settings.json` for every project, or `.gemini\settings.json` in a project folder. `timeout` is in milliseconds:

```json
{
  "mcpServers": {
    "sap-gui": {
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": [],
      "timeout": 300000
    }
  }
}
```

`/mcp` in Gemini CLI lists the servers and their tools.

## Google Antigravity

The Antigravity CLI, IDE and app share one MCP configuration: `~/.gemini/config/mcp_config.json` for every project, or `.agents/mcp_config.json` in a workspace.

```json
{
  "mcpServers": {
    "sap-gui": {
      "command": "C:\\Users\\<you>\\.local\\bin\\mcp-sap-gui.exe",
      "args": []
    }
  }
}
```

## Any other client

Give it the launch definition above: a local `stdio` server whose command is the full path to `mcp-sap-gui.exe`. Most clients use the `mcpServers` JSON format shown for Cursor. Then check the setup by asking:

```text
Connect to my open SAP session and tell me what system I'm on
```

If the client offers no way to set a command path but can run `uvx`, this works without installing anything first (the first start downloads the server and takes longer):

```text
Command:   uvx
Arguments: --from "mcp-sap-gui[screenshots,apps] @ https://github.com/myhousevpn/mcp-sap-gui/archive/refs/heads/master.zip" mcp-sap-gui
```

In a JSON `args` list that is three entries: `"--from"`, `"mcp-sap-gui[screenshots,apps] @ https://github.com/myhousevpn/mcp-sap-gui/archive/refs/heads/master.zip"` and `"mcp-sap-gui"`.

Running the server from a source checkout while you change the code: [CONTRIBUTING](../CONTRIBUTING.md#running-from-a-source-checkout).

## Official client documentation

- Claude Code: https://code.claude.com/docs/en/mcp
- Claude desktop app: https://modelcontextprotocol.io/docs/develop/connect-local-servers
- GitHub Copilot: https://docs.github.com/en/copilot/how-tos/provide-context/use-mcp
- Codex: https://developers.openai.com/learn/docs-mcp
- Cursor: https://cursor.com/docs/context/mcp
- Windsurf: https://docs.windsurf.com/windsurf/cascade/mcp
- Cline: https://docs.cline.bot/mcp/configuring-mcp-servers
- Gemini CLI: https://geminicli.com/docs/tools/mcp-server/
- Google Antigravity: https://antigravity.google/docs/mcp/
