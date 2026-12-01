import json

from app.store.dayfiles import parse_day_file


def test_day_index_exposes_interaction_counts(tmp_path):
    path = tmp_path / "2026-11-02.json"
    path.write_text(json.dumps({
        "date": "2026-11-02",
        "fileHash": "a" * 64,
        "messages": [],
        "stats": {
            "messageCount": 8,
            "charCount": 216,
            "countBySide": {"me": 3, "ta": 5},
            "charsBySide": {"me": 100, "ta": 116},
            "segmentCount": 2,
        },
    }))
    entry = parse_day_file(path, (1, 1), 1)
    assert entry.interaction == {
        "messageCount": 8,
        "charCount": 216,
        "meCount": 3,
        "taCount": 5,
        "meChars": 100,
        "taChars": 116,
        "segmentCount": 2,
    }
