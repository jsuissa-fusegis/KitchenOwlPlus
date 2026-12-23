"""KitchenOwlPlus: AVIF photos are converted to JPEG."""

import io

from PIL import Image

from app.service.image_conversion import needs_conversion, to_jpeg


def avif_bytes(mode="RGB"):
    out = io.BytesIO()
    color = (200, 80, 20, 128) if mode == "RGBA" else (200, 80, 20)
    Image.new(mode, (40, 30), color).save(out, format="AVIF")
    return out.getvalue()


def test_needs_conversion():
    assert needs_conversion("image/avif")
    assert needs_conversion("image/avif; charset=binary")
    assert needs_conversion(None, "photo.AVIF")
    assert not needs_conversion("image/jpeg", "photo.jpg")
    assert not needs_conversion(None, "photo")
    assert not needs_conversion()


def test_to_jpeg_converts_avif():
    jpeg = to_jpeg(avif_bytes())
    with Image.open(io.BytesIO(jpeg)) as image:
        assert image.format == "JPEG"
        assert image.size == (40, 30)


def test_to_jpeg_flattens_transparency():
    jpeg = to_jpeg(avif_bytes("RGBA"))
    with Image.open(io.BytesIO(jpeg)) as image:
        assert image.mode == "RGB"


def test_to_jpeg_rejects_non_images():
    assert to_jpeg(b"<html>not an image</html>") is None
