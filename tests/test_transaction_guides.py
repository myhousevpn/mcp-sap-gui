"""Guides for SE16N, SPRO and any other transaction."""

import pytest

import mcp_sap_gui.server as srv_mod
from mcp_sap_gui.prompts import (
    TRANSACTION_GUIDE_NAMES,
    normalize_transaction,
    render_transaction_guide,
)
from mcp_sap_gui.session_manager import SessionManager


@pytest.fixture
def srv():
    srv_mod._session_mgr = SessionManager()
    srv_mod.config = srv_mod.ServerConfig()
    yield srv_mod


@pytest.mark.parametrize("alias", ["SE16N", "se16n", "/nSE16N", "SE16", "SE16H",
                                   "data browser", "Table Display"])
def test_table_display_aliases(alias):
    assert normalize_transaction(alias) == "SE16N"


@pytest.mark.parametrize("alias", ["SPRO", "/nspro", "IMG", "customizing"])
def test_spro_aliases(alias):
    assert normalize_transaction(alias) == "SPRO"


async def test_se16n_guide(srv):
    result = await srv.sap_get_transaction_guide("SE16N", task="count open items")
    guide = result["guide"]
    assert result["transaction"] == "SE16N"
    assert result["generic"] is False
    assert "count open items" in guide
    for lesson in ("Maximum No. of Hits", "&SAP_EDIT", "sap_read_table",
                   "columns_only=true", "sap_read_list", "leading zeros"):
        assert lesson in guide, lesson
    # A cell ID template keeps its braces.
    assert "{row}" in guide


async def test_spro_guide_takes_the_activity_from_the_task(srv):
    result = await srv.sap_get_transaction_guide("SPRO", task="Define Storage Types")
    guide = result["guide"]
    assert '"Define Storage Types"' in guide
    assert 'sap_click_tree_link("<tree_id>", "<node_key>", "2")' in guide
    assert 'sap_get_transaction_guide("SM30")' in guide


async def test_spro_guide_without_task(srv):
    guide = (await srv.sap_get_transaction_guide("SPRO"))["guide"]
    assert "<the IMG activity>" in guide


@pytest.mark.parametrize("tcode", ["VA03", "fb03", "/nME23N", "/SCWM/PRDO"])
async def test_generic_guide_for_any_code(srv, tcode):
    result = await srv.sap_get_transaction_guide(tcode, task="show the document")
    canonical = result["transaction"]
    assert result["generic"] is True
    assert f'sap_execute_transaction("{canonical}")' in result["guide"]
    assert "show the document" in result["guide"]
    assert "F11" in result["guide"]


def test_every_named_guide_renders():
    for name in TRANSACTION_GUIDE_NAMES:
        assert render_transaction_guide(name)


def test_render_refuses_text_that_is_not_a_code():
    with pytest.raises(ValueError):
        render_transaction_guide("not a code")


def test_instructions_point_to_the_guides(srv):
    assert "sap_get_transaction_guide" in srv.mcp.instructions
    assert len(srv.mcp.instructions) < 3500
