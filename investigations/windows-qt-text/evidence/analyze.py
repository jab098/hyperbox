"""Reproduce pixel counts from synthetic Windows captures."""
from collections import Counter
from pathlib import Path
import json
from PIL import Image, ImageChops

HERE = Path(__file__).parent
REGIONS = {
    "sidebar Drafts": (177, 302, 245, 331),
    "sidebar Starred": (177, 208, 250, 237),
    "list sender": (580, 213, 705, 241),
    "toolbar Archive": (1170, 24, 1244, 47),
    "reader subject": (1138, 80, 1485, 113),
    "body first line": (1165, 492, 1839, 519),
}
results = {}
for condition in ("native", "freetype"):
    image = Image.open(HERE / "release-demo" / f"{condition}.png").convert("RGB")
    samples = {}
    for name, box in REGIONS.items():
        pixels = list(image.crop(box).get_flattened_data())
        background = Counter(pixels).most_common(1)[0][0]
        ink = [pixel for pixel in pixels if max(abs(pixel[i] - background[i]) for i in range(3)) > 15]
        chromatic = [pixel for pixel in ink if max(pixel) - min(pixel) > 10]
        samples[name] = {"background": background, "ink": len(ink), "chromatic": len(chromatic),
                         "fraction_chromatic": round(len(chromatic)/len(ink), 4),
                         "max_chroma": max(max(pixel)-min(pixel) for pixel in ink)}
    results[condition] = samples

matrix = HERE / "windows-matrix"
off = Image.open(matrix / "native-standard-1.5.png").convert("RGB")
on = Image.open(matrix / "native-cleartype-1.5.png").convert("RGB")
for col, name in enumerate(("native-default", "native-no-hinting", "native-untranslated", "qt", "curve")):
    box = (150*col, 38, 150*(col+1), 380)
    diff = ImageChops.difference(off.crop(box), on.crop(box))
    results.setdefault("cleartype_off_vs_on_changed_pixels", {})[name] = sum(
        pixel != (0, 0, 0) for pixel in diff.get_flattened_data())
print(json.dumps(results, indent=2))
