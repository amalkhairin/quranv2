"""Bangun data tajwid berwarna untuk aplikasi.

Sumber: quran.com API v4
- /quran/verses/uthmani          -> teks Utsmani (rasm mushaf) yang bersih
- /quran/verses/uthmani_tajweed  -> teks yang sama dengan tag hukum tajwid

Teks bertag dari quran.com memakai beberapa karakter khusus untuk font mereka
(mis. U+0672 sebagai alif kecil, U+066E sebagai ya tanpa titik) dan ada sedikit
cacat (mis. tanda '>' nyasar di 32:3). Karena itu teks yang DITAMPILKAN adalah
teks Utsmani bersih, lalu tag tajwid dipindahkan ke teks itu dengan
penjajaran per karakter (difflib). Script memeriksa hasilnya dan gagal kalau
ada yang janggal.

Hasil: app/assets/data/tajwid/001.json ... 114.json
  {"n": 1, "r": [kode hukum...], "ayat": [{"t": teks, "s": [awal, akhir, hukum, ...]}]}
  - awal/akhir: indeks unit UTF-16 (sama dengan indeks String di Dart) di "t"
  - hukum: indeks ke daftar "r"

Pakai: python scripts/build_tajweed.py
"""

import difflib
import json
import re
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache" / "raw" / "tajweed"
OUT = ROOT / "app" / "assets" / "data" / "tajwid"
SURAH_DIR = ROOT / "app" / "assets" / "data" / "surah"
API = "https://api.quran.com/api/v4/quran/verses"

# Urutan ini dipakai juga di aplikasi (lib/features/tajweed/tajweed.dart).
RULES = [
    "ham_wasl", "laam_shamsiyah", "slnt",
    "madda_normal", "madda_permissible", "madda_obligatory", "madda_necessary",
    "ghunnah", "ikhafa", "ikhafa_shafawi", "iqlab",
    "idgham_ghunnah", "idgham_wo_ghunnah", "idgham_shafawi",
    "idgham_mutajanisayn", "idgham_mutaqaribayn",
    "qalaqah",
]

# Karakter yang boleh muncul di teks tampilan (semua ada di font Amiri Quran;
# diperiksa terpisah di akhir script).
SAME_SRC = str.maketrans({"ٲ": "ٰ", "ٮ": "ى", "‌": " "})
SAME_DST = str.maketrans({"۟": "ْ", "۠": "ْ"})

ALLOWED = re.compile(r"^[  ء-غـ-ٰٕٱۖ-ۭ]+$")


def fetch(kind, n):
    path = CACHE / f"{'qc' if kind == 'uthmani_tajweed' else 'qcu'}_{n:03}.json"
    if not path.exists():
        url = f"{API}/{kind}?chapter_number={n}"
        for attempt in range(4):
            try:
                req = urllib.request.Request(url, headers={"User-Agent": "quran-offline-builder"})
                with urllib.request.urlopen(req, timeout=60) as resp:
                    data = resp.read()
                json.loads(data)
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
                time.sleep(0.2)
                break
            except Exception as e:
                if attempt == 3:
                    raise RuntimeError(f"Gagal mengambil {url}: {e}") from e
                time.sleep(2 ** attempt)
    return json.loads(path.read_text(encoding="utf-8"))["verses"]


# Tag rusak di sumber: (ayat, teks rusak, perbaikan). ىٰ pada ٱفْتَرَىٰهُ adalah mad thabi'i.
FIXES = [
    ("32:3", "فْتَرَ>ٮٰ</tajweed>", "فْتَرَ<tajweed class=madda_normal>ٮٰ</tajweed>"),
]


def parse_tagged(text, key=None):
    """Teks bertag -> (teks polos, hukum per karakter). Tag bersarang: yang terdalam menang.
    Nomor ayat (<span class=end>..</span>) dibuang."""
    for k, bad, good in FIXES:
        if k == key:
            if bad not in text:
                raise ValueError(f"{key}: perbaikan tidak berlaku lagi, periksa sumber")
            text = text.replace(bad, good)
    text = re.sub(r"<span class=end>[^<]*</span>", "", text)
    chars, rules, stack = [], [], []
    i = 0
    while i < len(text):
        m = re.match(r"<tajweed class=([a-z_]+)>|</tajweed>", text[i:])
        if m:
            if m.group(1):
                if m.group(1) not in RULES:
                    raise ValueError(f"Hukum tidak dikenal: {m.group(1)}")
                stack.append(RULES.index(m.group(1)))
            else:
                if not stack:
                    raise ValueError("Tag penutup tanpa pembuka")
                stack.pop()
            i += m.end()
            continue
        if text[i] == "<":
            raise ValueError(f"Tag tidak dikenal: {text[i:i + 30]!r}")
        chars.append(text[i])
        rules.append(stack[-1] if stack else None)
        i += 1
    if stack:
        raise ValueError("Tag tidak tertutup")
    # Sumber kadang menaruh tanda waqaf sebelum wau/ya kecil (mad shilah), mis. "لَهُۖۥ";
    # di teks Utsmani urutannya "لَهُۥ ۖ". Tukar supaya hukum mad-nya tidak hilang saat dijajarkan.
    for i in range(len(chars) - 1):
        if "ۖ" <= chars[i] <= "ۜ" and chars[i + 1] in "ۥۦ":
            chars[i], chars[i + 1] = chars[i + 1], chars[i]
            rules[i], rules[i + 1] = rules[i + 1], rules[i]
    # Spasi di ujung (sebelum nomor ayat) tidak ikut.
    while chars and chars[-1] == " ":
        chars.pop()
        rules.pop()
    return "".join(chars), rules


