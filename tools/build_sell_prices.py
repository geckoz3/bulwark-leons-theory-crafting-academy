"""Builds data/sellprices.json: what each item sells to a vendor for (copper), from the wow-classic-items database.

    python tools/build_sell_prices.py <wow-classic-items>/data/json/data.json data/sellprices.json

The gold tracker and the dungeon tracker value loot with no auction price at a vendor. The game gives that price
when it has the item loaded; this table is the fallback for when it doesn't (3.2.1). Items that sell for nothing are
left out. wow-classic-items is MIT-licensed (see THIRD_PARTY.md).
"""
import json
import sys

SRC, OUT = sys.argv[1], sys.argv[2]
d = json.load(open(SRC, encoding="utf-8"))
if not isinstance(d, list):
    sys.exit("expected a list of items in " + SRC)


def whole(v):
    # a price or id as a whole number: ints, whole floats and digit strings count; anything else is None
    if isinstance(v, bool):
        return None
    if isinstance(v, int):
        return v
    if isinstance(v, float) and v.is_integer():
        return int(v)
    if isinstance(v, str) and v.strip().isdigit():
        return int(v.strip())
    return None


out, skipped, clash = {}, 0, []
for x in d:
    if not isinstance(x, dict):
        skipped += 1
        continue
    i, p = whole(x.get("itemId")), whole(x.get("sellPrice") or 0)
    if i is None or p is None:
        skipped += 1
        continue
    if p <= 0:
        continue
    if str(i) in out and out[str(i)] != p:
        clash.append(i)
    out[str(i)] = p
if clash:
    sys.exit(f"{len(clash)} item ids appear twice with different sell prices (first: {clash[:5]}); check the source")
if skipped:
    print(f"skipped {skipped} entries with no usable item id or sell price")
out = dict(sorted(out.items(), key=lambda kv: int(kv[0])))
with open(OUT, "w", encoding="utf-8") as f:
    json.dump(out, f, separators=(",", ":"))
    f.write("\n")
print(len(out), "items with a vendor sell price")
