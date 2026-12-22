"""Size- and time-bounded HTTP GET for untrusted URLs (KitchenOwlPlus fork).

Upstream reads whole responses into memory. Its timeout ``(2, 10)`` only limits connecting
and each gap between reads, not the total time. On a small VM (GCP e2-micro, 1 GB RAM), a
huge "photo" or a server that trickles bytes could exhaust memory or hold a worker
indefinitely. URLs reach these fetches from user input and from imported recipe data, so
they are untrusted.

SSRF protection is unchanged: requests still go through the caller's ``requests_hardened``
manager, which pins the resolved IP and blocks private/loopback/link-local addresses.
"""

import time

import requests
from requests_hardened import Manager

MAX_PHOTO_BYTES = (
    15 * 1024 * 1024
)  # generous for recipe photos; uploads are similar size
MAX_PAGE_BYTES = 5 * 1024 * 1024  # large recipe pages are ~0.5 MB
MAX_TOTAL_SECONDS = 30.0
_CHUNK_BYTES = 64 * 1024


class ResponseTooLarge(requests.RequestException):
    """The response exceeded the allowed size."""


class ResponseTooSlow(requests.Timeout):
    """The response body took longer than the allowed total time."""


def fetch_bounded(
    manager: Manager,
    url: str,
    max_bytes: int,
    max_seconds: float = MAX_TOTAL_SECONDS,
) -> requests.Response:
    """GET ``url`` through ``manager``, aborting past ``max_bytes`` or ``max_seconds``.

    Returns a normal ``requests.Response`` whose body is already read, so ``.content`` and
    ``.text`` work as usual. Raises a ``requests.RequestException`` subclass on any
    failure, so callers' existing ``except requests.RequestException`` handling applies.
    """
    deadline = time.monotonic() + max_seconds
    response = manager.send_request("GET", url, stream=True)
    try:
        declared = response.headers.get("Content-Length")
        if declared and declared.isdigit() and int(declared) > max_bytes:
            raise ResponseTooLarge(f"Content-Length {declared} exceeds {max_bytes}")

        body = bytearray()
        for chunk in response.iter_content(_CHUNK_BYTES):
            body += chunk
            if len(body) > max_bytes:
                raise ResponseTooLarge(f"Body exceeds {max_bytes} bytes")
            if time.monotonic() > deadline:
                raise ResponseTooSlow(f"Body took longer than {max_seconds}s")
        # Hand the bytes back the way requests caches a fully read body, so .content and
        # .text behave exactly as for a non-streamed request.
        response._content = bytes(body)
    finally:
        response.close()
    return response
