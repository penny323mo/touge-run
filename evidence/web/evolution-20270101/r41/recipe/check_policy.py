"""Compare two decisions on identical observed gaps. Not an FPS benchmark."""
import json
from pathlib import Path
import sys


def drops(entry):
    last = 0
    for event in entry["changes"]:
        if event["live"] != last:
            last = event["live"]
            yield [event["i"], event["ms"], last]


def check(old, new):
    assert len(old) == 16 and old.keys() == new.keys()
    result = {}
    for name, a in old.items():
        b = new[name]
        assert a["trace_frames"] == b["trace_frames"]
        assert list(drops(a)) == list(drops(b)), name
        assert a["saved"] == a["restarted"] and b["saved"] == b["restarted"]
        assert a["saved"] >= b["saved"]
        assert all(x["saved"] == x["live"] for x in a["changes"])
        assert all(x["saved"] <= x["live"] for x in b["changes"])
        result[name] = dict(protect_at=list(drops(b)), retry_from=a["saved"], retry_to=b["saved"])
    assert result["a3/cap8"]["retry_from"] > result["a3/cap8"]["retry_to"]
    assert result["b3/callback"]["retry_to"] == 0
    return result


if __name__ == "__main__":
    first, last = (json.loads(Path(p).read_bytes()) for p in sys.argv[1:])
    print(json.dumps(check(first, last), indent=2))
