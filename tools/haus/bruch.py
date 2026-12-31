#!/usr/bin/env python3
"""Zerlegt den Export des Hausmodells in Bruchstücke.

  tools/haus/bruch.py <Ausgabe von export.mjs> <bruch.so>

Jedes Dreieck gehört danach zu einem Bruchstück (UV2.x). Wände, Decken und
große Möbel werden entlang eines Voronoi-Gitters geschnitten und bekommen
Schnittflächen (UV2.y = Nachbar, sichtbar erst, wenn der fehlt). Kleine Dinge
bleiben ganz. Schreibt bruch.bin und bruch.json, bake.gd macht daraus welt/.
"""
import ctypes, json, re, sys
from collections import defaultdict
from multiprocessing import Pool
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from shapely.geometry import LineString, Polygon, box
from shapely.ops import polygonize, unary_union
import mapbox_earcut as earcut

src, so = sys.argv[1:3]
lib = ctypes.CDLL(so)
lib.zerlegen.restype = lib.segmente.restype = lib.nachbarn.restype = ctypes.c_long
ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)

# --- Stoffklassen: Reihenfolge wie in assets/shaders/haus.gdshaderinc ---
KL = ["putz", "beton", "ziegel", "furnier", "holz", "metall", "glatt", "stoff", "flausch", "leder",
      "keramik", "asphalt", "kies", "gras", "rinde", "laub", "erde", "stein", "glas", "papier", "chrom", "schaum"]
REGELN = [
    ("glas", r"glas|klarG|acryl|spiegel|milch|colaD|wasser|dunkelI"),
    ("chrom", r"^(chrom|edel|messing|stahlB|silberK)$"),
    ("metall", r"^(zink|alu|tAlu|stahl|schwarzM|anthr|grauS2|netz|nGitt|bahnI)|^kabel"),
    ("laub", r"^(laub|blatt|beere|feuer|salbei|erika|rhodo|zyp|hort|eukal|gruenF|bluete|tHeck|tLaub|graskl|gras$|bambus|zweig)"),
    ("rinde", r"^(rinde|tMulch)"),
    ("gras", r"^tRas"), ("erde", r"^(erde|tErde)"), ("kies", r"^(kies|tKies)"), ("asphalt", r"^(tAsph|tStr|tDach|ziegel|flach|nachbarD)"),
    ("beton", r"^(tBet|tEstrich|estrich|beton|tBlock|stein$|sockel|stuf|tStufe|tPlatte|tPfl|bK$|schnitt|tKeller|tunnel)"),
    ("stein", r"^(tStein|tGranit|tBruch|steinP|steinK|tTerrazzo)"),
    ("keramik", r"^(fliese|tFliese|tMosaik|tWandG|b[A-H]$|bBoden|tBad|tWc|terra|cot|ton[AI]|topf|weissP|ofenS|wcG|tZiegR|kamin|taupeS|taupe|taupeD)$"),
    ("putz", r"^(putz|innen|nachbar$|decke1|gaubeI|himmel|weiss$|rohI)"),
    ("furnier", r"^(tAhorn|tKiefer|tFisch|tNatur|tDieleI|eiche|nuss|buche|birke|holzD|tuer|fenD|tVor|tKork|bO$|kieferL|korbB|sauna|tSauna|tHome|tTisch)"),
    ("holz", r"^(tDiele|holz|hell$|hirn|zaun|bretter|osb|tOsb|balken|kiefer$|latt|braun|rotbr|tBaum|korb|sisal|tonne|kratzB|tSchind)"),
    ("leder", r"^(leder|sofaD)"),
    ("flausch", r"^(tepp|flor|flausch|teddy|katz|sockB|streif|hockH|grauTd|orange$|filz)"),
    ("stoff", r"^(stoff|kissen|sofa|tTweed|tWebe|tKaro|tBunt|tPais|tStick|vBlau|vPuste|nMasch|nTaupe|nVor|nGruen|schal|samt|jeans|cord|seil|marine|nachtB|weinrot|altrosa|rosa|tMatte|tBlume|beigeT|schirm|flor|minz|mint)"),
    ("schaum", r"^(schaumG|tSchaum|wolleI|matteK|dae)"),
    ("papier", r"^(papier|karton|buecher|foto|creme|kamin|tKlo|tWuerfel)"),
]
def klasse(n):
    for k, r in REGELN:
        if re.search(r, n): return KL.index(k)
    return KL.index("glatt")
