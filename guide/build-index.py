#!/usr/bin/env python3
"""Build guide/INDEX.json from the front matter of every guide/*.md file.

Each article must start with:
---
title: ...
keywords: a, b, c
summary: One sentence.
---
Any missing or empty field (or a missing front-matter block) stops the build with a message and exit code 1.
Run:  python3 build-index.py
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
FIELDS = ("title", "keywords", "summary")


def parse(path):
    name = os.path.basename(path)
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
    if not lines or lines[0].strip() != "---":
        raise SystemExit("%s: must start with a line '---'" % name)
    try:
        end = next(i for i in range(1, len(lines)) if lines[i].strip() == "---")
    except StopIteration:
        raise SystemExit("%s: front matter is not closed with '---'" % name)
    meta = {}
    for ln in lines[1:end]:
        if not ln.strip():
            continue
        if ":" not in ln:
            raise SystemExit("%s: bad front matter line: %r" % (name, ln))
        k, v = ln.split(":", 1)
        meta[k.strip()] = v.strip()
    for k in FIELDS:
        if not meta.get(k):
            raise SystemExit("%s: missing or empty front matter field '%s'" % (name, k))
    kws = [w.strip() for w in meta["keywords"].split(",") if w.strip()]
    if not kws:
        raise SystemExit("%s: 'keywords' has no words" % name)
    return {"file": name, "title": meta["title"], "keywords": kws, "summary": meta["summary"]}


def main():
    files = sorted(f for f in os.listdir(HERE) if f.endswith(".md"))
    if not files:
        raise SystemExit("no .md files found in " + HERE)
    index = [parse(os.path.join(HERE, f)) for f in files]
    out = os.path.join(HERE, "INDEX.json")
    with open(out, "w", encoding="utf-8") as f:
        json.dump(index, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("wrote %s (%d articles)" % (out, len(index)))


if __name__ == "__main__":
    main()
