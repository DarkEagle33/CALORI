"""In-memory image validation, MIME/magic byte verification, and decompression bomb protection.

CALORI Image Security:
- Validates file signature (magic bytes) against expected formats (JPEG, PNG, WebP).
- Reads frame dimensions directly from format headers without decompressing full pixel arrays.
- Protects against oversized payloads (HTTP 413) and decompression bombs (HTTP 422).
- Zero disk retention: operations run boundedly in-memory.

ARCHITECTURAL DISTINCTION:
This validator performs fast pre-screening verification via magic byte file signatures, segment parsing,
and header dimension extraction. It deliberately does NOT decompress raster pixel arrays into memory
(to prevent CPU/RAM denial-of-service before AI submission). Full raster decoding is handled by
the downstream vision engine. Header parsing must not be represented as full raster decoding validation.
"""

from __future__ import annotations

import io
import struct
from dataclasses import dataclass


# ==============================================================================
# Validation Error Types
# ==============================================================================


class ImageValidationError(Exception):
    """Base exception for image validation failures."""

    def __init__(self, message: str, status_code: int = 422) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code


class ImageSizeExceededError(ImageValidationError):
    """Payload exceeds maximum permitted byte size (HTTP 413)."""

    def __init__(self, message: str) -> None:
        super().__init__(message, status_code=413)


class InvalidImageSignatureError(ImageValidationError):
    """File signature does not match declared MIME or allowed image formats (HTTP 415)."""

    def __init__(self, message: str) -> None:
        super().__init__(message, status_code=415)


class ImageDimensionError(ImageValidationError):
    """Dimensions violate minimum or maximum boundaries (HTTP 422)."""


class DecompressionBombError(ImageValidationError):
    """Total pixel count exceeds safety threshold (HTTP 422)."""


class CorruptedImageError(ImageValidationError):
    """Image header or frame metadata is truncated or corrupt (HTTP 422)."""


# ==============================================================================
# Validation Result
# ==============================================================================


@dataclass(frozen=True)
class ImageValidationResult:
    """Validated image metadata."""

    format: str  # 'jpeg', 'png', 'webp'
    width: int
    height: int
    size_bytes: int
    mime_type: str

    @property
    def total_pixels(self) -> int:
        return self.width * self.height


# ==============================================================================
# Format Headers and Dimension Parsers
# ==============================================================================

JPEG_SOI = b"\xff\xd8"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
RIFF_SIGNATURE = b"RIFF"
WEBP_SIGNATURE = b"WEBP"


def _parse_jpeg_dimensions(data: bytes) -> tuple[int, int]:
    """Parse JPEG dimensions from SOF markers (SOF0..SOF15 except DHT/JPG/DAC)."""
    if len(data) < 4 or not data.startswith(JPEG_SOI):
        raise CorruptedImageError("Not a valid JPEG stream.")

    stream = io.BytesIO(data)
    stream.seek(2)  # Skip SOI

    # SOF markers carrying width and height
    sof_markers = {
        0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7,
        0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
    }

    while True:
        marker_prefix = stream.read(1)
        if not marker_prefix:
            break
        if marker_prefix != b"\xff":
            continue

        marker_byte = stream.read(1)
        while marker_byte == b"\xff":
            marker_byte = stream.read(1)

        if not marker_byte:
            break

        marker = marker_byte[0]
        # Ignore standalone markers: RST0-7 (0xD0-0xD7), SOI (0xD8), EOI (0xD9)
        if marker in (0xD8, 0xD9) or 0xD0 <= marker <= 0xD7:
            continue

        length_bytes = stream.read(2)
        if len(length_bytes) < 2:
            break
        length = struct.unpack(">H", length_bytes)[0]
        if length < 2:
            raise CorruptedImageError("Corrupt JPEG marker length.")

        if marker in sof_markers:
            payload = stream.read(5)
            if len(payload) < 5:
                raise CorruptedImageError("Truncated JPEG SOF segment.")
            # Format: precision (1B), height (2B), width (2B)
            _, height, width = struct.unpack(">BHH", payload)
            return width, height

        # Skip marker payload
        stream.seek(length - 2, io.SEEK_CUR)

    raise CorruptedImageError("Could not find valid JPEG SOF segment for dimensions.")


def _parse_png_dimensions(data: bytes) -> tuple[int, int]:
    """Parse PNG dimensions from IHDR chunk."""
    if len(data) < 24 or not data.startswith(PNG_SIGNATURE):
        raise CorruptedImageError("Not a valid PNG stream.")

    # Bytes 12-16 must be IHDR
    chunk_type = data[12:16]
    if chunk_type != b"IHDR":
        raise CorruptedImageError("Expected PNG IHDR chunk.")

    width, height = struct.unpack(">II", data[16:24])
    return width, height


