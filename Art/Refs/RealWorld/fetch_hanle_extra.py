"""Fetch the specific Wikimedia Commons files for IAO Hanle Observatory, Hanle Valley & Umling La."""
import json
import os
import subprocess
import urllib.parse

OUT_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Art/Refs/RealWorld/Hanle"
ART_DIR = "/Users/ankitk/.gemini/antigravity/brain/b7b4ea90-50f5-4642-a41a-2a49724523ae/real_refs"
UA = "AdvCampSliceRefFetcher/1.0 (https://commons.wikimedia.org; local game art ref)"


def api_get(params: dict) -> dict:
    url = "https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode(params)
    res = subprocess.run(["curl", "-sSL", "-A", UA, "--max-time", "20", url], capture_output=True, text=True, check=True)
    return json.loads(res.stdout)


def fetch_query(prefix: str, query: str, count: int = 2):
    data = api_get({
        "action": "query",
        "format": "json",
        "generator": "search",
        "gsrnamespace": "6",
        "gsrsearch": query,
        "gsrlimit": "12",
        "prop": "imageinfo",
        "iiprop": "url|size|mime",
        "iiurlwidth": "1280",
    })
    pages = data.get("query", {}).get("pages", {})
    n = 0
    for p in pages.values():
        infos = p.get("imageinfo", [])
        if not infos:
            continue
        ii = infos[0]
        if ii.get("mime") not in ("image/jpeg", "image/png"):
            continue
        w, h = ii.get("width", 0), ii.get("height", 0)
        if w < 600 or w < h:
            continue
        url = ii.get("thumburl") or ii.get("url")
        n += 1
        ext = ".png" if url.lower().endswith(".png") else ".jpg"
        fname = f"{prefix}_{n}{ext}"
        fpath = os.path.join(OUT_DIR, fname)
        subprocess.run(["curl", "-sSL", "-A", UA, "--max-time", "25", "-o", fpath, url], check=True)
        sz = os.path.getsize(fpath)
        if sz < 25000:
            os.remove(fpath)
            n -= 1
            continue
        with open(fpath, "rb") as src, open(os.path.join(ART_DIR, fname), "wb") as dst:
            dst.write(src.read())
        print(f"[OK] {fname} ({sz//1024} KB) <- {p.get('title')}")
        if n >= count:
            break


if __name__ == "__main__":
    fetch_query("01_hanle_valley", "Hanle Ladakh", 2)
    fetch_query("04_iao_observatory", "Himalayan Chandra Telescope", 2)
    fetch_query("04b_iao_hanle", "Hanle observatory", 2)
    fetch_query("06b_umling_la", "Umling La", 2)
