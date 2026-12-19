#!/usr/bin/env python3
"""Check local-copies.md against sandbox-survey.md and the files on disk.

Terms, to keep this unambiguous:

* CITED: a URL that appears in sandbox-survey.md.
* local-copies.md: the map from a CITED URL to its local copy (if we kept
  one). We don't store every CITED source; that's a deliberate choice
  recorded in local-copies.md's "not stored" section.
* sources/: where the local copies live.

This answers, offline and without a network:

* Does every local copy the map lists actually exist on disk? (missing)
* Are any map rows not CITED in the survey? (uncited)
* Are any files in sources/ not listed in the map? (orphans)
* Which CITED URLs have no local copy? (missing intentionally; expected
  for sources we deliberately didn't store, unless --list-no-copy
  reveals a surprise)

Usage (from this directory's parent, i.e. the research/ directory):
    python3 bin/check-local-copies.py [--list-no-copy]

Exit status is 1 if any mapped local copy is missing from disk, 0
otherwise. Uncited rows, orphans, and missing-intentionally URLs are
reported but never fail the run.
"""

import argparse
import os
import re
import sys

# Directories whose contents we keep locally; a backticked path starting
# with one of these must exist on disk (a broken map entry if not).
LOCAL_DIRS = {"sources", "bulkhead", "compart", "nono"}


def resolve_local(path, root):
    """Resolve a map local-path token to disk.

    ``sources/`` lives under research/ (``root``). The repo clones in
    local-copies.md section 7 don't: they're resolved relative to the
    compart repo root (the parent of research/). "compart" is that repo
    root itself, "nono" is a nested clone under it (gitignored), and
    "bulkhead" is the workspace this compart checkout is nested in. See
    local-copies.md section 7.
    """
    first, _, rest = path.partition("/")
    repo_root = os.path.join(root, "..")
    if first == "compart":
        return os.path.join(repo_root, rest) if rest else repo_root
    if first == "nono":
        base = os.path.join(repo_root, "nono")
        return os.path.join(base, rest) if rest else base
    if first == "bulkhead":
        base = os.path.join(repo_root, "..")
        return os.path.join(base, rest) if rest else base
    return os.path.join(root, path)

URL_RE = re.compile(r"https?://[^\s<>()\]`\"']+")
BACKTICK_RE = re.compile(r"`([^`]+)`")
BARE_EXT_RE = re.compile(r"^\.[a-z0-9]{1,5}$")          # e.g. `.txt`
FILEISH_RE = re.compile(r"\.[a-z0-9]{1,5}$", re.IGNORECASE)


def norm_url(url):
    """Normalize a URL for comparison: drop trailing punctuation and slash."""
    return url.rstrip(".,;:").rstrip("/")


def extract_urls(text):
    return [norm_url(u) for u in URL_RE.findall(text)]


def parse_map(path):
    """Return a list of rows: (section, lineno, urls, local_tokens, desc)."""
    rows = []
    header = None
    section = ""
    prev_was_table_line = False
    with open(path, encoding="utf-8") as f:
        for lineno, line in enumerate(f, 1):
            stripped = line.strip()
            if stripped.startswith("#"):
                section = stripped.lstrip("#").strip()
            if not stripped.startswith("|"):
                prev_was_table_line = False
                continue
            if set(stripped) <= set("|-: "):  # separator row
                prev_was_table_line = True
                continue
            cells = [c.strip() for c in stripped.strip("|").split("|")]
            if not prev_was_table_line:
                header = [c.lower() for c in cells]
            else:
                rows.append(make_row(header, cells, section, lineno))
            prev_was_table_line = True
    return rows


def make_row(header, cells, section, lineno):
    # Find the URL column (External URL / Clone URL / Source).
    url_idx = None
    desc_idx = None
    for i, h in enumerate(header):
        if url_idx is None and ("url" in h or h == "source"):
            url_idx = i
        if desc_idx is None and h.startswith("what"):
            desc_idx = i
    url_cell = cells[url_idx] if url_idx is not None and url_idx < len(cells) else ""
    urls = extract_urls(url_cell)
    desc = ""
    if desc_idx is not None and desc_idx < len(cells):
        desc = re.sub(r"\s+", " ", cells[desc_idx]).strip()
    locals_ = collect_local_paths(cells)
    return {"section": section, "lineno": lineno, "urls": urls,
            "locals": locals_, "desc": desc}


