"""--auto-save and the Windows dialog that asks the save question when the
MCP client cannot (no elicitation, or an answer no person gave)."""

import logging
from unittest.mock import AsyncMock, MagicMock, patch

import pytest
from mcp.types import INVALID_REQUEST

import mcp_sap_gui.server as srv_mod
from mcp_sap_gui import confirmation
from mcp_sap_gui.session_manager import SessionManager
from tests.fakes import mcp_error


@pytest.fixture
def srv():
    srv_mod._session_mgr = SessionManager()
    srv_mod.config = srv_mod.ServerConfig()
    yield srv_mod
    srv_mod.config = srv_mod.ServerConfig()


async def _run(fn):
    return fn()


def _controller():
    controller = MagicMock()
    controller.check_vkey.return_value = None  # F11 is active
    controller.save_target.return_value = {"title": "Change View", "system": "DEV"}
    controller.send_vkey.return_value = {"screen": {"transaction": "SM30"}}
    return controller


def _ctx(*, answer=None, error=None):
    ctx = MagicMock()
    ctx.elicit = AsyncMock(return_value=answer, side_effect=error)
    return ctx


def _unsupported_ctx():
    return _ctx(error=mcp_error(INVALID_REQUEST, "Client does not support elicitation"))


def _answer(action, data=None):
    result = MagicMock()
    result.action = action
    result.data = data
    return result


async def _press_f11(srv, ctx, controller):
    with patch.object(srv, "_ctrl", return_value=controller), \
         patch.object(srv, "_com", new=_run):
        return await srv.sap_send_key("F11", ctx)


@pytest.fixture
def windows_dialog(monkeypatch, srv):
    """Turn the Windows dialog on, with a fake that answers *answer*."""
    shown: list[tuple[str, str]] = []
    state = {"answer": "yes"}

    def fake(message, button):
        shown.append((message, button))
        return state["answer"]

    monkeypatch.setattr(srv, "_windows_dialog_enabled", lambda: True)
    monkeypatch.setattr(srv, "_show_windows_dialog", fake)
    return shown, state


# ---------------------------------------------------------------------------
# --auto-save
# ---------------------------------------------------------------------------

class TestAutoSave:
    async def test_save_is_sent_without_asking(self, srv):
        srv.config = srv.ServerConfig(auto_save=True)
        ctx = _ctx()
        controller = _controller()

        result = await _press_f11(srv, ctx, controller)

        ctx.elicit.assert_not_called()
        controller.send_vkey.assert_called_once()
        assert result["auto_saved"] is True
        assert "confirmed_by_user" not in result

    async def test_logged_as_auto_saved(self, srv, caplog):
        srv.config = srv.ServerConfig(auto_save=True)
        with caplog.at_level(logging.INFO, logger="mcp_sap_gui.audit"):
            await _press_f11(srv, _ctx(), _controller())
        assert '"outcome": "auto_saved"' in caplog.text

    async def test_still_sends_only_to_the_screen_it_read(self, srv):
        srv.config = srv.ServerConfig(auto_save=True)
        controller = _controller()
        controller.save_target.side_effect = [
            {"title": "Change View", "system": "DEV"},
            {"title": "Another screen", "system": "DEV"},
        ]

        result = await _press_f11(srv, _ctx(), controller)

        controller.send_vkey.assert_not_called()
        assert result["action"] == "changed"

    async def test_popup_save_is_pressed_without_asking(self, srv):
        srv.config = srv.ServerConfig(auto_save=True)
        ctx = _ctx()
        plan = {"popup": {"window_id": "wnd[1]", "title": "Save", "texts": []},
                "button": {"text": "Yes"}}

        assert await srv._confirm_popup_save(ctx, plan) is None
        ctx.elicit.assert_not_called()

    async def test_default_is_off(self, srv):
        assert srv.ServerConfig().auto_save is False

    def test_flag_reaches_the_config(self, srv, monkeypatch):
        monkeypatch.setattr("sys.argv", ["mcp-sap-gui", "--auto-save"])
        with patch.object(srv.mcp, "run"):
            srv.main()
        assert srv.config.auto_save is True


# ---------------------------------------------------------------------------
# Windows dialog fallback
# ---------------------------------------------------------------------------

