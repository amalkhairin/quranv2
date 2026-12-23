"""Bangun aset data untuk aplikasi Flutter dari folder data/.

Hasil di app/assets/data/:
- surah/001.json ... 114.json  (ringkas, satu file per surat)
- index.json                   (versi data, daftar surat, juz, qari)
- doa.json

Aplikasi mengimpor aset ini ke SQLite satu kali saat pertama dibuka.
URL audio tidak disimpan per ayat; aplikasi menyusunnya dari folder qari
karena polanya seragam (diperiksa di sini).

Pakai: python scripts/build_assets.py   (jalankan build_data.py dulu)
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
OUT = ROOT / "app" / "assets" / "data"

# Naikkan angka ini setiap isi data berubah supaya aplikasi mengimpor ulang.
DATA_VERSION = 1

PARTIAL = re.compile(r"^https://cdn\.equran\.id/audio-partial/([^/]+)/(\d{3})(\d{3})\.mp3$")
FULL = re.compile(r"^https://cdn\.equran\.id/audio-full/([^/]+)/(\d{3})\.mp3$")


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def clean(text):
    # Karakter kontrol sisa encoding lama dan soft hyphen tidak berguna di layar.
    return text.replace("\x91", "‘").replace("\xad", "").strip()


def main():
    qari_names = load(DATA / "qari.json")
    folders = {}
    index_surah = []

    for n in range(1, 115):
        s = load(DATA / "surah" / f"{n:03}.json")

        for qid, url in s["audioFull"].items():
            m = FULL.match(url)
            assert m and int(m.group(2)) == n, url
            assert folders.setdefault(qid, m.group(1)) == m.group(1), url

        ayat = []
        for v in s["verses"]:
            a = v["number"]["inSurah"]
            for qid, url in v["audio"]["qari"].items():
                m = PARTIAL.match(url)
                assert m and int(m.group(2)) == n and int(m.group(3)) == a, url
                assert folders[qid] == m.group(1), url
            meta = v["meta"]
            sajda = 2 if meta["sajda"]["obligatory"] else 1 if meta["sajda"]["recommended"] else 0
            ayat.append({
                "a": a,
                "q": v["number"]["inQuran"],
                "j": meta["juz"],
                "p": meta["page"],
                "sj": sajda,
                "ar": v["text"]["arab"].lstrip("﻿").strip(),
                "lt": clean(v["text"]["transliteration"]["id"]),
                "id": clean(v["translation"]["id"]),
                "en": clean(v["translation"]["en"]),
                "ts": clean(v["tafsir"]["id"]["short"]),
                "tl": clean(v["tafsir"]["id"]["long"]),
            })
        assert len(ayat) == s["numberOfVerses"], n

        info = {
            "n": n,
            "ar": s["name"]["short"],
            "lt": s["name"]["transliteration"]["id"],
            "arti": s["name"]["translation"]["id"],
            "artiEn": s["name"]["translation"]["en"],
            "rev": s["revelation"]["id"],
            "v": s["numberOfVerses"],
            "desc": clean(s["tafsir"]["id"]),
            "pb": bool(s.get("preBismillah")),
        }
        index_surah.append(info)
        write(OUT / "surah" / f"{n:03}.json", {**info, "ayat": ayat})

    juz = [
        {"j": j["juz"], "ss": j["start"]["surah"], "sa": j["start"]["ayah"],
         "es": j["end"]["surah"], "ea": j["end"]["ayah"], "t": j["totalVerses"]}
        for j in load(DATA / "juz.json")
    ]
    qari = [{"id": qid, "name": qari_names[qid], "folder": folders[qid]} for qid in sorted(folders)]

    doa = [
        {"id": d["id"], "g": clean(d["grup"]), "nama": clean(d["nama"]), "ar": d["ar"].strip(),
         "tr": clean(d["tr"]), "idn": clean(d["idn"]), "tentang": clean(d.get("tentang") or "")}
        for d in load(DATA / "doa.json")
    ]

    total = sum(s["v"] for s in index_surah)
    assert len(index_surah) == 114 and total == 6236 and len(juz) == 30 and len(qari) == 6

    write(OUT / "index.json", {
        "version": DATA_VERSION,
        "totalAyat": total,
        "surah": [{k: s[k] for k in ("n", "lt", "v")} for s in index_surah],
        "juz": juz,
        "qari": qari,
    })
    write(OUT / "doa.json", doa)

    size = sum(p.stat().st_size for p in OUT.rglob("*.json"))
    print(f"Selesai: 114 surah, {total} ayat, {len(juz)} juz, {len(qari)} qari, {len(doa)} doa, "
          f"{size / 1e6:.1f} MB -> {OUT}")


if __name__ == "__main__":
    main()
