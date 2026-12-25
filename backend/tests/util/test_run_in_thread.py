import subprocess
import sys

import pytest

from app.util.run_in_thread import run_in_thread

# In its own process: patching everything for gevent can't be undone
SERVER = """
import gevent.monkey
gevent.monkey.patch_all()
import time, gevent
from app.util.run_in_thread import run_in_thread

def busy(seconds):
    end = time.perf_counter() + seconds
    while time.perf_counter() < end:
        pass
    return "done"

ticks = 0
def others():
    global ticks
    while True:
        ticks += 1
        gevent.sleep(0.01)

gevent.spawn(others)
assert run_in_thread(busy, seconds=0.5) == "done"
assert ticks > 5, ticks
try:
    run_in_thread(int, "x")
except ValueError:
    print("ok")
"""


def test_other_requests_run_meanwhile():
    result = subprocess.run(
        [sys.executable, "-c", SERVER],
        capture_output=True,
        check=False,
        text=True,
        timeout=60,
    )
    assert result.stdout.strip() == "ok", result.stderr


def test_without_gevent_it_is_a_plain_call():
    assert run_in_thread(sorted, [2, 1], reverse=True) == [2, 1]
    with pytest.raises(ValueError):
        run_in_thread(int, "x")
