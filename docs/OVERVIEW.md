# What it can do

`mcp-sap-gui` gives an AI assistant hands and eyes in SAP GUI for Windows. It works on real SAP GUI screens through SAP's Scripting API: no screenshots to guess from, no OCR, no clicking at screen coordinates.

## In SAP terms

- **Look things up:** run display transactions (`MM03`, `VA03`, `FB03`, `/SCWM/MON`), look into database tables with `SE16N`, `SE16` and `SE16H`, read fields, ALV grids, table controls, classic report lists (`WRITE` output, with line colours) and trees, page through tables of any length, read message long texts.
- **Fill in and change:** set fields, checkboxes, radio buttons and dropdowns, fill whole forms at once, edit table cells and text editors, use F4 value help (hit lists, restriction dialogs, date and time pickers), work in table maintenance (`SM30`, `SM34` view clusters) and IMG activities.
- **Navigate:** start transactions, press buttons and function keys, choose menu entries, switch tabs, expand and search trees such as SPRO.
- **Handle popups:** every action reports a popup it opened, recognised for what it is (a question, a warning, an F4 list, a date picker, an SAP message in any logon language). Only clearly harmless information popups are closed automatically.
- **Show and record:** take screenshots, inline or saved as a full-resolution file, and show you a preview of the screen and the values about to be written before anything is saved.

A save with F11 or the Save button waits for your yes, and you can make other changes wait for it too: [Confirmations](CONFIRMATIONS.md).

## Things to ask

```text
What's the description of material MAT-001 in DEV?
Run ME2M for vendor 1000 and give me the open purchase orders as a table.
Read all rows of this ALV grid and sum the quantity per plant.
In SE16N, show me the entries of table T001W for plant 1000.
In SM30, show me the entries of V_T005 for country GR.
Find the IMG activity for defining countries in SPRO and open it.
Fill in this form with the values below, show me the screen first, then save.
What does the error in the status bar mean? Open its long text.
Take a screenshot of this screen and save it to C:\temp\shot.png.
Ask me before every field write from now on.
```

The assistant works out the steps: it reads the screen, finds the fields, and handles the popups. You can watch it in SAP GUI as it goes.

## How the assistant knows SAP GUI

The server teaches every client how to work with SAP GUI:

- **Instructions** that the client puts into the assistant's system prompt: discover element IDs on the screen instead of guessing them, check for a popup after each action, page through tables, find activities in SPRO without reading its whole tree, and what each function key means (F5 is "New Entries" in table maintenance, not refresh).
- **A reference guide** (`docs://sap-gui-guide`) the assistant can read when it needs more: element types and ID conventions, table types, status bar messages, step-by-step patterns for SPRO and table maintenance.
- **Workflow guides** for patterns that are easy to get wrong: F4 value help, exporting a whole table and SPRO navigation.
- **Transaction guides** (`sap_get_transaction_guide`): SE16N/SE16/SE16H, SM30/SM34, SPRO and the warehouse monitor have their own; every other transaction code gets a generic guide (start it, recognise the screen, read, save, leave).

The tool reference, for developers and the curious: [Tools](TOOLS.md).

## Recommended use

This server is especially useful for:

- **End-to-end testing** (UAT, functional testing, regression checks)
- **Simple configuration work** (SM30/SM34 table maintenance, IMG activities, master data setup)
- **Assisted exploration** of SAP GUI screens while you watch the actions in real time
- **Repetitive display and change flows** on standard or lightly customized transactions

For unattended test runs on a test system, start the server with `--auto-save` so that saves do not wait for an answer. Otherwise every save asks you, in the client or in a Windows dialog: [Confirmations](CONFIRMATIONS.md).

## Known limitations

No SAP GUI automation is 100% reliable. Important gaps:

- **Not every save is recognized.** Only the standard Save toolbar button (`wnd[0]/tbar[0]/btn[11]`) and F11 are treated as saves. Saves through menus (e.g. Table View → Save in SM30), ALV toolbars, or custom application buttons are **not** gated and can run without confirmation.
- **Element IDs differ** between systems, releases and customizing. The assistant must discover them on the current screen; guessing often fails.
- **Some popups cannot be fully read.** Questions shown in a browser control are not readable by scripting. The server still asks before answering them, but the exact text may be missing.
- **Custom or heavily modified screens** can behave differently from standard ones.
- **Depends on the AI assistant.** The tools are provided; the model must choose the correct sequence, handle errors, page through tables, etc. Complex multi-step processes can fail if the model takes a wrong path.
- **Environment requirements.** SAP GUI Scripting must be enabled on both client and system. Only SAP GUI for Windows is supported. Everything runs under the logged-on user’s authorizations.
- **Clients without confirmation questions** (the Claude desktop app and others): a save asks in a Windows dialog instead; other confirmation points cannot be answered there ([Clients](CLIENTS.md)).
- **SE16N is display only.** Its edit mode (`&SAP_EDIT`) is always refused.

Always verify critical results in SAP GUI, especially on production-like systems.

## What it covers

Supported:

- SAP GUI for Windows, also when embedded in SAP Business Client (experimental): [Preparing SAP](SAP_SETUP.md)
- Any MCP client that can start a local server: [Clients](CLIENTS.md)
- Several clients at once, each with its own SAP session
- Everything the logged-on SAP user is authorized for, and nothing more

Not covered:

- SAP GUI for Java, SAP GUI for HTML, and Fiori or other browser apps
- Unattended or multi-user automation as a central service: the server runs on the user's own PC, for the user
