"""Convert recipe photos KitchenOwl can't store into JPEG (KitchenOwlPlus fork).

More and more recipe sites serve photos as AVIF. KitchenOwl only stores the formats in
``ALLOWED_FILE_EXTENSIONS`` (and the apps only show those), so AVIF photos used to be
dropped silently on import and refused on upload. Pillow reads AVIF, so we convert.
"""

from __future__ import annotations

import io

from PIL import Image

# Image types we convert: content types (downloads) and file extensions (uploads).
CONVERTIBLE_CONTENT_TYPES = {"image/avif"}
CONVERTIBLE_EXTENSIONS = {"avif"}

JPEG_QUALITY = 88


def needs_conversion(
    content_type: str | None = None, filename: str | None = None
) -> bool:
    """True for photos we store as JPEG instead (by content type or file name)."""
    if content_type:
        base = content_type.split(";", 1)[0].strip().lower()
        if base in CONVERTIBLE_CONTENT_TYPES:
            return True
    if filename and "." in filename:
        return filename.rsplit(".", 1)[1].lower() in CONVERTIBLE_EXTENSIONS
    return False


def to_jpeg(data: bytes) -> bytes | None:
    """``data`` as JPEG bytes, or None if it isn't a readable image.

    Pillow's decompression-bomb guard (``Image.MAX_IMAGE_PIXELS``) still applies.
    """
    try:
        with Image.open(io.BytesIO(data)) as image:
            image.load()
            if image.mode not in ("RGB", "L"):
                # JPEG has no alpha: flatten transparent areas onto white.
                rgba = image.convert("RGBA")
                flat = Image.new("RGB", rgba.size, (255, 255, 255))
                flat.paste(rgba, mask=rgba.getchannel("A"))
                image = flat
            out = io.BytesIO()
            image.save(out, format="JPEG", quality=JPEG_QUALITY, optimize=True)
            return out.getvalue()
    except OSError, ValueError, Image.DecompressionBombError:
        # OSError includes UnidentifiedImageError (not an image)
        return None
