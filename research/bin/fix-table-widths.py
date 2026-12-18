#!/usr/bin/env python3
"""Rewrite pipe-table separator rows so column widths follow content.

Pandoc sizes pipe-table columns from the dash counts in the separator row
(the `| --- | --- |` line under the header), but only when some row is
wider than --columns (default 72). If every column gets the same number of
dashes, pandoc emits equal-width <col> groups, which is wrong for tables
where one column (usually Notes) carries most of the text.

This script measures each column's average cell text length (header +
body) and rewrites the separator row with dash counts proportional to
those measurements, so pandoc emits proportional widths in both the HTML
and the PDF. Run it after editing tables:

    python3 bin/fix-table-widths.py sandbox-survey.md

Idempotent: it only changes the dash counts, nothing else.
"""
import re
import sys

SEP_RE = re.compile(r'^\|(\s*:?-+:?\s*\|)+\s*$')
TOTAL_DASHES = 60  # target total; pandoc normalizes to relative widths
MIN_DASHES = 3
MIN_WEIGHT = 3.0


def cell_len(cell: str) -> int:
    return len(cell.strip())


def main(path: str) -> int:
    with open(path) as f:
        lines = f.read().split('\n')

    out = []
    i = 0
    changed = 0
    while i < len(lines):
        line = lines[i]
        # A pipe table: header line, separator line, then body lines.
        if (line.startswith('|') and i + 1 < len(lines)
                and SEP_RE.match(lines[i + 1])):
            header = line
            sep = lines[i + 1]
            body = []
            j = i + 2
            while j < len(lines) and lines[j].startswith('|'):
                body.append(lines[j])
                j += 1

            ncols = header.count('|') - 1
            weights = [MIN_WEIGHT] * ncols
            counts = [0] * ncols
            for row in [header] + body:
                # Rows look like `| a | b |`: split on pipes and drop the
                # empty piece before the leading pipe and after the trailing
                # one. (No cell in this document contains an escaped pipe.)
                cells = row.split('|')[1:-1]
                for c, cell in enumerate(cells[:ncols]):
                    weights[c] += cell_len(cell)
                    counts[c] += 1
            weights = [w / max(c, 1) for w, c in zip(weights, counts)]

            total = sum(weights)
            dashes = [max(MIN_DASHES, round(TOTAL_DASHES * w / total))
                      for w in weights]
            # Floor: keep every column at least ~8% of the table wide so a
            # narrow column doesn't break long words mid-word; take the
            # space from the widest column. Keeps short reference columns
            # (System, License) readable while the text-heavy column still
            # dominates.
            min_d = max(MIN_DASHES, round(TOTAL_DASHES * 0.08))
            while any(d < min_d for d in dashes):
                for c in range(len(dashes)):
                    if dashes[c] >= min_d:
                        continue
                    big = max(range(len(dashes)), key=lambda k: dashes[k])
                    give = min(min_d - dashes[c], dashes[big] - min_d)
                    dashes[big] -= give
                    dashes[c] += give
            new_sep = '| ' + ' | '.join('-' * d for d in dashes) + ' |'
            if new_sep != sep:
                changed += 1
            out.append(header)
            out.append(new_sep)
            out.extend(body)
            i = j
            continue
        out.append(line)
        i += 1

    if changed:
        with open(path, 'w') as f:
            f.write('\n'.join(out))
    print(f'{path}: rewrote {changed} separator row(s)')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else 'sandbox-survey.md'))