def _parse_webp_dimensions(data: bytes) -> tuple[int, int]:
    """Parse WebP dimensions from VP8, VP8L, or VP8X chunks."""
    if len(data) < 30 or not (data.startswith(RIFF_SIGNATURE) and data[8:12] == WEBP_SIGNATURE):
        raise CorruptedImageError("Not a valid WebP stream.")

    format_chunk = data[12:16]
    if format_chunk == b"VP8 ":
        # Lossy VP8
        keyframe = data[23:26]
        if keyframe != b"\x9d\x01\x2a":
            raise CorruptedImageError("Invalid VP8 keyframe signature.")
        width, height = struct.unpack("<HH", data[26:30])
        return width & 0x3FFF, height & 0x3FFF
    elif format_chunk == b"VP8L":
        # Lossless VP8L
        if data[20] != 0x2F:
            raise CorruptedImageError("Invalid VP8L signature.")
        b0, b1, b2, b3 = struct.unpack("<BBBB", data[21:25])
        width = 1 + (((b1 & 0x3F) << 8) | b0)
        height = 1 + (((b3 & 0x0F) << 10) | (b2 << 2) | ((b1 & 0xC0) >> 6))
        return width, height
    elif format_chunk == b"VP8X":
        # Extended VP8X
        width = 1 + struct.unpack("<I", data[24:27] + b"\x00")[0]
        height = 1 + struct.unpack("<I", data[27:30] + b"\x00")[0]
        return width, height

    raise CorruptedImageError("Unsupported WebP subformat.")


# ==============================================================================
# Public Validator
# ==============================================================================


def validate_image_bytes(
    image_bytes: bytes,
    claimed_mime_type: str | None = None,
    max_bytes: int = 5 * 1024 * 1024,
    min_dimension: int = 10,
    max_dimension: int = 4096,
    max_pixels: int = 16_000_000,
) -> ImageValidationResult:
    """Validate raw image bytes for signature, dimensions, size, and decompression bomb protection.

    Does not decompress pixel arrays into memory.
    """
    if not image_bytes:
        raise ImageValidationError("Image payload is empty.", status_code=422)

    # 1. Payload size check
    size = len(image_bytes)
    if size > max_bytes:
        raise ImageSizeExceededError(
            f"Image payload size ({size} bytes) exceeds maximum limit of {max_bytes} bytes (5 MB)."
        )

    # 2. Magic byte / Signature detection
    detected_format: str
    detected_mime: str
    width: int
    height: int

    if image_bytes.startswith(JPEG_SOI):
        detected_format = "jpeg"
        detected_mime = "image/jpeg"
        width, height = _parse_jpeg_dimensions(image_bytes)
    elif image_bytes.startswith(PNG_SIGNATURE):
        detected_format = "png"
        detected_mime = "image/png"
        width, height = _parse_png_dimensions(image_bytes)
    elif image_bytes.startswith(RIFF_SIGNATURE) and len(image_bytes) >= 12 and image_bytes[8:12] == WEBP_SIGNATURE:
        detected_format = "webp"
        detected_mime = "image/webp"
        width, height = _parse_webp_dimensions(image_bytes)
    else:
        raise InvalidImageSignatureError(
            "Unsupported or invalid image file signature. Only sanitized JPEG, PNG, or WebP images are permitted."
        )

    # 3. Check consistency with claimed MIME if supplied
    if claimed_mime_type:
        normalized_claimed = claimed_mime_type.lower().strip()
        # Accept image/jpg as alias for image/jpeg
        if normalized_claimed == "image/jpg":
            normalized_claimed = "image/jpeg"
        if normalized_claimed != detected_mime:
            raise InvalidImageSignatureError(
                f"Client claimed MIME type '{claimed_mime_type}' does not match actual signature '{detected_mime}'."
            )

    # 4. Dimension bounds check
    if width < min_dimension or height < min_dimension:
        raise ImageDimensionError(
            f"Image dimensions ({width}x{height}) are smaller than minimum allowed {min_dimension}x{min_dimension}."
        )

    if width > max_dimension or height > max_dimension:
        raise ImageDimensionError(
            f"Image dimensions ({width}x{height}) exceed maximum allowed {max_dimension}x{max_dimension}."
        )

    # 5. Decompression bomb guard
    total_pixels = width * height
    if total_pixels > max_pixels:
        raise DecompressionBombError(
            f"Image pixel count ({total_pixels}) exceeds safe processing threshold of {max_pixels} pixels."
        )

    return ImageValidationResult(
        format=detected_format,
        width=width,
        height=height,
        size_bytes=size,
        mime_type=detected_mime,
    )
