"""SE16N is open out of the box (table display); its edit mode is not."""

import pytest

import mcp_sap_gui.server as srv_mod
from mcp_sap_gui.policy import PRESETS, TransactionPolicy
from mcp_sap_gui.session_manager import SessionManager


@pytest.fixture
def srv():
    srv_mod._session_mgr = SessionManager()
    srv_mod.config = srv_mod.ServerConfig()
    yield srv_mod


@pytest.mark.parametrize("tcode", ["SE16N", "/nSE16N", "SE16", "SE16H", "SM30",
                                   "SM34", "SPRO", "SE11", "MM03", "VA03", "FB03"])
def test_everyday_transactions_start_by_default(srv, tcode):
    assert srv._is_transaction_blocked(tcode) is False


def test_strict_preset_still_blocks_se16n():
    preset = PRESETS["strict"]
    policy = TransactionPolicy(block=preset["block"], allow=preset["allow"])
    assert policy.permits("SE16N") is False


def test_a_policy_file_can_block_se16n_again(srv):
    srv.config = srv.ServerConfig(blocked_transactions=["SE16N"])
    assert srv._is_transaction_blocked("SE16N") is True


@pytest.mark.parametrize("value", ["&SAP_EDIT", "&sap_edit", " =&SAP_EDIT"])
def test_se16n_edit_mode_is_refused_in_the_command_field(srv, value):
    with pytest.raises(ValueError, match="SAP_EDIT"):
        srv._check_okcode_bypass("wnd[0]/tbar[0]/okcd", value)


def test_se16n_edit_mode_is_refused_even_when_everything_is_allowed(srv):
    srv.config = srv.ServerConfig(blocked_transactions=[], allowed_exceptions=["*"])
    with pytest.raises(ValueError, match="SAP_EDIT"):
        srv._check_okcode_bypass("wnd[0]/tbar[0]/okcd", "&SAP_EDIT")


def test_other_function_codes_still_pass(srv):
    srv._check_okcode_bypass("wnd[0]/tbar[0]/okcd", "&ALL")
    srv._check_okcode_bypass("wnd[0]/tbar[0]/okcd", "/nSE16N")


def test_a_normal_field_may_hold_the_text(srv):
    srv._check_okcode_bypass("wnd[0]/usr/txtSOME-NOTE", "&SAP_EDIT")
