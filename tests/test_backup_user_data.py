import hashlib
import json
from types import SimpleNamespace
from unittest.mock import MagicMock

import pytest

from scripts import backup_user_data


def test_backup_paginates_and_reports_actual_bytes(tmp_path, monkeypatch, capsys):
    monkeypatch.chdir(tmp_path)
    client = MagicMock()
    query = client.table.return_value.select.return_value.order.return_value
    pages = [[{"id": "a", "username": "甲"}], [{"id": "b", "username": "乙"}], []]
    query.range.return_value.execute.side_effect = [
        SimpleNamespace(data=p) for p in pages
    ]
    monkeypatch.setattr("database.get_supabase", lambda: client)
    monkeypatch.setattr("storage.load_cards", lambda user: [])
    monkeypatch.setattr("storage.load_source_cards", lambda user: [])
    backup_user_data.main()
    data = next((tmp_path / ".states").glob("*.json")).read_bytes()
    assert [u["id"] for u in json.loads(data)["users"]] == ["a", "b"]
    assert hashlib.sha256(data).hexdigest() in capsys.readouterr().out
    assert [call.args[0] for call in query.range.call_args_list] == [0, 1, 2]


def test_backup_rejects_indeterminate_pages(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    client = MagicMock()
    query = client.table.return_value.select.return_value.order.return_value
    query.range.return_value.execute.return_value.data = None
    monkeypatch.setattr("database.get_supabase", lambda: client)
    with pytest.raises(RuntimeError, match="取得に失敗"):
        backup_user_data.main()
    assert not (tmp_path / ".states").exists()