def collect_local_paths(cells):
    """Pull local file/directory references out of backticked tokens.

    Handles the `, `.txt`` shorthand (the .txt is derived from the previous
    file's stem) and skips prose tokens that merely look like filenames
    (e.g. `adversary.md`, `.../main/README.md`).
    """
    found = []
    prev = None
    for cell in cells:
        for token in BACKTICK_RE.findall(cell):
            token = token.strip()
            if "..." in token:
                prev = token
                continue
            if BARE_EXT_RE.match(token) and prev and FILEISH_RE.search(prev):
                # `.txt` after `sources/camel.html` means sources/camel.txt
                token = prev.rsplit(".", 1)[0] + token
            first = token.split("/", 1)[0]
            if first in LOCAL_DIRS:
                found.append(("expected", token))
            elif (FILEISH_RE.search(token) and " " not in token
                  and ":" not in token and "<" not in token):
                found.append(("candidate", token))
            prev = token
    return found


def row_label(row):
    desc = row["desc"]
    if len(desc) > 60:
        desc = desc[:57] + "..."
    first = row["urls"][0] if row["urls"] else "(no URL)"
    return f'{row["section"]}, line {row["lineno"]}: {desc} [{first}]'


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--survey", default=os.path.join(root, "sandbox-survey.md"))
    ap.add_argument("--map", default=os.path.join(root, "local-copies.md"),
                    help="the URL-to-local-copy map (default local-copies.md)")
    ap.add_argument("--sources-dir", default=os.path.join(root, "sources"))
    ap.add_argument("--list-no-copy", action="store_true",
                    help="list CITED URLs that have no local copy")
    args = ap.parse_args()

    with open(args.survey, encoding="utf-8") as f:
        cited = set(extract_urls(f.read()))
    rows = parse_map(args.map)

    missing, uncited, orphans = [], [], []
    listed_basenames = set()
    mapped_urls = set()

    for row in rows:
        mapped_urls.update(row["urls"])
        label = row_label(row)

        # 1. Every local copy the map lists must exist on disk.
        for kind, path in row["locals"]:
            full = resolve_local(path, root)
            if kind == "expected":
                if not os.path.exists(full):
                    missing.append(f"{label}: {path} does not exist")
                else:
                    listed_basenames.add(os.path.basename(path.rstrip("/")))
            elif os.path.exists(full):
                listed_basenames.add(os.path.basename(path))

        # 2. A map row is uncited if none of its URLs are CITED in the survey.
        if row["urls"] and not (set(row["urls"]) & cited):
            uncited.append(label)

    # 3. Orphans: files in sources/ the map never lists. A .txt whose stem
    #    matches a listed file is a derived text extraction, not an orphan
    #    (that convention is documented in local-copies.md).
    for name in sorted(os.listdir(args.sources_dir)):
        if name in listed_basenames:
            continue
        stem = name.rsplit(".", 1)[0]
        derived = any(lb != name and lb.startswith(stem + ".")
                      for lb in listed_basenames)
        if not derived:
            orphans.append(f"sources/{name}")

    # 4. CITED URLs with no local copy: missing intentionally, for sources we
    #    deliberately didn't store. --list-no-copy shows them to spot surprises.
    no_copy = sorted(cited.difference(mapped_urls))

    print(f"local-copies.md rows: {len(rows)}; CITED URLs: {len(cited)}; "
          f"files in sources/: {len(os.listdir(args.sources_dir))}")
    print()

    if missing:
        print(f"MISSING ({len(missing)}): the map lists a local copy that "
              "doesn't exist on disk")
        for e in missing:
            print(f"  {e}")
        print()
    else:
        print("MISSING: none (every mapped local copy exists)")
        print()

    if uncited:
        print(f"UNCITED ({len(uncited)}): map rows whose URL(s) aren't "
              "CITED in the survey")
        for s in uncited:
            print(f"  {s}")
        print()
    else:
        print("UNCITED: none (every mapped URL is CITED)")
        print()

    if orphans:
        print(f"ORPHAN FILES ({len(orphans)}): in sources/ but not listed "
              "in local-copies.md")
        for o in orphans:
            print(f"  {o}")
        print()
    else:
        print("ORPHAN FILES: none (every file in sources/ is mapped)")
        print()

    print(f"MISSING INTENTIONALLY: {len(no_copy)} CITED URLs with no local "
          "copy (expected: sources we deliberately didn't store)")
    if args.list_no_copy:
        for u in no_copy:
            print(f"  {u}")

    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())