def transfer(src, src_rules, dst):
    """Pindahkan hukum per karakter dari src ke dst (teks hampir sama)."""
    out = [None] * len(dst)
    sm = difflib.SequenceMatcher(None, src, dst, autojunk=False)
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "equal" or (op == "replace" and i2 - i1 == j2 - j1):
            for k in range(j2 - j1):
                out[j1 + k] = src_rules[i1 + k]
        elif op == "replace":
            # Panjang beda (mis. "أ" -> "ـٔ"): pakai hukum sumber kalau seragam.
            kinds = set(src_rules[i1:i2])
            if len(kinds) == 1:
                for j in range(j1, j2):
                    out[j] = src_rules[i1]
        elif op == "insert":
            # Karakter tambahan di tengah satu bagian berhukum ikut hukum itu.
            left = src_rules[i1 - 1] if i1 > 0 else None
            right = src_rules[i1] if i1 < len(src) else None
            if left is not None and left == right:
                for j in range(j1, j2):
                    out[j] = left
        # delete: karakter sumber tidak ada di teks tampilan.
    return out


def runs(rules):
    spans = []
    start = 0
    for i in range(1, len(rules) + 1):
        if i == len(rules) or rules[i] != rules[start]:
            if rules[start] is not None:
                spans += [start, i, rules[start]]
            start = i
    return spans


def utf16_len(s):
    return len(s.encode("utf-16-le")) // 2


def main():
    total = 0
    src_tagged = dst_tagged = 0
    src_runs = dst_runs = 0
    per_rule_src = [0] * len(RULES)
    per_rule_dst = [0] * len(RULES)
    chars = set()
    max_diff = 0
    for n in range(1, 115):
        tj = fetch("uthmani_tajweed", n)
        ut = fetch("uthmani", n)
        expected = len(json.loads((SURAH_DIR / f"{n:03}.json").read_text(encoding="utf-8"))["ayat"])
        if not (len(tj) == len(ut) == expected):
            raise ValueError(f"Surah {n}: jumlah ayat beda ({len(tj)}, {len(ut)}, {expected})")
        ayat = []
        for a, (v, u) in enumerate(zip(tj, ut), start=1):
            key = f"{n}:{a}"
            if v["verse_key"] != key or u["verse_key"] != key:
                raise ValueError(f"Urutan ayat salah di {key}")
            src, src_rules = parse_tagged(v["text_uthmani_tajweed"], key)
            dst = u["text_uthmani"].strip()
            if not ALLOWED.match(dst):
                raise ValueError(f"{key}: karakter tak terduga di teks Utsmani")
            if utf16_len(dst) != len(dst):
                raise ValueError(f"{key}: ada karakter di luar BMP")
            # Kemiripan dihitung setelah menyamakan karakter pengganti yang sudah diketahui.
            # Sisa perbedaan hanya ejaan (mis. ٱلْأَخِرَةِ / ٱلْـَٔاخِرَةِ, مَثَلاً / مَثَلًا); paling banyak 11 karakter.
            sm = difflib.SequenceMatcher(None, src.translate(SAME_SRC), dst.translate(SAME_DST), autojunk=False)
            diff = sum(max(i2 - i1, j2 - j1) for op, i1, i2, j1, j2 in sm.get_opcodes() if op != "equal")
            max_diff = max(max_diff, diff)
            if diff > 12:
                raise ValueError(f"{key}: teks bertag terlalu berbeda ({diff} karakter)")
            rules = transfer(src, src_rules, dst)
            spans = runs(rules)
            chars.update(dst)

            total += 1
            src_tagged += sum(r is not None for r in src_rules)
            dst_tagged += sum(r is not None for r in rules)
            sr = runs(src_rules)
            src_runs += len(sr) // 3
            dst_runs += len(spans) // 3
            for k in range(2, len(sr), 3):
                per_rule_src[sr[k]] += 1
            for k in range(2, len(spans), 3):
                per_rule_dst[spans[k]] += 1
            ayat.append({"t": dst, "s": spans})
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / f"{n:03}.json").write_text(
            json.dumps({"n": n, "r": RULES, "ayat": ayat}, ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8")

    assert total == 6236, total
    print(f"{total} ayat. Karakter berhukum: sumber {src_tagged}, hasil {dst_tagged} "
          f"({dst_tagged / src_tagged:.2%}). Bagian berhukum: {src_runs} -> {dst_runs}. "
          f"Selisih ejaan terbesar {max_diff} karakter.")
    for i, name in enumerate(RULES):
        print(f"  {name:22} {per_rule_src[i]:6} -> {per_rule_dst[i]:6}")
        # Setiap hukum harus tetap utuh (selisih kecil hanya dari karakter yang dirapikan).
        if per_rule_dst[i] < per_rule_src[i] * 0.99:
            raise ValueError(f"Terlalu banyak bagian {name} yang hilang")
    check_font(chars)
    size = sum(p.stat().st_size for p in OUT.glob("*.json"))
    print(f"Selesai: {size / 1e6:.2f} MB -> {OUT}")


def check_font(chars):
    from fontTools.ttLib import TTFont
    font = TTFont(ROOT / "app" / "assets" / "fonts" / "AmiriQuran-Regular.ttf")
    cmap = font.getBestCmap()
    missing = sorted(c for c in chars if ord(c) not in cmap)
    if missing:
        raise ValueError("Tidak ada di font: " + " ".join(f"U+{ord(c):04X}" for c in missing))
    print(f"Font Amiri Quran punya semua {len(chars)} karakter.")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