LEAF = {'laub', 'zweig', 'graskl', 'hort', 'hortO', 'beere', 'feuer', 'salbei', 'erika', 'blattH', 'blattD', 'gras', 'rhodo', 'rhodoG', 'stoff', 'stoffW', 'licht', 'seil', 'gruenF', 'folieK', 'netzS', 'florG', 'florH', 'florD', 'flor', 'teppH', 'teppG', 'rosaF'}
FEST = re.compile(r"^(sK|sE|sO|sD|dach|carport|huette|hdach)$")
BODEN = re.compile(r"^(stuf|tStufe|tEstrich|estrich|tTerrazzo|tKork|tNatur|tFisch|tBad|bBoden|decke1)")
# Bereich -> Korngröße (Spielmeter; 10 = 1 m im Haus)
KORN = {"W": 5.2, "B": 6.0, "G": 8.0, "M": 4.4}

d = json.load(open(src + "/netze.json")); d["meshes"] = [m for m in d["meshes"] if m["zone"] != "nachbar"]   # im Spiel steht das Haus frei
raw = open(src + "/netze.bin", "rb").read()
part = lambda r, t: np.frombuffer(raw, t, r[1] // np.dtype(t).itemsize, r[0])
mats = d["mats"]; names = list(mats); cls = np.array([klasse(n) for n in names])
zones = sorted({m["zone"] for m in d["meshes"]})
pos, nor, uv, mz, mm, msz, mcell = [], [], [], [], [], [], []
for m in d["meshes"]:
    i = part(m["idx"], np.int32); p = part(m["pos"], np.float32).reshape(-1, 3)[i]; k = len(i) // 3
    pos.append(p.reshape(-1, 9)); nor.append(part(m["nor"], np.float32).reshape(-1, 3)[i].reshape(-1, 9))
    uv.append(part(m["uv"], np.float32).reshape(-1, 2)[i].reshape(-1, 6) if m["uv"] else np.zeros((k, 6), np.float32))
    mz += [zones.index(m["zone"])] * k; mm += [names.index(m["mat"])] * k; msz += ["gmk".index(m["size"])] * k; mcell += [m["cell"]] * k
pos, nor, uv = map(lambda a: np.concatenate(a).astype(np.float32), (pos, nor, uv)); mz, mm, msz, mcell = map(np.array, (mz, mm, msz, mcell)); n = len(pos)
print(n, "Dreiecke")

# --- Einzelteile: was über Ecken zusammenhängt (je Zone und Material) ---
q = np.round(pos.reshape(-1, 3) * 500).astype(np.int64)
k = np.column_stack([np.repeat(mz * 1000 + mm, 3), q]); _, vid = np.unique(k, axis=0, return_inverse=True); vid = vid.reshape(-1, 3)
g = coo_matrix((np.ones(2 * n), (np.r_[vid[:, 0], vid[:, 0]], np.r_[vid[:, 1], vid[:, 2]])), shape=(vid.max() + 1,) * 2)
_, lab = connected_components(g, directed=False); comp = lab[vid[:, 0]]
nc = comp.max() + 1; lo = np.full((nc, 3), 1e9); hi = -lo
v = pos.reshape(-1, 3); c3 = np.repeat(comp, 3)
for e in range(3): np.minimum.at(lo[:, e], c3, v[:, e]); np.maximum.at(hi[:, e], c3, v[:, e])
ext = hi - lo; size = ext.max(1); cen = (lo + hi) / 2
print(nc, "Einzelteile")

# --- Bereiche ---
dom = np.full(n, -1); sp = np.ones(n)
zname = np.array(zones)[mz]; mname = np.array(names)[mm]
for zi, z in enumerate(zones):
    s = mz == zi
    if z == "gelaende": continue
    if FEST.match(z):
        flat = (ext[comp][:, 1] < 6) & (np.minimum(ext[comp][:, 0], ext[comp][:, 2]) > 6)
        bod = s & (flat | np.array([bool(BODEN.match(x)) for x in mname]))  if z[0] == "s" else np.zeros(n, bool)
        dom[s] = 0; sp[s] = KORN["W"]; dom[bod] = 1; sp[bod] = KORN["B"]
    elif z == "garten": dom[s] = 2; sp[s] = KORN["G"]
    else: dom[s] = 3 + zi; sp[s] = KORN["M"]
# Belag, der auf dem Gelände liegt, bleibt. Stufen und Terrassen darüber zählen
# als Boden: Sie brechen erst beim Abriss, damit jeder Weg offen bleibt.
flach = (zname == "garten") & (ext[comp][:, 1] < 1.2) & (np.maximum(ext[comp][:, 0], ext[comp][:, 2]) > 6)
hoehe = np.array(d["hoehe"]).reshape(-1, 30); gx = np.clip((cen[:, 0] / 10 + 5.5) * 2, 0, 29).astype(int); gy = np.clip((-cen[:, 2] / 10 + 4) * 2, 0, len(hoehe) - 1).astype(int)
ueber = (lo[:, 1] - hoehe[gy, gx] * 10)[comp]
belag = np.array([bool(re.match(r"^(tAsph|tKies|tMulch|tBruch|tErde|tGranit|tBet|tPl|tPfl|bretter)", x)) for x in mname])
rasen = (zname == "garten") & (mname == "tRas")
dom[flach & belag & (ueber < 1) | rasen] = -1
tritt = flach & belag & (ueber >= 1) & (ueber < 12) & (np.minimum(ext[comp][:, 0], ext[comp][:, 2]) > 2)
STIEGE = 3 + len(zones)      # eigener Bereich: Stiegen halten auch, wenn die Decke daneben fällt
c_ = cen[comp]
stiege = np.isin(zname, ["sK", "sE"]) & np.array([bool(re.match(r"^(stuf|tStufe|eicheS|weiss$)", x)) for x in mname]) & (c_[:, 0] > 62) & (c_[:, 0] < 91) & (-c_[:, 2] > 2) & (-c_[:, 2] < 25.5) & (c_[:, 1] < 30.5)
dom[tritt | stiege] = STIEGE; sp[tritt | stiege] = KORN["B"]
whole = (size[comp] < np.where((dom <= 1) | (dom == STIEGE), sp * .8, sp * 1.5)).astype(np.uint8); big = whole == 0
print("ganz:", int(whole.sum()), " zu schneiden:", int((big & (dom >= 0)).sum()))
dom = dom.astype(np.int32)
N = lib.zerlegen(ctypes.c_long(n), ptr(pos), ptr(nor), ptr(uv), ptr(dom), ptr(sp), ptr(whole), ptr(cen[comp].astype(np.float32)))
S = lib.segmente()
V = np.empty((N, 24), np.float32); So = np.empty(N, np.int32); Ce = np.empty(N, np.int64); Do = np.empty(N, np.int32)
seg = np.empty((S, 6)); sa = np.empty(S, np.int64); sb = np.empty(S, np.int64); sd = np.empty(S, np.int32); ss = np.empty(S, np.int32)
lib.holen(ptr(V), ptr(So), ptr(Ce), ptr(Do), ptr(seg), ptr(sa), ptr(sb), ptr(sd), ptr(ss))
print(N, "Dreiecke nach dem Schneiden,", S, "Schnittkanten")
fk = np.column_stack([Do, Ce]); fk[Do < 0] = [-9, 0]
u, fid = np.unique(fk, axis=0, return_inverse=True); fid = fid.reshape(-1).astype(np.int32)
if u[0, 0] != -9: fid += 1
else: u = u[1:]
F = len(u) + 1; look = {(int(a), int(b)): i + 1 for i, (a, b) in enumerate(u)}
print(F, "Bruchstücke")
tri = V.reshape(N, 3, 8); area = np.linalg.norm(np.cross(tri[:, 1, :3] - tri[:, 0, :3], tri[:, 2, :3] - tri[:, 0, :3]), axis=1) / 2
tcls = cls[mm[So]]
w = np.zeros((F, len(KL))); np.add.at(w, (fid, tcls), area); fcls = w.argmax(1)
fdom = np.r_[-1, u[:, 0]].astype(int)

# --- Schnittflächen ---
spd = {0: KORN["W"], 1: KORN["B"], STIEGE: KORN["B"], 2: KORN["G"]}; korn = lambda x: spd.get(x, KORN["M"])
hard = ~np.isin(cls[mm[ss]], [KL.index(x) for x in ("laub", "glas", "flausch")])
o = np.lexsort((sb, sa, sd)); o = o[hard[o]]
kk = np.column_stack([sd[o], sa[o], sb[o]]); cut = np.flatnonzero(np.r_[True, (kk[1:] != kk[:-1]).any(1), True])
G = len(cut) - 1; A = kk[cut[:-1]]
kd = A[:, 0].astype(np.int32); ks = np.array([korn(x) for x in kd]); ca = np.empty((G, 3)); cb = np.empty((G, 3))
lib.keim(ctypes.c_long(G), ptr(A[:, 1].copy()), ptr(kd), ptr(ks), ptr(ca)); lib.keim(ctypes.c_long(G), ptr(A[:, 2].copy()), ptr(kd), ptr(ks), ptr(cb))
def nachbar_keime(d_, cell, s_):
    i, j, k_ = (cell >> 26) - 4096, ((cell >> 13) & 8191) - 4096, (cell & 8191) - 4096
    r = np.arange(-2, 3); a, b, c = np.meshgrid(r, r, r, indexing="ij"); a, b, c = a.ravel(), b.ravel(), c.ravel()
    cc = ((i + a + 4096) << 26) | ((j + b + 4096) << 13) | (k_ + c + 4096); out = np.empty((125, 3))
    lib.keim(ctypes.c_long(125), ptr(cc.astype(np.int64)), ptr(np.full(125, d_, np.int32)), ptr(np.full(125, float(s_))), ptr(out)); return out
def flaeche(i):
    a, b = ca[i], cb[i]; nn = (b - a) / np.linalg.norm(b - a); m = (a + b) / 2
    ax = np.cross(nn, [0, 1, 0] if abs(nn[1]) < .9 else [1, 0, 0]); ax /= np.linalg.norm(ax); ay = np.cross(nn, ax)
    r = 3 * ks[i]; poly = np.array([[-r, -r], [r, -r], [r, r], [-r, r]])
    for c in nachbar_keime(int(kd[i]), int(A[i, 1]), ks[i]):       # Grenze der Zelle auf dieser Ebene
        w_ = c - a
        if abs(w_).max() < 1e-9 or np.abs(c - b).max() < 1e-9: continue
        f = ((m - (a + c) / 2) @ w_) + poly[:, 0] * (ax @ w_) + poly[:, 1] * (ay @ w_)
        if (f <= 0).all(): continue
        o_ = []
        for u_ in range(len(poly)):
            z_ = (u_ + 1) % len(poly)
            if f[u_] <= 0: o_.append(poly[u_])
            if (f[u_] <= 0) != (f[z_] <= 0): o_.append(poly[u_] + (poly[z_] - poly[u_]) * f[u_] / (f[u_] - f[z_]))
        poly = np.array(o_)
        if len(poly) < 3: return []
    P = Polygon(poly)
    klein = .12 if kd[i] <= 1 or kd[i] == STIEGE else .5
    if P.area < klein: return []
    s_ = seg[o[cut[i]:cut[i + 1]]]; e2 = [((p - m) @ ax, (p - m) @ ay, (q_ - m) @ ax, (q_ - m) @ ay) for p, q_ in zip(s_[:, :3], s_[:, 3:])]
    ls = []
    for x0, y0, x1, y1 in e2:                                     # etwas verlängern, damit sich die Umrisse schließen
        l = np.hypot(x1 - x0, y1 - y0)
        if l < .004: continue
        dx, dy = (x1 - x0) / l * .012, (y1 - y0) / l * .012; ls.append(LineString([(x0 - dx, y0 - dy), (x1 + dx, y1 + dy)]))
    res = []
    for q_ in polygonize(unary_union(ls + [P.exterior])):
        if q_.area < klein or q_.length ** 2 / q_.area > 900: continue
        rp = q_.representative_point(); res.append((m + ax * rp.x + ay * rp.y, q_))
    out = []
    for at, q_ in res:
        rings = [np.array(q_.exterior.coords)[:-1]] + [np.array(h.coords)[:-1] for h in q_.interiors]
        vv = np.concatenate(rings); t = earcut.triangulate_float64(vv, np.cumsum([len(x) for x in rings]).astype(np.uint32)).reshape(-1, 3)
        p3 = m + vv[:, :1] * ax + vv[:, 1:] * ay
        tt = p3[t]; fl = (np.cross(tt[:, 1] - tt[:, 0], tt[:, 2] - tt[:, 0]) @ nn) > 0; tt[fl] = tt[fl][:, ::-1]   # Godot: im Uhrzeigersinn
        out.append((at, nn, tt))
    return [(i, *x) for x in out]
with Pool(4) as pool: caps = [x for r in pool.imap(flaeche, range(G), 256) for x in r]
print(len(caps), "Schnittflächen, vor der Prüfung")
Q = np.array([c[1] for c in caps]); qd = np.array([kd[c[0]] for c in caps]); ok = np.zeros(len(caps), np.uint8)
for x in np.unique(qd):
    s = dom == x; s &= big; j = qd == x; r = np.empty(j.sum(), np.uint8); pp, nnn, qq = pos[s].copy(), nor[s].copy(), Q[j].copy()
    lib.drin(ctypes.c_long(len(pp)), ptr(pp), ptr(nnn), ctypes.c_long(len(qq)), ptr(qq), ptr(r)); ok[j] = r
print(int(ok.sum()), "davon im Festen")
INNEN = {"putz": "ziegel", "furnier": "holz", "stoff": "schaum", "leder": "schaum", "asphalt": "beton", "kies": "beton", "gras": "erde"}
IF = {"ziegel": (.66, .36, .25), "beton": (.60, .58, .54), "holz": (.74, .56, .36), "schaum": (.88, .82, .58), "metall": (.35, .36, .38), "keramik": (.86, .84, .80), "stein": (.5, .5, .5), "rinde": (.76, .60, .40), "papier": (.85, .8, .7), "erde": (.35, .27, .2), "glatt": None, "chrom": (.45, .45, .46)}
fcol = np.zeros((F, 3)); mc = np.array([mats[x]["color"] for x in names]); np.add.at(fcol, fid, mc[mm[So]] * area[:, None]); fcol /= np.maximum(np.bincount(fid, area, F), 1e-9)[:, None]
cv, cf, cother, ccls, ccol = [], [], [], [], []
for c, g_ in zip(caps, ok):
    if not g_: continue
    i, _, nn, tt = c; fa = look.get((int(kd[i]), int(A[i, 1]))); fb = look.get((int(kd[i]), int(A[i, 2])))
    if fa is None or fb is None: continue
    for a_, b_, s_ in ((fa, fb, 1), (fb, fa, -1)):
        t = tt if s_ > 0 else tt[:, ::-1]; kn = KL[fcls[a_]]
        kn = "beton" if kd[i] == 1 else INNEN.get(kn, kn)
        if kd[i] == 0 and kn in ("glatt", "keramik"): kn = "ziegel"
        col = IF.get(kn) or tuple(fcol[a_] * .8)
        x = np.zeros((len(t), 3, 8), np.float32); x[:, :, :3] = t; x[:, :, 3:6] = nn * s_; cv.append(x); cf += [a_] * len(t); cother += [b_] * len(t); ccls += [KL.index(kn)] * len(t); ccol += [col] * len(t)
cv = np.concatenate(cv); cf, cother, ccls, ccol = map(np.array, (cf, cother, ccls, ccol)); print(len(cv), "Dreiecke Schnittfläche")

# --- Bruchstücke: Mitte, Ausdehnung, Nachbarn, Halt ---
flo = np.full((F, 3), 1e9); fhi = -flo; vv = tri[:, :, :3].reshape(-1, 3); f3 = np.repeat(fid, 3)
for e in range(3): np.minimum.at(flo[:, e], f3, vv[:, e]); np.maximum.at(fhi[:, e], f3, vv[:, e])
fc, fh = (flo + fhi) / 2, (fhi - flo) / 2; fc[0] = fh[0] = 0
np_ = lib.nachbarn(ctypes.c_long(N), ptr(V), ptr(fid)); nb = np.empty((np_, 2), np.int32); lib.nachbarn_holen(ptr(nb))
hoehe = np.array(d["hoehe"]).reshape(-1, 30)
def ground(x, y):
    fx, fy = np.clip((x + 5.5) * 2, 0, 28.99), np.clip((y + 4) * 2, 0, 77.99); i, j = fx.astype(int), fy.astype(int); a, b = fx - i, fy - j
    return (hoehe[j, i] * (1 - a) + hoehe[j, i + 1] * a) * (1 - b) + (hoehe[j + 1, i] * (1 - a) + hoehe[j + 1, i + 1] * a) * b
gy = ground(fc[:, 0] / 10, -fc[:, 2] / 10) * 10
inside = (fc[:, 0] > 0) & (fc[:, 0] < 91.5) & (-fc[:, 2] > 1) & (-fc[:, 2] < 119)
anker = np.where(inside, flo[:, 1] < -19.0, flo[:, 1] < gy + 1.6); anker[0] = False
print(np_, "Nachbarschaften,", int(anker.sum()), "verankert")

# Halt: so weit ist es bis zum festen Grund (nach oben kostet nichts, zur Seite 1, hängend 2)
a_, b_ = nb[:, 0], nb[:, 1]; both = np.concatenate([nb, nb[:, ::-1]]); dv = fc[both[:, 1]] - fc[both[:, 0]]; dl = np.linalg.norm(dv, axis=1) + 1e-6
kost = np.where(((fdom[both] > 1) & (fdom[both] != STIEGE)).any(1), .5, 1.0) * np.clip(1 - dv[:, 1] / dl, .03, 2) * np.clip(dl / 5, .3, 2)
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
wurz = np.flatnonzero(anker); gg = csr_matrix((np.r_[kost, np.full(len(wurz), 1e-3)], (np.r_[both[:, 0], np.full(len(wurz), F)], np.r_[both[:, 1], wurz])), shape=(F + 1, F + 1))
halt = dijkstra(gg, indices=F)[:F]; print("ohne Verbindung zum Grund:", int(np.isinf(halt[1:]).sum()), " weitester Halt:", halt[np.isfinite(halt)].max()); halt[np.isinf(halt)] = -1
ii = np.argsort(both[:, 0], kind="stable"); nstart = np.searchsorted(both[ii, 0], np.arange(F + 1)).astype(np.int32)

# --- Netze ---
fcell = np.char.add(np.char.add(np.floor(fc[:, 0] / 47).astype(int).astype(str), "_"), np.floor(-fc[:, 2] / 43).astype(int).astype(str))
tc = tri[:, :, :3].mean(1); tcell = np.char.add(np.char.add(np.floor(tc[:, 0] / 47).astype(int).astype(str), "_"), np.floor(-tc[:, 2] / 43).astype(int).astype(str))
cell = np.where(fid > 0, fcell[fid], tcell); tz = mz[So]; tm = mm[So]; tsz = msz[So]
plain = np.array([not m["tex"] and m["alpha"] >= 1 and not m["light"] and k != "glas" for k, m in mats.items()])[tm]
rough = np.array([m["rough"] for m in mats.values()])
out = open(src + "/bruch.bin", "wb"); dirr = {"meshes": [], "solid": []}
def put(a):
    r = [out.tell(), a.nbytes]; out.write(a.tobytes()); return r
fz = np.zeros(F, int); fz[fid] = tz
allv = np.concatenate([tri, cv]); af = np.r_[fid, cf]; ao = np.r_[np.zeros(N, int), cother]
acol = np.concatenate([mc[tm], ccol]); aa = np.r_[tcls * 8 + np.clip(np.round(rough[tm] * 7), 0, 7), ccls * 8 + 6] / 255.0
az = np.r_[tz, fz[cf]]; ac = np.concatenate([cell, fcell[cf]]); asz = np.r_[tsz, np.zeros(len(cf), int)]; am = np.r_[np.where(plain, -1, tm), np.full(len(cf), -1)]
mk = np.char.add(np.char.add(np.char.add(np.char.add(az.astype(str), "|"), ac), np.char.add("|", asz.astype(str))), np.char.add("|", am.astype(str)))
order = np.argsort(mk, kind="stable"); ks_ = mk[order]; cu = np.flatnonzero(np.r_[True, ks_[1:] != ks_[:-1], True]); ecken = 0
for a_, b_ in zip(cu[:-1], cu[1:]):
    s = order[a_:b_]; z, cc, sz, m = ks_[a_].split("|"); m = int(m)
    x = allv[s].reshape(-1, 8); at = np.column_stack([x, np.repeat(af[s], 3), np.repeat(ao[s], 3), np.repeat(acol[s], 3, 0), np.repeat(aa[s], 3)]).astype(np.float32)
    kq = np.round(at * np.array([400] * 3 + [50] * 3 + [2000] * 2 + [1, 1] + [255] * 4)).astype(np.int64)
    _, first, inv = np.unique(np.ascontiguousarray(kq).view([("", np.int64)] * 14), return_index=True, return_inverse=True); at = at[first]; ecken += len(at)
    e = {"zone": zones[int(z)], "cell": cc, "size": "gmk"[int(sz)], "mat": names[m] if m >= 0 else "farbe", "pos": put(at[:, :3].copy()), "nor": put(at[:, 3:6].copy()), "uv2": put(at[:, 8:10].copy()), "idx": put(inv.reshape(-1).astype(np.int32))}
    if m >= 0: e["uv"] = put(at[:, 6:8].copy()) if mats[names[m]]["tex"] else None
    else: e["col"] = put(np.clip(np.round(at[:, 10:14] * 255), 0, 255).astype(np.uint8))
    dirr["meshes"].append(e)
print(len(dirr["meshes"]), "Netze,", ecken, "Ecken")
# --- Physik: je Zelle nach Bruchstück sortiert, Schnittflächen mit ihrem Nachbarn ---
leaf = np.array([x in LEAF or m["light"] for x, m in mats.items()])[tm]; cs = size[comp[So]] / 10
rind = np.array([x.startswith("rinde") for x in names])[tm]
fest = ~(leaf | (cs < .08) | (rind & (cs < .6)))
ca_ = np.linalg.norm(np.cross(cv[:, 1, :3] - cv[:, 0, :3], cv[:, 2, :3] - cv[:, 0, :3]), axis=1) / 2
capf = np.isin(fdom[cf], [0, 1, STIEGE]) & (ca_ > .1)
pt = np.concatenate([tri[fest][:, :, :3], cv[capf][:, :, :3]]); pf = np.r_[fid[fest], cf[capf]]; po = np.r_[np.zeros(fest.sum(), int), cother[capf]]
# Rasen, Straße und Platten sind dünne Flächen knapp über dem Gelände: Am Rand
# bekommen sie eine Kante bis ins Erdreich, sonst rutscht die Wacht darunter.
s_ = np.flatnonzero((flach & belag & (ueber < 12) | rasen)[So] & fest)
kn = np.unique(np.round(tri[s_][:, :, :3].reshape(-1, 3) * 200).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1, 3)
ed = np.concatenate([kn[:, [0, 1]], kn[:, [1, 2]], kn[:, [2, 0]]]); cs_ = np.tile(comp[So[s_]], 3); ek = np.column_stack([cs_, np.sort(ed, 1)])
_, iv, nn_ = np.unique(ek, axis=0, return_inverse=True, return_counts=True); rand = np.flatnonzero(nn_[iv.reshape(-1)] == 1)
ts = s_[rand % len(s_)]; e0 = rand // len(s_); A_ = tri[ts, e0, :3]; B_ = tri[ts, (e0 + 1) % 3, :3]; tief = np.array([0, -3.5, 0], np.float32)
kante = np.concatenate([np.stack([A_, B_, B_ + tief], 1), np.stack([A_, B_ + tief, A_ + tief], 1)]).astype(np.float32); kt = np.r_[ts, ts]
print("Kanten unter Belägen:", len(kante))
zelle = lambda p: np.char.add(np.char.add(np.floor(p[:, 0] / 15.7).astype(int).astype(str), "_"), np.floor(-p[:, 2] / 14.4).astype(int).astype(str))
fcell = zelle(fc); cell = np.where(fid > 0, fcell[fid], zelle(tc))
pk = np.concatenate([np.char.add(np.char.add(np.array(zones)[tz[fest]], "|"), cell[fest]), np.char.add(np.char.add(np.array(zones)[fz[cf[capf]]], "|"), fcell[cf[capf]])])
pt = np.concatenate([pt, kante]); pf = np.r_[pf, fid[kt]]; po = np.r_[po, np.zeros(len(kt), int)]
pk = np.concatenate([pk, np.char.add(np.char.add(np.array(zones)[tz[kt]], "|"), cell[kt])])
order = np.lexsort((po, pf, po > 0, pk)); pk, pf, po, pt = pk[order], pf[order], po[order], pt[order]; cu = np.flatnonzero(np.r_[True, pk[1:] != pk[:-1], True])
for a_, b_ in zip(cu[:-1], cu[1:]):
    z, cc = pk[a_].split("|"); f, o_ = pf[a_:b_], po[a_:b_]; r = np.flatnonzero(np.r_[True, (f[1:] != f[:-1]) | (o_[1:] != o_[:-1])])
    dirr["solid"].append({"zone": z, "cell": cc, "tri": put(pt[a_:b_].astype(np.float32).copy()), "part": put(np.column_stack([f[r], o_[r], np.r_[r[1:], b_ - a_] - r]).astype(np.int32).copy())})
print(len(pt), "Dreiecke Physik in", len(dirr["solid"]), "Zellen, größte", max(x["tri"][1] // 36 for x in dirr["solid"]))
dirr["n"] = F; dirr["klassen"] = KL; dirr["matkl"] = {k: int(c) for k, c in zip(names, cls)}; dirr["zonen"] = zones
dirr["mitte"] = put(fc.astype(np.float32).copy()); dirr["halb"] = put(fh.astype(np.float32).copy())
# 1 = Decke, bricht; 2 = Stiege, Absatz davor und der Weg zur Dachbodenleiter, halten
halt_art = (fdom == 1).astype(int); halt_art[fdom == STIEGE] = 2
from scipy.spatial import cKDTree
innen = (fdom == STIEGE) & (fc[:, 0] > 62) & (-fc[:, 2] > 2) & (-fc[:, 2] < 25.5)
print("Stiegen:", int(innen.sum()), "Stücke")
baum = cKDTree(fc[innen]); nah = baum.query(fc)[0] < 8.0
hx, hy, hz = fc[:, 0], -fc[:, 2], fc[:, 1]
leiter = (hz > 24) & (hz < 33) & (hx > 51) & (hx < 68) & (hy > 9) & (hy < 30) | (hz > 50) & (hz < 60) & (hx > 48) & (hx < 66) & (hy > 28) & (hy < 44)
halt_art[(fdom == 1) & (nah | leiter)] = 2
print("Decke:", int((halt_art == 1).sum()), " hält:", int((halt_art == 2).sum()))
dirr["art"] = put(np.column_stack([fcls, fz, halt_art, anker.astype(int)]).astype(np.uint8).copy()); dirr["nachbarn"] = put(both[ii, 1].astype(np.int32).copy()); dirr["kosten"] = put(kost[ii].astype(np.float32).copy()); dirr["nstart"] = put(nstart); dirr["halt"] = put(halt.astype(np.float32).copy())
dirr["farbe"] = put(np.clip(fcol * 255, 0, 255).astype(np.uint8).copy())
json.dump(dirr, open(src + "/bruch.json", "w"))
print("%.1f MB" % (out.tell() / 1e6))
