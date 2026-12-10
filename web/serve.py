"""Bulwark local server.

Serves the Bulwark folder on http://localhost:8765/ and adds one extra address,
/game.json, which reads your characters' equipped gear from Syndicator's save file
in your WoW: Forever WTF folder. The game writes that file when you log out or /reload.

WoW folder: found automatically on drives C to H. To point it somewhere else, put the
path of your _forever_ folder (or its WTF folder) on the first line of wow-path.txt next
to this file.
"""
import glob, http.server, json, os, re, socketserver, string, sys

HERE = os.path.dirname(os.path.abspath(__file__))
PORT = 8765

# Syndicator's equipped list is indexed by inventory slot, starting at 0 (ammo)
SLOT = {1: "head", 2: "neck", 3: "shoulder", 15: "back", 5: "chest", 9: "wrist", 10: "hands",
        6: "waist", 7: "legs", 8: "feet", 11: "finger1", 12: "finger2", 13: "trinket1",
        14: "trinket2", 16: "mh", 17: "oh", 18: "relic"}


def wtf_dirs():
    cands = []
    cfg = os.path.join(HERE, "wow-path.txt")
    if os.path.exists(cfg):
        line = open(cfg, encoding="utf-8").readline().strip().strip('"')
        if line:
            cands += [line, os.path.join(line, "WTF")]
    for d in string.ascii_uppercase[2:8]:
        for base in (r"%s:\World of Warcraft", r"%s:\Program Files (x86)\World of Warcraft",
                     r"%s:\Program Files\World of Warcraft", r"%s:\Games\World of Warcraft"):
            cands.append(os.path.join(base % d, "_forever_", "WTF"))
    seen = []
    for c in cands:
        if os.path.basename(c.rstrip("\\/")).upper() == "WTF" and os.path.isdir(c) and c not in seen:
            seen.append(c)
    return seen


class Lua:
    """Just enough of a Lua table reader for WoW SavedVariables files."""
    TOK = re.compile(r'\s*(?:--[^\n]*\n\s*)*(?:(\[\[.*?\]\])|("(?:[^"\\]|\\.)*")|(-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)|([A-Za-z_]\w*)|(.))', re.S)

    def __init__(self, text):
        self.toks = [m.groups() for m in self.TOK.finditer(text)]
        self.i = 0

    def peek(self):
        return self.toks[self.i] if self.i < len(self.toks) else (None,) * 5

    def next(self):
        t = self.peek(); self.i += 1; return t

    def value(self):
        lng, st, num, name, sym = self.next()
        if st is not None:
            return bytes(st[1:-1], "utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8", "replace")
        if lng is not None: return lng[2:-2]
        if num is not None: return float(num) if re.search(r"[.eE]", num) else int(num)
        if name == "true": return True
        if name == "false": return False
        if name == "nil": return None
        if sym == "{": return self.table()
        raise ValueError("unexpected %r" % (name or sym))

    def table(self):
        out, n = {}, 1
        while True:
            t = self.peek()
            if t[4] == "}": self.next(); return out
            if t[4] == "[":
                self.next(); k = self.value(); self.next()  # ]
                self.next()  # =
                out[k] = self.value()
            elif t[3] and self.toks[self.i + 1][4] == "=":
                self.next(); self.next(); out[t[3]] = self.value()
            else:
                out[n] = self.value(); n += 1
            if self.peek()[4] in (",", ";"): self.next()

    def assignments(self):
        out = {}
        while self.i < len(self.toks):
            t = self.next()
            if t[3] and self.peek()[4] == "=":
                self.next(); out[t[3]] = self.value()
        return out


def read_game():
    chars, files = [], []
    for wtf in wtf_dirs():
        files += glob.glob(os.path.join(wtf, "Account", "*", "SavedVariables", "Syndicator.lua"))
    if not files:
        return {"error": "No Syndicator save file found. Is Syndicator installed, and have you logged out or typed /reload since?", "chars": []}
    for f in files:
        try:
            data = Lua(open(f, encoding="utf-8", errors="replace").read()).assignments().get("SYNDICATOR_DATA") or {}
        except Exception as e:
            return {"error": "Couldn't read %s: %s" % (f, e), "chars": []}
        for key, c in (data.get("Characters") or {}).items():
            eq = c.get("equipped") or {}
            det = c.get("details") or {}
            parts = []
            for idx, slot in SLOT.items():
                it = eq.get(idx + 1)  # Lua lists start at 1
                if not isinstance(it, dict) or not it.get("itemLink"): continue
                m = re.search(r"Hitem:([^|]*)", it["itemLink"])
                if not m: continue
                f_ = m.group(1).split(":")
                key_ = f_[0] + (("~" + f_[6].lstrip("-")) if len(f_) > 6 and f_[6] not in ("", "0") else "")
                parts.append("%s:%s%s" % (slot, key_, (":" + f_[1]) if f_[1] not in ("", "0") else ""))
            if not parts: continue
            chars.append({"name": det.get("character") or key.split("-")[0], "realm": det.get("realm") or "",
                          "cls": det.get("className") or det.get("class") or "", "key": key,
                          "saved": int(os.path.getmtime(f)), "blw": "BLW1;e=" + ",".join(parts)})
    return {"chars": chars, "file": files[0] if len(files) == 1 else None}


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=HERE, **k)

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_GET(self):
        if self.path.split("?")[0] == "/game.json":
            body = json.dumps(read_game()).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        super().do_GET()


http.server.SimpleHTTPRequestHandler.extensions_map[".wasm"] = "application/wasm"

if __name__ == "__main__":
    if "--check" in sys.argv:
        print(json.dumps(read_game(), indent=1)); sys.exit()
    socketserver.ThreadingTCPServer.allow_reuse_address = True
    with socketserver.ThreadingTCPServer(("127.0.0.1", PORT), Handler) as srv:
        print("Serving Bulwark on http://localhost:%d/  (WTF: %s)" % (PORT, ", ".join(wtf_dirs()) or "not found"))
        srv.serve_forever()
