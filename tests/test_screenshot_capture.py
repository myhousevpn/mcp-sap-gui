"""Screenshots: PrintWindow first (the SAP window alone, even when another
window covers it), HardCopy when PrintWindow cannot be used."""

import sys
import types
from unittest.mock import MagicMock

import pytest

from mcp_sap_gui.models import SAPGUIError
from mcp_sap_gui.sap_controller import SAPGUIController


def _controller():
    controller = SAPGUIController()
    controller._session = MagicMock(Busy=False)
    return controller


def _fake_win32(monkeypatch, *, visible=True, iconic=False, printed=1):
    """Install fake win32gui / win32ui modules; returns win32gui."""
    win32gui = types.SimpleNamespace(
        IsWindowVisible=lambda hwnd: visible,
        IsIconic=lambda hwnd: iconic,
        GetWindowRect=lambda hwnd: (0, 0, 4, 3),
        GetWindowDC=lambda hwnd: 7,
        PrintWindow=MagicMock(return_value=printed),
        DeleteObject=MagicMock(),
        ReleaseDC=MagicMock(),
    )
    bitmap = MagicMock()
    bitmap.GetInfo.return_value = {"bmWidth": 4, "bmHeight": 3}
    bitmap.GetBitmapBits.return_value = b"\x00" * (4 * 3 * 4)
    win32ui = types.SimpleNamespace(
        CreateDCFromHandle=lambda dc: MagicMock(),
        CreateBitmap=lambda: bitmap,
    )
    monkeypatch.setitem(sys.modules, "win32gui", win32gui)
    monkeypatch.setitem(sys.modules, "win32ui", win32ui)
    return win32gui


def test_mock_handle_falls_back_to_hardcopy(tmp_path):
    """A window without an integer handle (a test fake) never reaches Win32."""
    controller = _controller()
    window = MagicMock()

    method = controller._capture_window(window, str(tmp_path / "a.png"))

    assert method == "hardcopy"
    window.HardCopy.assert_called_once_with(str(tmp_path / "a.png"), 2)


def test_printwindow_writes_the_png(tmp_path, monkeypatch):
    pytest.importorskip("PIL")
    _fake_win32(monkeypatch)
    window = MagicMock(Handle=1234)
    target = tmp_path / "shot.png"

    method = _controller()._capture_window(window, str(target))

    assert method == "printwindow"
    assert target.read_bytes().startswith(b"\x89PNG")
    window.HardCopy.assert_not_called()


def test_failed_printwindow_falls_back_to_hardcopy(tmp_path, monkeypatch):
    pytest.importorskip("PIL")
    win32gui = _fake_win32(monkeypatch, printed=0)
    window = MagicMock(Handle=1234)

    method = _controller()._capture_window(window, str(tmp_path / "a.png"))

    assert method == "hardcopy"
    assert win32gui.PrintWindow.call_count == 2
    win32gui.ReleaseDC.assert_called_once()


def test_minimized_window_is_reported(tmp_path, monkeypatch):
    pytest.importorskip("PIL")
    _fake_win32(monkeypatch, iconic=True)
    window = MagicMock(Handle=1234)

    with pytest.raises(SAPGUIError, match="minimized"):
        _controller()._capture_window(window, str(tmp_path / "a.png"))
    window.HardCopy.assert_not_called()
