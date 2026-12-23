"""KitchenOwlPlus: AVIF uploads and imported AVIF photo URLs are stored as JPEG."""

import io
from types import SimpleNamespace

import pytest

from app.controller.upload import upload_controller
from app.service import file_has_access_or_download as downloader
from tests.service.test_image_conversion import avif_bytes


@pytest.fixture(autouse=True)
def upload_dir(tmp_path, monkeypatch):
    monkeypatch.setattr(upload_controller, "UPLOAD_FOLDER", str(tmp_path))
    monkeypatch.setattr(downloader, "UPLOAD_FOLDER", str(tmp_path))
    return tmp_path


def test_upload_avif_is_stored_as_jpeg(user_client_with_household):
    response = user_client_with_household.post(
        "/api/upload",
        data={"file": (io.BytesIO(avif_bytes()), "photo.avif")},
        content_type="multipart/form-data",
    )
    assert response.status_code == 200, response.get_data(as_text=True)
    assert response.get_json()["filename"].endswith(".jpg")


def test_imported_avif_photo_url_is_kept_as_jpeg(
    user_client_with_household, household_id, monkeypatch
):
    def fake_fetch(manager, url, max_bytes, max_seconds=30):
        return SimpleNamespace(
            ok=True,
            headers={"content-type": "image/avif"},
            content=avif_bytes(),
        )

    monkeypatch.setattr(downloader, "fetch_bounded", fake_fetch)
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe",
        json={
            "name": "Ragu",
            "description": "",
            "items": [],
            "photo": "https://example.com/images/ragu.avif",
        },
    )
    assert response.status_code == 200
    assert (response.get_json()["photo"] or "").endswith(".jpg")


def test_broken_avif_photo_is_dropped(
    user_client_with_household, household_id, monkeypatch
):
    def fake_fetch(manager, url, max_bytes, max_seconds=30):
        return SimpleNamespace(
            ok=True, headers={"content-type": "image/avif"}, content=b"x"
        )

    monkeypatch.setattr(downloader, "fetch_bounded", fake_fetch)
    response = user_client_with_household.post(
        f"/api/household/{household_id}/recipe",
        json={
            "name": "Ragu",
            "description": "",
            "items": [],
            "photo": "https://e.com/a.avif",
        },
    )
    assert response.status_code == 200
    assert response.get_json()["photo"] is None
