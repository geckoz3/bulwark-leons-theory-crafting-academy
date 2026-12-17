"""Builds data/sellprices.json: what each item sells to a vendor for (copper), from the wow-classic-items database.

    python tools/build_sell_prices.py <wow-classic-items>/data/json/data.json data/sellprices.json

The gold tracker and the dungeon tracker value loot with no auction price at a vendor. The game gives that price
when it has the item loaded; this table is the fallback for when it doesn't (3.1.2). Items that sell for nothing are
left out. wow-classic-items is MIT-licensed (see THIRD_PARTY.md).
"""
import json
import sys

SRC, OUT = sys.argv[1], sys.argv[2]
d = json.load(open(SRC, encoding="utf-8"))
out = {}
for x in d:
    i, p = x.get("itemId"), x.get("sellPrice") or 0
    if isinstance(i, int) and isinstance(p, int) and p > 0:
        out[str(i)] = p
out = dict(sorted(out.items(), key=lambda kv: int(kv[0])))
with open(OUT, "w", encoding="utf-8") as f:
    json.dump(out, f, separators=(",", ":"))
    f.write("\n")
print(len(out), "items with a vendor sell price")
