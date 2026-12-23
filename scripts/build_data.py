"""Bangun data Al-Quran offline.

Data utama dari api.quran.gading.dev, ditambah dari equran.id:
- latin (gaya Kemenag)       -> verses[].text.transliteration.id
- audio per ayat (6 qari)    -> verses[].audio.qari
- audio satu surat (6 qari)  -> audioFull
- doa                        -> doa.json

Respons mentah di-cache di .cache/raw supaya script bisa dijalankan ulang
tanpa download ulang. Hapus folder itu untuk memaksa download baru.

Pakai: python scripts/build_data.py
"""

import json
import re
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache" / "raw"
OUT = ROOT / "data"

GADING = "https://api.quran.gading.dev"
EQURAN = "https://equran.id/api"


def fetch_json(url, cache_file, retries=4):
    if cache_file.exists():
        return json.loads(cache_file.read_text(encoding="utf-8"))
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "quran-offline-builder"})
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            cache_file.parent.mkdir(parents=True, exist_ok=True)
            cache_file.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
            time.sleep(0.2)
            return data
        except Exception as e:
            if attempt == retries - 1:
                raise RuntimeError(f"Gagal mengambil {url}: {e}") from e
            time.sleep(2 ** attempt)


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


def qari_name(url):
    # https://cdn.equran.id/audio-partial/Misyari-Rasyid-Al-Afasi/001001.mp3 -> Misyari Rasyid Al Afasi
    return re.search(r"/audio-(?:partial|full)/([^/]+)/", url).group(1).replace("-", " ")


def build_surah(n, qari):
    gading = fetch_json(f"{GADING}/surah/{n}", CACHE / "gading" / f"{n:03}.json")["data"]
    equran = fetch_json(f"{EQURAN}/v2/surat/{n}", CACHE / "equran" / f"{n:03}.json")["data"]

    verses = gading["verses"]
    ayat = equran["ayat"]
    if len(verses) != len(ayat):
        raise ValueError(f"Surah {n}: jumlah ayat beda (gading {len(verses)}, equran {len(ayat)})")

    for verse, a in zip(verses, ayat):
        if verse["number"]["inSurah"] != a["nomorAyat"]:
            raise ValueError(f"Surah {n}: nomor ayat tidak cocok ({verse['number']['inSurah']} vs {a['nomorAyat']})")
        verse["text"]["arab"] = verse["text"]["arab"].lstrip("﻿")
        verse["text"]["transliteration"]["id"] = a["teksLatin"].strip()
        verse["audio"]["qari"] = a["audio"]
        for qid, url in a["audio"].items():
            qari.setdefault(qid, qari_name(url))

    gading["audioFull"] = equran["audioFull"]
    return gading


def main():
    qari = {}
    index = []
    juz = {}

    for n in range(1, 115):
        surah = build_surah(n, qari)
        write_json(OUT / "surah" / f"{n:03}.json", surah)

        index.append({k: surah[k] for k in ("number", "sequence", "numberOfVerses", "name", "revelation", "tafsir", "audioFull")})

        for v in surah["verses"]:
            j = v["meta"]["juz"]
            ref = {"surah": n, "ayah": v["number"]["inSurah"], "inQuran": v["number"]["inQuran"]}
            entry = juz.setdefault(j, {"juz": j, "start": ref, "end": ref, "totalVerses": 0})
            entry["end"] = ref
            entry["totalVerses"] += 1

        print(f"[{n:3}/114] {surah['name']['transliteration']['id']} ({surah['numberOfVerses']} ayat)")

    doa = fetch_json(f"{EQURAN}/doa", CACHE / "equran" / "doa.json")

    write_json(OUT / "surah.json", index)
    write_json(OUT / "juz.json", [juz[k] for k in sorted(juz)])
    write_json(OUT / "qari.json", qari)
    write_json(OUT / "doa.json", doa["data"])

    total = sum(s["numberOfVerses"] for s in index)
    print(f"\nSelesai: 114 surah, {total} ayat, {len(juz)} juz, {len(doa['data'])} doa -> {OUT}")


if __name__ == "__main__":
    main()
