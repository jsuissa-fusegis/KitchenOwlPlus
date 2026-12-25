"""KitchenOwlPlus: run heavy work without holding up the other requests."""

from collections.abc import Callable
from typing import Any

import gevent
from gevent import monkey


def run_in_thread[T](func: Callable[..., T], *args: Any, **kwargs: Any) -> T:
    """Call [func] in a real thread and wait for it, letting other requests run.

    The server handles all requests in one thread (gevent), so a long computation
    blocks everybody. Loading the ingredient parser for the first import after a
    restart took 14 to 59 s on the small VM: long enough for the app to give up on
    its other requests. [func] can't use the database session, `current_app`, etc.
    Outside the gevent server (tests, scripts) it's simply called.
    """
    if not monkey.is_module_patched("threading"):
        return func(*args, **kwargs)
    return gevent.get_hub().threadpool.apply(func, args, kwargs)
