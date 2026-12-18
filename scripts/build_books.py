#!/usr/bin/env python3
"""Turn data/hadithbd-books.tsv into Resources/books.json.

The TSV is a hand-kept copy of the subject list at https://www.hadithbd.com/books/
(read 2026-12-18; the site has no API). Lines starting with "#" are categories:
  #<TAB>id<TAB>Bangla name
Other lines are books, in the site's order:
  category id<TAB>slug/<TAB>title<TAB>author
A book's link is https://www.hadithbd.com/books/<slug>/
"""
import json, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
cats, books = [], []
for line in (root / "data/hadithbd-books.tsv").read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    parts = line.split("\t")
    if parts[0] == "#":
        cats.append({"id": int(parts[1]), "name": parts[2]})
    else:
        cat, slug, title, author = parts
        books.append({"cat": int(cat), "slug": slug.strip("/"), "title": title, "author": author})

ids = {c["id"] for c in cats}
assert all(b["cat"] in ids for b in books), "book with unknown category"
assert len({b["slug"] for b in books}) == len(books), "duplicate book"
out = root / "Resources/books.json"
out.write_text(json.dumps({"source": "https://www.hadithbd.com/books/", "categories": cats, "books": books},
                          ensure_ascii=False, indent=1), encoding="utf-8")
print(f"{len(cats)} categories, {len(books)} books -> {out.relative_to(root)}")
