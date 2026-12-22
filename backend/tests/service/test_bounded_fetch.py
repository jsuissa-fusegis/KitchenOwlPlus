"""Tests for the KitchenOwlPlus size/time-bounded fetch helper."""

import io

import pytest
import requests

from app.service import bounded_fetch
from app.service.bounded_fetch import (
    ResponseTooLarge,
    ResponseTooSlow,
    fetch_bounded,
)


class _FakeManager:
    """Stands in for requests_hardened.Manager; returns a canned streamed response."""

    def __init__(self, body: bytes, headers: dict | None = None, status: int = 200):
        self.body, self.headers, self.status = body, headers or {}, status
        self.kwargs = None

    def send_request(self, method, url, **kwargs):
        self.kwargs = kwargs
        response = requests.Response()
        response.status_code = self.status
        response.headers.update(self.headers)
        response.raw = io.BytesIO(self.body)
        response.url = url
        response.encoding = "utf-8"
        return response


def test_reads_small_body_and_streams():
    manager = _FakeManager(b"hello recipe")
    response = fetch_bounded(manager, "https://example.com/", max_bytes=100)

    assert manager.kwargs == {"stream": True}
    assert response.content == b"hello recipe"
    assert response.text == "hello recipe"
    assert response.ok


def test_rejects_declared_oversize_without_reading():
    manager = _FakeManager(b"", headers={"Content-Length": "1000"})
    with pytest.raises(ResponseTooLarge):
        fetch_bounded(manager, "https://example.com/", max_bytes=100)


def test_rejects_oversize_body_without_content_length():
    manager = _FakeManager(b"x" * 300_000)
    with pytest.raises(ResponseTooLarge):
        fetch_bounded(manager, "https://example.com/", max_bytes=100_000)


def test_rejects_slow_body(monkeypatch):
    # Each clock reading advances 20 s: the deadline passes after the first chunk.
    ticks = iter(range(0, 10_000, 20))
    monkeypatch.setattr(bounded_fetch.time, "monotonic", lambda: next(ticks))
    manager = _FakeManager(b"x" * 200_000)
    with pytest.raises(ResponseTooSlow):
        fetch_bounded(manager, "https://example.com/", max_bytes=10**7, max_seconds=30)


def test_errors_are_request_exceptions():
    # Callers catch requests.RequestException; both errors must be covered by it.
    assert issubclass(ResponseTooLarge, requests.RequestException)
    assert issubclass(ResponseTooSlow, requests.RequestException)


# --- photo download hook -------------------------------------------------------------


def _photo(monkeypatch, response_or_exc):
    from app.service import file_has_access_or_download as photo

    def fake_fetch(*args, **kwargs):
        if isinstance(response_or_exc, Exception):
            raise response_or_exc
        return response_or_exc

    monkeypatch.setattr(photo, "fetch_bounded", fake_fetch)
    return photo.file_has_access_or_download(
        "https://example.com/p.jpg", oldPhoto="old.jpg", user=object()
    )


def test_photo_download_ignores_error_status(monkeypatch):
    response = requests.Response()
    response.status_code = 404
    response.headers["content-type"] = "image/jpeg"
    assert _photo(monkeypatch, response) is None


def test_photo_download_without_content_type_does_not_crash(monkeypatch):
    response = requests.Response()
    response.status_code = 200
    response._content = b"\x89PNG"
    # No content-type header: falls through to "keep the old photo" instead of KeyError.
    assert _photo(monkeypatch, response) == "old.jpg"


def test_photo_download_too_large_is_skipped(monkeypatch):
    assert _photo(monkeypatch, ResponseTooLarge("big")) is None
