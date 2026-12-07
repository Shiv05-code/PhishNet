import importlib.util
from pathlib import Path
from unittest.mock import MagicMock, patch

HANDLER_PATH = Path(__file__).resolve().parents[1] / "lambda" / "handler.py"
spec = importlib.util.spec_from_file_location("phishnet_handler", HANDLER_PATH)
handler = importlib.util.module_from_spec(spec)
spec.loader.exec_module(handler)


def _scan(risk, source="manual"):
    s = MagicMock()
    s.to_dict.return_value = {"risk_level": risk, "source": source}
    return s


def _run(scans, range_name="week", source="both"):
    db = MagicMock()
    query = (
        db.collection.return_value.document.return_value
        .collection.return_value.where.return_value.select.return_value
    )
    query.stream.return_value = scans
    with patch.object(handler.firestore, "client", return_value=db):
        return handler._get_scan_stats("user-A", range_name, source)


MIXED = [
    _scan("high", "gmail_monitor"),
    _scan("low", "gmail_monitor"),
    _scan("high"),
]


def test_stats_counts_both_sources():
    r = _run(MIXED)
    assert (r["total"], r["high"], r["low"]) == (3, 2, 1)


def test_stats_counts_only_monitored():
    r = _run(MIXED, source="monitored")
    assert (r["total"], r["high"], r["low"]) == (2, 1, 1)


def test_stats_counts_only_manual():
    r = _run(MIXED, source="manual")
    assert (r["total"], r["high"], r["low"]) == (1, 1, 0)


def test_stats_scan_without_source_counts_as_manual():
    s = MagicMock()
    s.to_dict.return_value = {"risk_level": "medium"}
    r = _run([s], source="manual")
    assert r["medium"] == 1


def test_stats_empty():
    assert _run([])["total"] == 0