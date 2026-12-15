#!/usr/bin/env python3
"""Build Resources/hadiths.json for DailyHadith.

Source: fawazahmed0/hadith-api (Unlicense), https://github.com/fawazahmed0/hadith-api

Selection rules (authenticity first):
  * Collection: Sahih al-Bukhari only. Every hadith in it is Sahih by scholarly
    consensus, and its numbering matches sunnah.com (https://sunnah.com/bukhari:N),
    so the reference number and the source link are always the same hadith.
  * Popularity / strength: keep only hadiths whose Bangla text cites Sahih Muslim
    as well, i.e. "muttafaqun 'alayh" (agreed upon by Bukhari and Muslim), the
    highest grade of authenticity and the most widely quoted hadiths.
  * Quality: a translation must exist in all nine languages, the Bangla text must
    not contain chapter headings (no Arabic script inside it), the English must be
    a narrated saying, and the text must be short enough to read in a notification.

Sahih Muslim is NOT included: in this dataset its numbers are sequential and do not
match the standard (Fuad Abdul Baqi) numbering used by sunnah.com, so links and
reference numbers would point to the wrong hadith.

Usage:  python3 -I scripts/build_dataset.py <download-dir> <output.json>
The download dir is filled automatically if the files are missing.
"""
import json
import os
import re
import sys
import urllib.request

BASE = "https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions"
LANGS = ["ara", "ben", "eng", "urd", "ind", "tur", "fra", "rus", "tam"]
ARABIC = re.compile(r"[؀-ۿ]")


def load(d, lang):
    path = os.path.join(d, f"{lang}-bukhari.json")
    if not os.path.exists(path):
        print("downloading", lang)
        urllib.request.urlretrieve(f"{BASE}/{lang}-bukhari.min.json", path)
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def clean(text):
    text = text.replace("[*]", "")
    text = re.sub(r"\s+", " ", text)
    return text.strip(" ।")



def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(src, exist_ok=True)
    data = {l: load(src, l) for l in LANGS}
    idx = {l: {h["hadithnumber"]: h for h in data[l]["hadiths"]} for l in LANGS}
    books = data["eng"]["metadata"]["sections"]

    hadiths = []
    for n, ben in sorted(idx["ben"].items()):
        if not all(idx[l].get(n) and idx[l][n]["text"].strip() for l in LANGS):
            continue
        b, e = ben["text"].strip(), idx["eng"][n]["text"].strip()
        if ARABIC.search(b) or "মুসলিম" not in b:
            continue
        if not e.startswith("Narrated") or "said" not in e or '"' not in e:
            continue
        if len(b) > 550 or len(e) > 500:
            continue
        ref = dict(idx["ara"][n]["reference"])
        if not ref.get("book"):
            # A few hadiths have no reference in the source (book 0). Take the book from
            # the metadata's hadith-number ranges; the number inside the book is unknown (0).
            details = data["eng"]["metadata"]["section_details"]
            ref = {"book": next((int(k) for k, v in details.items() if int(k) > 0
                                 and v["hadithnumber_first"] <= n <= v["hadithnumber_last"]), 0),
                   "hadith": 0}
        hadiths.append({
            "n": n,
            "book": ref["book"],
            "bookHadith": ref["hadith"],
            "bookName": books.get(str(ref["book"]), ""),
            "ara": clean(idx["ara"][n]["text"]),
            "t": {l: clean(idx[l][n]["text"]) for l in LANGS if l != "ara"},
        })

    doc = {
        "source": "fawazahmed0/hadith-api (Unlicense) - Sahih al-Bukhari",
        "selection": "Agreed upon (Bukhari and Muslim), short narrated sayings",
        "count": len(hadiths),
        "hadiths": hadiths,
    }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False, separators=(",", ":"))
    print("wrote", len(hadiths), "hadiths to", out)


if __name__ == "__main__":
    main()
