"""Clean up irrelevant search hits and fetch exact verified Wikimedia Commons photos."""
import json
import os
import subprocess
import urllib.parse

OUT_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Art/Refs/RealWorld/Hanle"
ART_DIR = "/Users/ankitk/.gemini/antigravity/brain/b7b4ea90-50f5-4642-a41a-2a49724523ae/real_refs"
UA = "AdvCampSliceRefFetcher/1.0 (https://commons.wikimedia.org; local game art ref)"

# Remove non-landscape / off-topic hits
REMOVE = [
    "01_hanle_valley_1.jpg", "01_hanle_valley_2.jpg", "02_hanle_village_1.jpg",
    "04b_iao_hanle_1.jpg", "04b_iao_hanle_2.jpg", "06_umling_la_1.jpg",
    "06_umling_la_2.jpg", "06b_umling_la_1.jpg", "06b_umling_la_2.jpg",
    "08_demchok_1.jpg", "08_demchok_2.jpg",
]
for fn in REMOVE:
    for d in (OUT_DIR, ART_DIR):
        p = os.path.join(d, fn)
        if os.path.exists(p):
            os.remove(p)

# Fetch exact known Wikimedia Commons landscape files
EXACT_FILES = [
    ("06_umling_la_plateau.jpg", "File:Umling La Summit - Rickshaws.jpg"),
    ("01_hanle_wide_valley.jpg", "File:Hanle Valley.jpg"),
    ("04_iao_hill_view.jpg", "File:Indian Astronomical Observatory, Hanle.jpg"),
]


def fetch_exact(out_name: str, file_title: str):
    url = "https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode({
        "action": "query",
        "format": "json",
        "titles": file_title,
        "prop": "imageinfo",
        "iiprop": "url|size",
        "iiurlwidth": "1280",
    })
    res = subprocess.run(["curl", "-sSL", "-A", UA, "--max-time", "20", url], capture_output=True, text=True, check=True)
    data = json.loads(res.stdout)
    for p in data.get("query", {}).get("pages", {}).values():
        infos = p.get("imageinfo", [])
        if not infos:
            print(f"[MISS] {file_title}")
            return
        img_url = infos[0].get("thumburl") or infos[0].get("url")
        fpath = os.path.join(OUT_DIR, out_name)
        subprocess.run(["curl", "-sSL", "-A", UA, "--max-time", "25", "-o", fpath, img_url], check=True)
        sz = os.path.getsize(fpath)
        if sz < 20000:
            os.remove(fpath)
            print(f"[SMALL] {file_title}")
            return
        with open(fpath, "rb") as src, open(os.path.join(ART_DIR, out_name), "wb") as dst:
            dst.write(src.read())
        print(f"[OK] {out_name} ({sz//1024} KB)")


for out_name, title in EXACT_FILES:
    fetch_exact(out_name, title)
