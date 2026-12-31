// Zerlegt das Haus in Bruchstücke (Voronoi), siehe bruch.py.
//   g++ -O3 -march=native -fopenmp -shared -fPIC -o bruch.so bruch.cpp
#include <vector>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <unordered_map>
#include <map>
#include <algorithm>
#include <omp.h>
using namespace std;
struct V { double x, y, z; };
static V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static double dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static uint32_t h32(uint32_t x) { x ^= x >> 16; x *= 0x7feb352d; x ^= x >> 15; x *= 0x846ca68b; return x ^ x >> 16; }
static double rnd(int i, int j, int k, int s) { return h32(h32(h32(h32(i * 73856093u) + j * 19349663u) + k * 83492791u) + s) / 4294967296.0; }
struct P { double v[8]; };                         // Ort, Normale, UV
static int64_t key(int i, int j, int k) { return ((int64_t)(i + 4096) << 26) | ((int64_t)(j + 4096) << 13) | (k + 4096); }
static V seed(int i, int j, int k, double s, int dom) {
  return {(i + .5 + .7 * (rnd(i, j, k, dom * 7 + 1) - .5)) * s, (j + .5 + .7 * (rnd(i, j, k, dom * 7 + 2) - .5)) * s, (k + .5 + .7 * (rnd(i, j, k, dom * 7 + 3) - .5)) * s};
}
static void unkey(int64_t q, int &i, int &j, int &k) { i = (q >> 26) - 4096; j = ((q >> 13) & 8191) - 4096; k = (q & 8191) - 4096; }

struct Out { vector<float> v; vector<int> src; vector<int64_t> cell; vector<int> dom;
  vector<double> seg; vector<int64_t> sa, sb; vector<int> sd, ssrc; };
static vector<Out> outs; static Out all;

