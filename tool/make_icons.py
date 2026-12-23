"""Cuts the rendered icon into every size Android and iOS need.
Run after: flutter test tool/render_art_test.dart
"""
import json
import os

from PIL import Image

icon = Image.open("build/art/icon.png").convert("RGB")  # stores reject alpha
bg = Image.open("build/art/icon_bg.png").convert("RGB")
fg = Image.open("build/art/icon_fg.png")

ios = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
for item in json.load(open(f"{ios}/Contents.json"))["images"]:
    px = round(float(item["size"].split("x")[0]) * int(item["scale"][0]))
    icon.resize((px, px), Image.LANCZOS).save(f"{ios}/{item['filename']}")

res = "android/app/src/main/res"
for name, k in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
    folder = f"{res}/mipmap-{name}"
    os.makedirs(folder, exist_ok=True)
    small, layer = round(48 * k), round(108 * k)
    icon.resize((small, small), Image.LANCZOS).save(f"{folder}/ic_launcher.png")
    bg.resize((layer, layer), Image.LANCZOS).save(f"{folder}/ic_launcher_background.png")
    fg.resize((layer, layer), Image.LANCZOS).save(f"{folder}/ic_launcher_foreground.png")

os.makedirs("store", exist_ok=True)
icon.save("store/app_icon_1024.png")
icon.resize((512, 512), Image.LANCZOS).save("store/play_icon_512.png")
print("Icons written")
