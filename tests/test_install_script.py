"""Static checks for install.ps1, install.cmd and scripts/test_install.ps1.

PowerShell does not run here; CI runs scripts/test_install.ps1 on Windows in
Windows PowerShell 5.1 and PowerShell 7. These checks catch what breaks the
scripts before that: non-ASCII text (Windows PowerShell 5.1 reads a file
without a byte order mark as ANSI), an ``exit`` (it would close the user's
window under ``irm | iex``), unbalanced brackets, and docs that drift.
"""

import re
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
INSTALLER = ROOT / "install.ps1"
SCRIPTS = [INSTALLER, ROOT / "scripts" / "test_install.ps1"]


def _code_only(text: str) -> str:
    """The script with comments and string contents removed."""
    out: list[str] = []
    i, n = 0, len(text)
    while i < n:
        ch = text[i]
        if text.startswith("<#", i):
            end = text.index("#>", i + 2)
            i = end + 2
        elif ch == "#":
            while i < n and text[i] != "\n":
                i += 1
        elif text.startswith("${", i):
            end = text.index("}", i + 2)
            out.append("$v")
            i = end + 1
        elif ch == "'":
            i += 1
            while i < n:
                if text[i] == "'" and i + 1 < n and text[i + 1] == "'":
                    i += 2
                elif text[i] == "'":
                    break
                else:
                    i += 1
            out.append("''")
            i += 1
        elif ch == '"':
            i += 1
            while i < n and text[i] != '"':
                i += 2 if text[i] == "`" else 1
            out.append('""')
            i += 1
        else:
            out.append(ch)
            i += 1
    return "".join(out)


@pytest.mark.parametrize("path", SCRIPTS, ids=lambda p: p.name)
def test_ascii_only(path):
    data = path.read_bytes()
    bad = [i for i, b in enumerate(data) if b > 127]
    assert not bad, f"non-ASCII byte at offset {bad[0]}"


@pytest.mark.parametrize("path", SCRIPTS, ids=lambda p: p.name)
def test_brackets_balance(path):
    code = _code_only(path.read_text(encoding="ascii"))
    stack: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for ch in code:
        if ch in "([{":
            stack.append(ch)
        elif ch in pairs:
            assert stack and stack[-1] == pairs[ch], "unbalanced bracket"
            stack.pop()
    assert not stack, f"unclosed {stack[-1]!r}"


def test_installer_never_exits():
    code = _code_only(INSTALLER.read_text(encoding="ascii"))
    assert not re.search(r"(?im)^\s*exit\b|[;{]\s*exit\b", code)


def test_installer_has_no_cmdletbinding():
    # Keeps "irm | iex" a plain script block.
    assert "CmdletBinding" not in _code_only(INSTALLER.read_text(encoding="ascii"))


def test_installer_points_at_this_fork():
    text = INSTALLER.read_text(encoding="ascii")
    assert "$SapGuiMcpRepo = 'https://github.com/myhousevpn/mcp-sap-gui'" in text


def test_every_function_called_is_defined():
    code = _code_only(INSTALLER.read_text(encoding="ascii"))
    defined = set(re.findall(r"(?m)^function\s+([\w-]+)", code))
    used = set(re.findall(r"\b((?:Set|Get|New|Read|Write|Test|Install|Invoke|Resolve|"
                          r"Stop|Show|Update|Find|Save)-Sap[\w-]*)", code))
    assert used <= defined, sorted(used - defined)


def test_clients_are_documented():
    text = INSTALLER.read_text(encoding="ascii")
    listed = re.search(r"\$SapGuiMcpClients = @\(([^)]*)\)", text).group(1)
    clients = re.findall(r"'([a-z-]+)'", listed)
    assert len(clients) == 9
    docs = (ROOT / "docs" / "GETTING_STARTED.md").read_text(encoding="utf-8")
    for client in clients:
        assert client in docs, client


def test_cmd_launcher():
    data = (ROOT / "install.cmd").read_bytes()
    assert b"\r\n" in data
    text = data.decode("ascii")
    assert '-ExecutionPolicy Bypass -File "%~dp0install.ps1" %*' in text
    assert "pause" in text


def test_ci_runs_the_installer_in_both_shells():
    ci = (ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
    assert "powershell -NoProfile -ExecutionPolicy Bypass -File scripts\\test_install.ps1" in ci
    assert "pwsh -NoProfile -ExecutionPolicy Bypass -File scripts\\test_install.ps1" in ci