extern "C" {
// n Dreiecke: pos 9, nor 9, uv 6, dom (Bereich), sp (Korngröße des Bereichs), whole (1: ganz lassen), cen (Mitte des Teils)
long zerlegen(long n, const float *pos, const float *nor, const float *uv, const int *dom, const double *sp, const uint8_t *whole, const float *cen) {
  outs.clear(); outs.resize(8);
  #pragma omp parallel for schedule(dynamic, 256) num_threads(4)
  for (long t = 0; t < n; t++) {
    Out &o = outs[omp_get_thread_num()];
    double s = sp[t]; int d = dom[t];
    P tri[3]; for (int j = 0; j < 3; j++) { for (int e = 0; e < 3; e++) { tri[j].v[e] = pos[t * 9 + j * 3 + e]; tri[j].v[3 + e] = nor[t * 9 + j * 3 + e]; } tri[j].v[6] = uv[t * 6 + j * 2]; tri[j].v[7] = uv[t * 6 + j * 2 + 1]; }
    auto near = [&](V c) { int a = floor(c.x / s), b = floor(c.y / s), g = floor(c.z / s); double best = 1e18; int64_t r = 0;
      for (int i = a - 1; i <= a + 1; i++) for (int j = b - 1; j <= b + 1; j++) for (int k = g - 1; k <= g + 1; k++) { V q = seed(i, j, k, s, d) - c; double e = dot(q, q); if (e < best) best = e, r = key(i, j, k); } return r; };
    auto put = [&](const vector<P> &p, int64_t c) { for (size_t i = 1; i + 1 < p.size(); i++) { const P *q[3] = {&p[0], &p[i], &p[i + 1]};
        V e1 = {q[1]->v[0] - q[0]->v[0], q[1]->v[1] - q[0]->v[1], q[1]->v[2] - q[0]->v[2]}, e2 = {q[2]->v[0] - q[0]->v[0], q[2]->v[1] - q[0]->v[1], q[2]->v[2] - q[0]->v[2]};
        V x = {e1.y * e2.z - e1.z * e2.y, e1.z * e2.x - e1.x * e2.z, e1.x * e2.y - e1.y * e2.x}; if (dot(x, x) < 1e-9) continue;
        for (auto r : q) for (int e = 0; e < 8; e++) o.v.push_back(r->v[e]); o.src.push_back(t); o.cell.push_back(c); o.dom.push_back(d); } };
    if (whole[t] || d < 0) { vector<P> p(tri, tri + 3); put(p, d < 0 ? 0 : near({cen[t * 3], cen[t * 3 + 1], cen[t * 3 + 2]})); continue; }
    int64_t c0 = near({tri[0].v[0], tri[0].v[1], tri[0].v[2]});
    double lo[3], hi[3]; for (int e = 0; e < 3; e++) { lo[e] = min({tri[0].v[e], tri[1].v[e], tri[2].v[e]}); hi[e] = max({tri[0].v[e], tri[1].v[e], tri[2].v[e]}); }
    int L[3], H[3]; for (int e = 0; e < 3; e++) L[e] = floor(lo[e] / s) - 1, H[e] = floor(hi[e] / s) + 1;
    V n0; { V a = {tri[1].v[0] - tri[0].v[0], tri[1].v[1] - tri[0].v[1], tri[1].v[2] - tri[0].v[2]}, b = {tri[2].v[0] - tri[0].v[0], tri[2].v[1] - tri[0].v[1], tri[2].v[2] - tri[0].v[2]}; n0 = {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; double l = sqrt(dot(n0, n0)); if (l < 1e-9) continue; n0 = {n0.x / l, n0.y / l, n0.z / l}; }
    V p0 = {tri[0].v[0], tri[0].v[1], tri[0].v[2]};
    for (int i = L[0]; i <= H[0]; i++) for (int j = L[1]; j <= H[1]; j++) for (int k = L[2]; k <= H[2]; k++) {
      V c = seed(i, j, k, s, d); if (fabs(dot(n0, c - p0)) > 1.5 * s) continue;
      vector<P> p(tri, tri + 3); vector<int64_t> lab(3, -1);
      for (int r = 1; r <= 2 && p.size() > 2; r++)
      for (int a = -r; a <= r && p.size() > 2; a++) for (int b = -r; b <= r && p.size() > 2; b++) for (int g = -r; g <= r && p.size() > 2; g++) {
        if (max({abs(a), abs(b), abs(g)}) != r) continue;
        V q = seed(i + a, j + b, k + g, s, d), m = {(q.x + c.x) / 2, (q.y + c.y) / 2, (q.z + c.z) / 2}, w = q - c;
        bool any = false; vector<double> f(p.size()); for (size_t u = 0; u < p.size(); u++) { f[u] = dot(w, V{p[u].v[0], p[u].v[1], p[u].v[2]} - m); any |= f[u] > 0; }
        if (!any) continue;
        vector<P> np; vector<int64_t> nl;
        for (size_t u = 0; u < p.size(); u++) { size_t z = (u + 1) % p.size(); bool iu = f[u] <= 0, iz = f[z] <= 0;
          auto mid = [&]() { double t = f[u] / (f[u] - f[z]); P x; for (int e = 0; e < 8; e++) x.v[e] = p[u].v[e] + (p[z].v[e] - p[u].v[e]) * t; return x; };
          if (iu) { np.push_back(p[u]); nl.push_back(lab[u]); if (!iz) { np.push_back(mid()); nl.push_back(key(i + a, j + b, k + g)); } }
          else if (iz) { np.push_back(mid()); nl.push_back(lab[u]); } }
        p = np; lab = nl;
      }
      if (p.size() < 3) continue;
      int64_t me = key(i, j, k); put(p, me);
      for (size_t u = 0; u < p.size(); u++) if (lab[u] > me) { auto &A = p[u], &B = p[(u + 1) % p.size()]; for (int e = 0; e < 3; e++) o.seg.push_back(A.v[e]); for (int e = 0; e < 3; e++) o.seg.push_back(B.v[e]); o.sa.push_back(me); o.sb.push_back(lab[u]); o.sd.push_back(d); o.ssrc.push_back(t); }
    }
  }
  all = Out(); for (auto &o : outs) { 
    #define J(f) all.f.insert(all.f.end(), o.f.begin(), o.f.end())
    J(v); J(src); J(cell); J(dom); J(seg); J(sa); J(sb); J(sd); J(ssrc); }
  outs.clear(); return all.src.size();
}
long segmente() { return all.sa.size(); }
void holen(float *v, int *src, int64_t *cell, int *dom, double *seg, int64_t *sa, int64_t *sb, int *sd, int *ss) {
  memcpy(v, all.v.data(), all.v.size() * 4); memcpy(src, all.src.data(), all.src.size() * 4); memcpy(cell, all.cell.data(), all.cell.size() * 8); memcpy(dom, all.dom.data(), all.dom.size() * 4);
  memcpy(seg, all.seg.data(), all.seg.size() * 8); memcpy(sa, all.sa.data(), all.sa.size() * 8); memcpy(sb, all.sb.data(), all.sb.size() * 8); memcpy(sd, all.sd.data(), all.sd.size() * 4); memcpy(ss, all.ssrc.data(), all.ssrc.size() * 4);
}
// Keim eines Bruchstücks
void keim(long n, const int64_t *c, const int *dom, const double *sp, double *out) { for (long i = 0; i < n; i++) { int a, b, g; unkey(c[i], a, b, g); V q = seed(a, b, g, sp[i], dom[i]); out[i * 3] = q.x; out[i * 3 + 1] = q.y; out[i * 3 + 2] = q.z; } }
// Liegen Punkte im Festen? Strahl nach oben, Umlaufzahl über gerichtete Flächen.
void drin(long nt, const float *pos, const float *nor, long nq, const double *q, uint8_t *out) {
  unordered_map<int64_t, vector<int>> g; for (long t = 0; t < nt; t++) { double x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9; for (int j = 0; j < 3; j++) { double x = pos[t * 9 + j * 3], z = pos[t * 9 + j * 3 + 2]; x0 = min(x0, x); x1 = max(x1, x); z0 = min(z0, z); z1 = max(z1, z); } for (int i = floor(x0); i <= floor(x1); i++) for (int k = floor(z0); k <= floor(z1); k++) g[key(i, 0, k)].push_back(t); }
  #pragma omp parallel for num_threads(4)
  for (long i = 0; i < nq; i++) { double x = q[i * 3] + .0037, y = q[i * 3 + 1], z = q[i * 3 + 2] + .0053; int w = 0; auto it = g.find(key(floor(x), 0, floor(z))); if (it != g.end()) for (int t : it->second) { const float *p = pos + t * 9;
      double ax = p[0], az = p[2], bx = p[3], bz = p[5], cx = p[6], cz = p[8], den = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz); if (fabs(den) < 1e-9) continue;
      double u = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / den, v = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / den, r = 1 - u - v; if (u < 0 || v < 0 || r < 0) continue;
      if (u * p[1] + v * p[4] + r * p[7] <= y) continue; double ny = u * nor[t * 9 + 1] + v * nor[t * 9 + 4] + r * nor[t * 9 + 7]; w += ny > 0 ? 1 : -1; } out[i] = w > 0; }
}
// Welche Bruchstücke berühren sich? Punkte alle 0.35, Raster 0.5
static vector<int> nb;
long nachbarn(long n, const float *v, const int *id) {
  vector<pair<int64_t, int>> pts; for (long t = 0; t < n; t++) { if (!id[t]) continue; const float *a = v + t * 24, *b = a + 8, *c = a + 16; double l = 0; for (auto p : {make_pair(a, b), make_pair(b, c), make_pair(c, a)}) { double d = 0; for (int e = 0; e < 3; e++) d += pow(p.first[e] - p.second[e], 2); l = max(l, sqrt(d)); }
    int m = min(40, max(1, (int)ceil(l / .35))); for (int i = 0; i <= m; i++) for (int j = 0; i + j <= m; j++) { double u = i / (double)m, w = j / (double)m; double q[3]; for (int e = 0; e < 3; e++) q[e] = a[e] + (b[e] - a[e]) * u + (c[e] - a[e]) * w; pts.push_back({key(floor(q[0] / .5), floor(q[1] / .5), floor(q[2] / .5)), id[t]}); } }
  sort(pts.begin(), pts.end()); pts.erase(unique(pts.begin(), pts.end()), pts.end());
  unordered_map<int64_t, pair<int, int>> r; r.reserve(pts.size()); for (size_t i = 0; i < pts.size();) { size_t j = i; while (j < pts.size() && pts[j].first == pts[i].first) j++; r[pts[i].first] = {i, j}; i = j; }
  unordered_map<int64_t, int> c; for (auto &e : r) { int i, j, k; unkey(e.first, i, j, k); int o[4][3] = {{0, 0, 0}, {1, 0, 0}, {0, 1, 0}, {0, 0, 1}}; for (auto &d : o) { auto it = r.find(key(i + d[0], j + d[1], k + d[2])); if (it == r.end()) continue; for (int a = e.second.first; a < e.second.second; a++) for (int b = it->second.first; b < it->second.second; b++) { int x = pts[a].second, y = pts[b].second; if (x != y) c[((int64_t)min(x, y) << 32) | max(x, y)]++; } } }
  nb.clear(); for (auto &e : c) if (e.second > 1) { nb.push_back(e.first >> 32); nb.push_back(e.first & 0xffffffff); } return nb.size() / 2;
}
void nachbarn_holen(int *o) { memcpy(o, nb.data(), nb.size() * 4); }
}
