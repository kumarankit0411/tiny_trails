"""
Downloads real Creative Commons / Wikimedia Commons landscape reference photos
for Hanle, Changthang Plateau, IAO Observatory, Norbu La, Chisumle, Umling La & Demchok
into Art/Refs/RealWorld/Hanle/ and copies a review set to the artifacts directory
so the user can inspect and approve the exact real-world landscape before building!
"""

import json
import os
import subprocess
import urllib.parse

OUT_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Art/Refs/RealWorld/Hanle"
ART_DIR = "/Users/ankitk/.gemini/antigravity/brain/b7b4ea90-50f5-4642-a41a-2a49724523ae/real_refs"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(ART_DIR, exist_ok=True)

UA = "AdvCampSliceRefFetcher/1.0 (https://commons.wikimedia.org; local game art ref)"


def api_get(params: dict) -> dict:
    url = "https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode(params)
    res = subprocess.run(
        ["curl", "-sSL", "-A", UA, "--max-time", "20", url],
        capture_output=True, text=True, check=True,
    )
    return json.loads(res.stdout)


def search_commons(query: str, limit: int = 8) -> list:
    data = api_get({
        "action": "query",
        "format": "json",
        "generator": "search",
        "gsrnamespace": "6",
        "gsrsearch": query,
        "gsrlimit": str(limit),
        "prop": "imageinfo",
        "iiprop": "url|size|mime|extmetadata",
        "iiurlwidth": "1280",
    })
    pages = data.get("query", {}).get("pages", {})
    out = []
    for p in pages.values():
        infos = p.get("imageinfo", [])
        if not infos:
            continue
        ii = infos[0]
        mime = ii.get("mime", "")
        if mime not in ("image/jpeg", "image/png"):
            continue
        w = ii.get("width", 0)
        h = ii.get("height", 0)
        if w < 600 or h < 350 or w < h:  # prefer crisp landscape photos
            continue
        url = ii.get("thumburl") or ii.get("url")
        desc = ii.get("extmetadata", {}).get("ImageDescription", {}).get("value", "")
        out.append({
            "title": p.get("title", ""),
            "url": url,
            "width": w,
            "height": h,
            "desc": desc[:140],
        })
    return out


def download_file(url: str, local_path: str):
    subprocess.run(
        ["curl", "-sSL", "-A", UA, "--max-time", "25", "-o", local_path, url],
        check=True,
    )
    with open(local_path, "rb") as f:
        data = f.read()
    art_path = os.path.join(ART_DIR, os.path.basename(local_path))
    with open(art_path, "wb") as f:
        f.write(data)
    print(f"[OK] {os.path.basename(local_path)} ({len(data)//1024} KB)")


QUERIES = [
    ("01_hanle_valley", "Hanle valley Ladakh landscape"),
    ("02_hanle_village", "Hanle village Ladakh"),
    ("03_hanle_monastery", "Hanle monastery Ladakh"),
    ("04_iao_observatory", "Indian Astronomical Observatory Hanle dome"),
    ("05_changthang_plateau", "Changthang plateau road Ladakh"),
    ("06_umling_la", "Umling La pass Ladakh"),
    ("07_umling_la_sign", "Umling La 19024"),
    ("08_demchok", "Demchok Ladakh"),
]


def main():
    manifest = {}
    seen_titles = set()
    for prefix, q in QUERIES:
        print(f"\n=== Searching: {q} ===")
        hits = search_commons(q, limit=10)
        picked = []
        for idx, h in enumerate(hits):
            if h["title"] in seen_titles:
                continue
            seen_titles.add(h["title"])
            ext = ".png" if h["url"].lower().endswith(".png") else ".jpg"
            fname = f"{prefix}_{len(picked)+1}{ext}"
            fpath = os.path.join(OUT_DIR, fname)
            try:
                download_file(h["url"], fpath)
                h["local_file"] = fpath
                h["artifact_file"] = os.path.join(ART_DIR, fname)
                picked.append(h)
            except Exception as e:
                print(f"[WARN] Failed {h['title']}: {e}")
            if len(picked) >= 2:
                break
        manifest[prefix] = picked

    mpath = os.path.join(OUT_DIR, "manifest.json")
    with open(mpath, "w") as f:
        json.dump(manifest, f, indent=2)
    print(f"\nSaved manifest to {mpath}")


if __name__ == "__main__":
    main()