class TestWindowsDialogFallback:
    async def test_client_without_elicitation_asks_on_windows(self, srv, windows_dialog):
        shown, _ = windows_dialog
        controller = _controller()

        result = await _press_f11(srv, _unsupported_ctx(), controller)

        assert len(shown) == 1
        assert "Change View" in shown[0][0]
        controller.send_vkey.assert_called_once()
        assert result["confirmed_by_user"] is True

    async def test_no_in_the_windows_dialog_sends_nothing(self, srv, windows_dialog):
        _, state = windows_dialog
        state["answer"] = "no"
        controller = _controller()

        result = await _press_f11(srv, _unsupported_ctx(), controller)

        controller.send_vkey.assert_not_called()
        assert result["status"] == "cancelled"
        assert "declined by user (decline)" in result["error"]
        assert "Windows confirmation dialog" in result["error"]

    async def test_no_answer_in_time_sends_nothing(self, srv, windows_dialog):
        _, state = windows_dialog
        state["answer"] = "timeout"
        controller = _controller()

        result = await _press_f11(srv, _unsupported_ctx(), controller)

        controller.send_vkey.assert_not_called()
        assert result["action"] == "cancel"
        assert "Nobody answered" in result["error"]

    async def test_dialog_that_cannot_be_shown_fails_closed(self, srv, windows_dialog):
        _, state = windows_dialog
        state["answer"] = None
        controller = _controller()

        with pytest.raises(ValueError, match="does not support elicitation"):
            await _press_f11(srv, _unsupported_ctx(), controller)
        controller.send_vkey.assert_not_called()

    async def test_disabled_dialog_fails_closed(self, srv):
        controller = _controller()
        with pytest.raises(ValueError, match="does not support elicitation"):
            await _press_f11(srv, _unsupported_ctx(), controller)
        controller.send_vkey.assert_not_called()

    async def test_client_that_declines_by_itself_asks_on_windows(
            self, srv, windows_dialog, monkeypatch):
        monkeypatch.setattr(confirmation, "NO_DIALOG_MS", 10_000.0)
        shown, _ = windows_dialog
        controller = _controller()

        result = await _press_f11(srv, _ctx(answer=_answer("decline")), controller)

        assert len(shown) == 1
        controller.send_vkey.assert_called_once()
        assert result["confirmed_by_user"] is True

    async def test_client_fast_yes_is_still_asked_on_windows(
            self, srv, windows_dialog, monkeypatch):
        monkeypatch.setattr(confirmation, "NO_DIALOG_MS", 10_000.0)
        shown, state = windows_dialog
        state["answer"] = "no"
        controller = _controller()

        result = await _press_f11(srv, _ctx(answer=_answer("accept", True)), controller)

        assert len(shown) == 1
        controller.send_vkey.assert_not_called()
        assert result["status"] == "cancelled"

    async def test_a_persons_no_in_the_client_is_final(self, srv, windows_dialog):
        shown, _ = windows_dialog
        controller = _controller()

        result = await _press_f11(srv, _ctx(answer=_answer("decline")), controller)

        assert shown == []
        controller.send_vkey.assert_not_called()
        assert result["status"] == "cancelled"

    async def test_popup_save_asks_on_windows(self, srv, windows_dialog):
        shown, _ = windows_dialog
        plan = {"popup": {"window_id": "wnd[1]", "title": "Save changes?",
                          "texts": ["Data will be lost"]},
                "button": {"text": "Yes"}}

        assert await srv._confirm_popup_save(_unsupported_ctx(), plan) is None
        assert shown[0][1] == "Yes, press 'Yes'"


class TestWindowsDialogEnabled:
    def test_off_outside_windows(self, srv, monkeypatch):
        monkeypatch.setattr(srv.os, "name", "posix")
        monkeypatch.setenv(srv.WINDOWS_DIALOG_ENV, "1")
        assert srv._windows_dialog_enabled() is False

    @pytest.mark.parametrize("value,expected", [
        ("", True), ("1", True), ("0", False), ("false", False), ("OFF", False),
    ])
    def test_env_var(self, srv, monkeypatch, value, expected):
        monkeypatch.setattr(srv.os, "name", "nt")
        monkeypatch.setenv(srv.WINDOWS_DIALOG_ENV, value)
        assert srv._windows_dialog_enabled() is expected

    def test_flag_turns_it_off(self, srv, monkeypatch):
        monkeypatch.setattr(srv.os, "name", "nt")
        monkeypatch.setenv(srv.WINDOWS_DIALOG_ENV, "1")
        srv.config = srv.ServerConfig(windows_dialog=False)
        assert srv._windows_dialog_enabled() is False

    def test_show_without_windows_returns_none(self, srv):
        import ctypes
        if hasattr(ctypes, "windll"):
            pytest.skip("Windows: the real dialog would open")
        assert srv._show_windows_dialog("text", "Yes, save") is None
