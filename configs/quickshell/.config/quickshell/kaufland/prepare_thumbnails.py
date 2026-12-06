#!/usr/bin/env python3
"""Prepare visible product images for the catalog tiles."""

from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import sys
from tempfile import NamedTemporaryFile
from threading import Lock
from urllib.request import urlopen

from PIL import Image, ImageChops, ImageOps

from fetch_offers import thumbnail

MAX_DOWNLOAD = 6 * 1024 * 1024
output_lock = Lock()


def fit_photo(original):
    """Trim only uniform outer padding and keep the original image opacity."""
    image = ImageOps.exif_transpose(original).convert("RGBA")
    alpha = image.getchannel("A")
    if alpha.getextrema() == (255, 255):
        image = image.convert("RGB")
        backdrop = Image.new("RGB", image.size, "white")
        bounds = ImageChops.difference(image, backdrop).getbbox()
    else:
        bounds = alpha.getbbox()
    if bounds:
        image = image.crop(bounds)
    image.thumbnail((768, 768), Image.Resampling.LANCZOS)
    return image


def prepare(source, cache):
    result = source
    if not thumbnail(source):
        result = ""
    else:
        file = cache / (sha256(source.encode()).hexdigest() + ".png")
        try:
            if not file.is_file():
                with urlopen(source, timeout=6) as response:
                    data = response.read(MAX_DOWNLOAD + 1)
                if len(data) > MAX_DOWNLOAD:
                    raise ValueError("Image is too large")
                with Image.open(BytesIO(data)) as original:
                    image = fit_photo(original)
                with NamedTemporaryFile(dir=cache, suffix=".png", delete=False) as temporary:
                    staged = Path(temporary.name)
                    try:
                        image.save(temporary, "PNG")
                        temporary.close()
                        staged.replace(file)
                    finally:
                        staged.unlink(missing_ok=True)
            result = file.as_uri()
        except (OSError, ValueError, Image.DecompressionBombError):
            pass
    with output_lock:
        print(json.dumps({"url": source, "source": result}), flush=True)


def main():
    cache = Path(sys.argv[1]).resolve()
    cache.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        for line in sys.stdin:
            pool.submit(prepare, json.loads(line), cache)


if __name__ == "__main__":
    main()
