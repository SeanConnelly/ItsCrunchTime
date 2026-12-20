#!/usr/bin/env python3
"""Write bom.csv, the form SCO's LoadBOM reads, from the contest's BOM.csv.

SCO needs the file named bom.csv, header names without spaces, and NO/YES as 0/1.
Usage: bom.py <dataset folder>
"""
import csv
import os
import sys

folder = sys.argv[1]
with open(os.path.join(folder, "BOM.csv"), newline="", encoding="utf-8-sig") as src:
    rows = list(csv.reader(src))
header = [name.replace(" ", "") for name in rows[0]]
flag = header.index("IsAlternate")
truth = {"NO": "0", "YES": "1"}
out = os.path.join(folder, "bom.csv")
with open(out, "w", newline="", encoding="utf-8") as dst:
    writer = csv.writer(dst, lineterminator="\n")
    writer.writerow(header)
    for row in rows[1:]:
        if not row:
            continue
        row[flag] = truth.get(row[flag].strip().upper(), row[flag])
        writer.writerow(row)
print("bom.csv written:", len(rows) - 1, "rows")
