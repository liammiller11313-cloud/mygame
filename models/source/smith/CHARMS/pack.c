// Islands into a square, by their real outline: tri = 6 numbers each in cells at scale 1 (every island from 0,0), sorted so that an
// island's triangles lie together (from[i] .. from[i+1]) and the big islands come first. Gives x, y, turned for each, or 0 when they do not fit.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#define W64(w) (((w) + 63) / 64 + 1)
static void draw(const double *t, int n, double s, int turn, double wide, uint8_t *m, int w, int h, int gap) {
    memset(m, 0, (size_t)w * h);
    for (int k = 0; k < n; k++, t += 6) {
        double p[6]; for (int i = 0; i < 3; i++) { double x = t[2 * i] * s, y = t[2 * i + 1] * s; if (turn) { double q = x; x = y; y = wide - q; } p[2 * i] = x + gap; p[2 * i + 1] = y + gap; }
        double x0 = fmin(p[0], fmin(p[2], p[4])), x1 = fmax(p[0], fmax(p[2], p[4])), y0 = fmin(p[1], fmin(p[3], p[5])), y1 = fmax(p[1], fmax(p[3], p[5])), a = (p[2] - p[0]) * (p[5] - p[1]) - (p[4] - p[0]) * (p[3] - p[1]), sg = a < 0 ? -1 : 1;
        for (int y = (int)y0; y <= (int)y1 && y < h; y++) for (int x = (int)x0; x <= (int)x1 && x < w; x++) {       // any cell the triangle touches
            int in = 1; for (int i = 0; i < 3 && in; i++) { int j = (i + 1) % 3; double nx = -(p[2 * j + 1] - p[2 * i + 1]) * sg, ny = (p[2 * j] - p[2 * i]) * sg; double cx = nx > 0 ? x + 1 : x, cy = ny > 0 ? y + 1 : y; if (nx * (cx - p[2 * i]) + ny * (cy - p[2 * i + 1]) < 0) in = 0; }
            if (in) m[y * w + x] = 1; }
    }
    uint8_t *c = malloc((size_t)w * h);
    for (int g = 0; g < gap; g++) { memcpy(c, m, (size_t)w * h); for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) if (!c[y * w + x]) { int o = 0; for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) { int X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && Y < h) o |= c[Y * w + X]; } m[y * w + x] = o; } }
    free(c);
}
int pack(int n, const int *from, const double *tri, const double *size, double s, int N, int gap, int *X, int *Y, int *T) {
    int R = W64(N); uint64_t *occ = calloc((size_t)N * R, 8); int first = 0, ok = 1; double lastA = 0; int *lo = calloc(1, sizeof(int)); int startY = 0;
    for (int i = 0; i < n && ok; i++) {
        double sw = size[2 * i] * s, sh = size[2 * i + 1] * s; int best = -1, bx = 0, by = 0, bt = 0; double score = 1e18;
        for (int t = 0; t < 2; t++) {
            double fw = t ? sh : sw, fh = t ? sw : sh; int w = (int)ceil(fw) + 1 + 2 * gap, h = (int)ceil(fh) + 1 + 2 * gap; int iw = w - gap, ih = h - gap; if (w - 2 * gap > N || h - 2 * gap > N) continue;
            uint8_t *m = malloc((size_t)w * h); draw(tri + 6 * from[i], from[i + 1] - from[i], s, t, sw, m, w, h, gap); int K = W64(w); uint64_t *b = calloc((size_t)h * K, 8); for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) if (m[y * w + x]) b[y * K + x / 64] |= 1ull << (x % 64);
            int *ord = malloc(h * sizeof(int)); for (int y = 0; y < h; y++) ord[y] = (int)(((long)y * 7919) % h); int seen = 1; for (int y = 0; y < h; y++) { (void)seen; } // rows in a stride that meets trouble early
            if (h % 7919 == 0) for (int y = 0; y < h; y++) ord[y] = y;
            int done = 0;
            // the grown margin may hang over the border of the square, the island may not
            for (int y = -gap; y + h - gap <= N && !done; y++) { if (y + h > score) break;
                for (int x = -gap; x + w - gap <= N; x++) { int hit = 0;
                    for (int q = 0; q < h && !hit; q++) { int r = ord[q], yy = y + r; if (yy < 0 || yy >= N) continue; uint64_t *o = occ + (size_t)yy * R, *bb = b + (size_t)r * K;
                        for (int k = 0; k < K && !hit; k++) { uint64_t v = bb[k]; if (!v) continue; int px = x + 64 * k; if (px < 0) { v >>= -px; px = 0; } int wd = px >> 6, sf = px & 63; if (wd < R) { if (o[wd] & (v << sf)) hit = 1; else if (sf && wd + 1 < R && (o[wd + 1] & (v >> (64 - sf)))) hit = 1; } } }
                    if (!hit) { double sc = y + h; if (sc < score) { score = sc; best = 1; bx = x; by = y; bt = t; } done = 1; break; } } }
            free(m); free(b); free(ord); (void)iw; (void)ih;
        }
        if (best < 0) { ok = 0; break; }
        { double fw = bt ? sh : sw, fh = bt ? sw : sh; int w = (int)ceil(fw) + 1, h = (int)ceil(fh) + 1; uint8_t *m = malloc((size_t)w * h); draw(tri + 6 * from[i], from[i + 1] - from[i], s, bt, sw, m, w, h, 0);
          for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) if (m[y * w + x]) { int px = x + bx + gap, py = y + by + gap; if (px >= 0 && py >= 0 && px < N && py < N) occ[(size_t)py * R + px / 64] |= 1ull << (px % 64); } free(m); X[i] = bx + gap; Y[i] = by + gap; T[i] = bt; }
    }
    free(occ); free(lo); (void)first; (void)lastA; (void)startY; return ok;
}
