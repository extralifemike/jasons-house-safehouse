/* jh-savepack.exe: packs and unpacks GTA VI (Xbox / VODKA) story saves for "Jason's House - A Post-Chapter 1
 * Safehouse". A C port of engine/xbox_crypt.py from GTA6SaveEditor (Astra XO by JazzBuzz, Xbox edition,
 * https://github.com/quzopl/astraxo-gta6-save-editor), GPL-3.0. This file is GPL-3.0 too (see LICENSE-GPL-3.0.txt).
 * Like the original, it holds no keys: it maps the player's own game_scarlett_master.exe (v1.0.2.1) into this process
 * and calls the game's own save cipher and MAC.
 *   jh-savepack unpack EXE BLOB0 OUT_JSAV
 *   jh-savepack pack   EXE JSAV OLD0 OLD1 OUT0 OUT1
 *   jh-savepack check  EXE
 * One JSON line on stdout: {"ok": true, ...} or {"ok": false, "error": code}. Exit code 0 / 1. */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32; typedef unsigned long long u64;
typedef long long i64; typedef unsigned long long size_t; typedef int BOOL;
#define NULL ((void*)0)

__declspec(dllimport) void* __stdcall VirtualAlloc(void*, size_t, u32, u32);
__declspec(dllimport) void* __stdcall LoadLibraryA(const char*);
__declspec(dllimport) void* __stdcall GetProcAddress(void*, const char*);
__declspec(dllimport) char* __stdcall GetCommandLineA(void);
__declspec(dllimport) void* __stdcall GetStdHandle(u32);
__declspec(dllimport) BOOL __stdcall WriteFile(void*, const void*, u32, u32*, void*);
__declspec(dllimport) BOOL __stdcall ReadFile(void*, void*, u32, u32*, void*);
__declspec(dllimport) void* __stdcall CreateFileA(const char*, u32, u32, void*, u32, u32, void*);
__declspec(dllimport) BOOL __stdcall GetFileSizeEx(void*, i64*);
__declspec(dllimport) BOOL __stdcall CloseHandle(void*);
__declspec(dllimport) void __stdcall ExitProcess(u32);
__declspec(dllimport) u32 __stdcall GetLastError(void);
#define INVALID ((void*)(i64)-1)

/* ---------------- small helpers (no C runtime) ---------------- */
static void* xalloc(u64 n) { void* p = VirtualAlloc(NULL, n ? n : 1, 0x3000, 0x04); return p; }
static void mcpy(void* d, const void* s, u64 n) { u8* a = d; const u8* b = s; while (n--) *a++ = *b++; }
static int mcmp(const void* d, const void* s, u64 n) { const u8* a = d; const u8* b = s; for (; n; n--, a++, b++) if (*a != *b) return *a < *b ? -1 : 1; return 0; }
static void mset(void* d, int v, u64 n) { u8* a = d; while (n--) *a++ = (u8)v; }
static u16 rd16(const u8* p) { return (u16)(p[0] | p[1] << 8); }
static u32 rd32(const u8* p) { return (u32)p[0] | (u32)p[1] << 8 | (u32)p[2] << 16 | (u32)p[3] << 24; }
static u64 rd64(const u8* p) { return (u64)rd32(p) | (u64)rd32(p + 4) << 32; }
static void wr32(u8* p, u32 v) { p[0] = (u8)v; p[1] = (u8)(v >> 8); p[2] = (u8)(v >> 16); p[3] = (u8)(v >> 24); }
static void wr64(u8* p, u64 v) { wr32(p, (u32)v); wr32(p + 4, (u32)(v >> 32)); }
static u64 slen(const char* s) { u64 n = 0; while (s[n]) n++; return n; }

static char g_out[600]; static u64 g_on;
static void out(const char* s) { while (*s && g_on < sizeof g_out - 1) g_out[g_on++] = *s++; }
static void outn(u64 v) { char t[24]; int i = 0; do { t[i++] = (char)('0' + v % 10); v /= 10; } while (v); while (i) { char c[2] = { t[--i], 0 }; out(c); } }
static void finish(int ok) { u32 w; out("\r\n"); WriteFile(GetStdHandle((u32)-11), g_out, (u32)g_on, &w, NULL); ExitProcess(ok ? 0 : 1); }
static void fail(const char* code) { g_on = 0; out("{\"ok\": false, \"error\": \""); out(code); out("\"}"); finish(0); }
static void fail_detail(const char* code, const char* d) { g_on = 0; out("{\"ok\": false, \"error\": \""); out(code); out("\", \"detail\": \""); out(d); out("\"}"); finish(0); }

typedef struct { u8* p; u64 n; } buf;
static buf readall(const char* path) {
    buf b = { 0, 0 }; i64 sz = 0; u32 got;
    void* h = CreateFileA(path, 0x80000000, 1, NULL, 3, 0x80, NULL);
    if (h == INVALID) fail_detail("failed", path);
    if (!GetFileSizeEx(h, &sz) || sz < 0) fail_detail("failed", path);
    b.p = xalloc((u64)sz + 16); b.n = (u64)sz;
    u64 at = 0;
    while (at < b.n) { u32 want = (b.n - at) > 0x40000000 ? 0x40000000 : (u32)(b.n - at); if (!ReadFile(h, b.p + at, want, &got, NULL) || !got) fail_detail("failed", path); at += got; }
    CloseHandle(h); return b;
}
static void writeall(const char* path, const u8* p, u64 n) {
    u32 w; void* h = CreateFileA(path, 0x40000000, 0, NULL, 2, 0x80, NULL);
    if (h == INVALID) fail_detail("failed", path);
    u64 at = 0;
    while (at < n) { u32 want = (n - at) > 0x40000000 ? 0x40000000 : (u32)(n - at); if (!WriteFile(h, p + at, want, &w, NULL) || !w) fail_detail("failed", path); at += w; }
    CloseHandle(h);
}

/* ---------------- constants (xbox_crypt.py) ---------------- */
#define HDR 0x170
#define MAC_SIZE 32
#define RVA_SELFTEST 0x5643e40
#define RVA_CTR_INIT 0x5644bd0
#define RVA_CTR_RUN 0x5644da0
#define RVA_MAC_INIT 0x5603f60
#define RVA_MAC_ADD 0x5604100
#define RVA_MAC_END 0x5604180
#define RVA_KEY_TABLE 0x66e5900
#define RVA_CTR_IV 0x62fda90
#define RVA_MAC_KEY 0x66fd190
#define SAVE_KEY_ID 0xc302000000ULL
#define SAVE_KEY_LEN 4340
#define SAVE_KEY_MAGIC 0x3ff44bfbu
#define MAC_KEY_LEN 0x17a
#define CRYPT_OK 0x3f1ba1a4u
#define MAC_OK 0x21a4eec3u
static const u32 ALLOCS[] = { 0x90830, 0x4d9c160, 0x4f97130 };
static const u32 FREES[] = { 0x4d9c130 };

static u32 joaat_s(const u8* b, u64 n, u32 h) {
    for (u64 i = 0; i < n; i++) {
        int c = (signed char)b[i];
        h = h + (u32)c; h = h + (h << 10); h ^= h >> 6;
    }
    h = h + (h << 3); h ^= h >> 11;
    return h + (h << 15);
}
static u32 header_sum(const u8* b) { u8 h[HDR]; mcpy(h, b, HDR); mset(h + 0x160, 0, 4); return joaat_s(h, HDR, 0x4bf672ed); }
static int is_story(const u8* b, u64 n) {
    if (n < HDR || mcmp(b, "ASAV", 4)) fail("not_asav");
    return rd32(b + 4) == 2 && rd32(b + 8) == 1 && rd32(b + 12) == 3 && rd32(b + 16) == 0x180;
}

/* ---------------- LZ4 block (as in xbox_crypt.py) ---------------- */
static buf lz4_decompress(const u8* src, u64 n, u64 size) {
    buf o; o.p = xalloc(size + 16); o.n = 0; u64 i = 0;
    while (i < n) {
        u8 t = src[i++]; u64 ll = t >> 4;
        if (ll == 15) for (;;) { if (i >= n) fail("lz4"); u8 x = src[i++]; ll += x; if (x != 255) break; }
        if (i + ll > n || o.n + ll > size) fail("lz4");
        mcpy(o.p + o.n, src + i, ll); o.n += ll; i += ll;
        if (i >= n) break;
        if (i + 2 > n) fail("lz4");
        u64 off = src[i] | (u64)src[i + 1] << 8; i += 2;
        if (!(off > 0 && off <= o.n)) fail("lz4");
        u64 ml = (t & 15) + 4;
        if (ml == 19) for (;;) { if (i >= n) fail("lz4"); u8 x = src[i++]; ml += x; if (x != 255) break; }
        if (o.n + ml > size) fail("lz4");
        u64 s = o.n - off;
        for (u64 k = 0; k < ml; k++) o.p[o.n + k] = o.p[s + k];
        o.n += ml;
    }
    if (o.n != size) fail("lz4");
    return o;
}
static void lz4_len(u8* out, u64* on, u64 n) { while (n >= 255) { out[(*on)++] = 255; n -= 255; } out[(*on)++] = (u8)n; }
#define HBITS 16
static buf lz4_compress(const u8* src, u64 n) {
    buf o; o.p = xalloc(n + n / 255 + 64); o.n = 0;
    i64* table = xalloc(sizeof(i64) << HBITS);
    for (u64 k = 0; k < (1ULL << HBITS); k++) table[k] = -1;
    u64 anchor = 0, i = 0;
    i64 limit = (i64)n - 12;
    while ((i64)i < limit) {
        u32 key = rd32(src + i); u32 hs = (key * 2654435761u) >> (32 - HBITS);
        i64 ref = table[hs]; table[hs] = (i64)i;
        if (ref < 0 || rd32(src + ref) != key || i - (u64)ref > 0xffff) { i++; continue; }
        u64 m = 4, end = n - 5;
        while (i + m < end && src[ref + m] == src[i + m]) m++;
        u64 lit = i - anchor;
        u64 tok = o.n++;
        o.p[tok] = (u8)(((lit < 15 ? lit : 15) << 4) | ((m - 4) < 15 ? (m - 4) : 15));
        if (lit >= 15) lz4_len(o.p, &o.n, lit - 15);
        mcpy(o.p + o.n, src + anchor, lit); o.n += lit;
        u64 d = i - (u64)ref; o.p[o.n++] = (u8)d; o.p[o.n++] = (u8)(d >> 8);
        if (m - 4 >= 15) lz4_len(o.p, &o.n, m - 19);
        for (u64 k = i + 1; (i64)k < (i64)(i + m) && (i64)k < limit; k += 7) table[(rd32(src + k) * 2654435761u) >> (32 - HBITS)] = (i64)k;
        i += m; anchor = i;
    }
    u64 lit = n - anchor;
    o.p[o.n++] = (u8)((lit < 15 ? lit : 15) << 4);
    if (lit >= 15) lz4_len(o.p, &o.n, lit - 15);
    mcpy(o.p + o.n, src + anchor, lit); o.n += lit;
    return o;
}

/* ---------------- the game image ---------------- */
typedef u32 (*fn0)(void);
typedef u32 (*fn2)(void*, void*);
typedef u32 (*fn3)(void*, void*, u64);
typedef u32 (*fn4)(void*, void*, u64, void*);
static u8* g_base; static u64 g_size; static u8 g_key[SAVE_KEY_LEN];

static void game_load(const char* exe) {
    buf raw = readall(exe);
    if (raw.n < 0x400) fail("not_exe");
    u32 pe = rd32(raw.p + 0x3c);
    if (pe + 0x200 > raw.n || mcmp(raw.p, "MZ", 2) || mcmp(raw.p + pe, "PE\0\0", 4)) fail("not_exe");
    u16 nsec = rd16(raw.p + pe + 6), optsz = rd16(raw.p + pe + 20);
    u32 opt = pe + 24;
    if (rd16(raw.p + opt) != 0x20b) fail("not_exe");
    u64 pref = rd64(raw.p + opt + 24); u32 size = rd32(raw.p + opt + 56);
    u32 dva[16], dsz[16];
    for (int k = 0; k < 16; k++) { dva[k] = rd32(raw.p + opt + 112 + 8 * k); dsz[k] = rd32(raw.p + opt + 112 + 8 * k + 4); }
    u8* base = VirtualAlloc((void*)pref, size, 0x3000, 0x40);
    if (!base) base = VirtualAlloc(NULL, size, 0x3000, 0x40);
    if (!base) fail_detail("failed", "no memory for the game image");
    g_base = base; g_size = size;
    mcpy(base, raw.p, 0x1000);
    for (u16 s = 0; s < nsec; s++) {
        const u8* sh = raw.p + opt + optsz + 40 * s + 8;
        u32 vsize = rd32(sh), va = rd32(sh + 4), rsize = rd32(sh + 8), rptr = rd32(sh + 12);
        u32 n = rsize < (vsize ? vsize : rsize) ? rsize : (vsize ? vsize : rsize);
        if ((u64)rptr + n > raw.n || (u64)va + n > size) fail("not_exe");
        mcpy(base + va, raw.p + rptr, n);
    }
    if ((u64)base != pref) {
        u64 d = (u64)base - pref; u32 at = dva[5], end = dva[5] + dsz[5];
        while (at < end) {
            u32 page = rd32(base + at), bsize = rd32(base + at + 4);
            if (bsize < 8) break;
            for (u32 k = 0; k < (bsize - 8) / 2; k++) {
                u16 e = rd16(base + at + 8 + 2 * k);
                if (e >> 12 == 10) { u8* p = base + page + (e & 0xfff); wr64(p, rd64(p) + d); }
            }
            at += bsize;
        }
    }
    u8* traps = VirtualAlloc(NULL, 0x10000, 0x3000, 0x40);
    u32 ntrap = 0, at = dva[1];
    for (;;) {
        u32 oft = rd32(base + at), name = rd32(base + at + 12), ft = rd32(base + at + 16);
        if (!name) break;
        void* h = LoadLibraryA((const char*)(base + name));
        u32 th = oft ? oft : ft, slot = ft;
        for (;;) {
            u64 v = rd64(base + th);
            if (!v) break;
            void* a = NULL;
            if (h && !(v >> 63)) a = GetProcAddress(h, (const char*)(base + (v & 0x7fffffff) + 2));
            if (!a) {
                u8* t = traps + 8 * (ntrap % 0x1000); ntrap++;
                t[0] = 0x0f; t[1] = 0x0b; mset(t + 2, 0xcc, 6); a = t;
            }
            wr64(base + slot, (u64)a);
            th += 8; slot += 8;
        }
        at += 20;
    }
    void* ucrt = LoadLibraryA("ucrtbase.dll");
    u64 mal = ucrt ? (u64)GetProcAddress(ucrt, "malloc") : 0;
    if (!mal) fail_detail("failed", "ucrtbase malloc not found");
    for (u32 k = 0; k < sizeof ALLOCS / sizeof ALLOCS[0]; k++) {
        u8* p = base + ALLOCS[k]; p[0] = 0xff; p[1] = 0x25; wr32(p + 2, 0); wr64(p + 6, mal);
    }
    for (u32 k = 0; k < sizeof FREES / sizeof FREES[0]; k++) { u8* p = base + FREES[k]; p[0] = 0x31; p[1] = 0xc0; p[2] = 0xc3; }
    /* check(): the tables must be where v1.0.2.1 has them */
    const u8* kt = base + RVA_KEY_TABLE + 24 * 22;
    u64 k = rd64(kt), p = rd64(kt + 8), n = rd64(kt + 16);
    int ok = k == SAVE_KEY_ID && n == SAVE_KEY_LEN && p > (u64)base && p - (u64)base < g_size - n;
    if (!ok) fail("game_version");
    mcpy(g_key, (const u8*)p, SAVE_KEY_LEN);
    const u8* mk = base + RVA_MAC_KEY - 0x30;
    if (rd32(g_key) != SAVE_KEY_MAGIC || rd64(mk) != 0x400000000ULL || rd64(mk + 8) - (u64)base != RVA_MAC_KEY || rd64(mk + 16) != MAC_KEY_LEN)
        fail("game_version");
    if (((fn0)(base + RVA_SELFTEST))() != CRYPT_OK) fail("game_selftest");
}

static u8* ctr(const u8* data, u64 n) {
    u8* kb = xalloc(SAVE_KEY_LEN); mcpy(kb, g_key, SAVE_KEY_LEN);
    u8* iv = xalloc(16); mcpy(iv, g_base + RVA_CTR_IV, 16);
    void* ctx = NULL;
    if (((fn4)(g_base + RVA_CTR_INIT))(kb, iv, 16, &ctx) != CRYPT_OK) fail("cipher");
    u8* src = xalloc(n); mcpy(src, data, n);
    u8* dst = xalloc(n);
    if (((fn4)(g_base + RVA_CTR_RUN))(ctx, src, n, dst) != CRYPT_OK) fail("cipher");
    return dst;
}
static void mac(const u8* data, u64 n, u8 outm[MAC_SIZE]) {
    u8* kb = xalloc(MAC_KEY_LEN); mcpy(kb, g_base + RVA_MAC_KEY, MAC_KEY_LEN);
    void* ctx = NULL; u8* src = xalloc(n); mcpy(src, data, n); u8* o = xalloc(64);
    if (((fn2)(g_base + RVA_MAC_INIT))(kb, &ctx) != MAC_OK || ((fn3)(g_base + RVA_MAC_ADD))(ctx, src, n) != MAC_OK
        || ((fn2)(g_base + RVA_MAC_END))(ctx, o) != MAC_OK) fail("mac");
    mcpy(outm, o, MAC_SIZE);
}

static buf unpack(const u8* b0, u64 n) {
    if (!is_story(b0, n)) fail("not_story");
    if (rd32(b0 + 0x160) != header_sum(b0)) fail("header_sum");
    if (rd64(b0 + 0x168) != n || n < HDR + MAC_SIZE || (n - HDR - MAC_SIZE) % 16) fail("size");
    u8 m[MAC_SIZE]; mac(b0, n - MAC_SIZE, m);
    if (mcmp(m, b0 + n - MAC_SIZE, MAC_SIZE)) fail("mac");
    u64 csz = rd32(b0 + 0x18) - (u64)HDR, usz = rd32(b0 + 0x1c) - (u64)HDR;
    u64 pn = n - HDR - MAC_SIZE;
    u8* p = ctr(b0 + HDR, pn);
    u8 pad = p[pn - 1];
    if (!(pad >= 1 && pad <= 16)) fail("padding");
    for (u64 k = pn - pad; k < pn; k++) if (p[k] != pad) fail("padding");
    if (pn - pad != csz) fail("padding");
    buf j = lz4_decompress(p, csz, usz);
    if (j.n < 4 || mcmp(j.p, "JSAV", 4)) fail("not_jsav");
    return j;
}

static void pack(buf jsav, buf old0, buf old1, buf* o0, buf* o1) {
    if (jsav.n < 4 || mcmp(jsav.p, "JSAV", 4) || !is_story(old0.p, old0.n) || old1.n != 0x128) fail("pack_input");
    buf c = lz4_compress(jsav.p, jsav.n);
    u64 pad = 16 - (c.n & 15);
    u8 h[HDR]; mcpy(h, old0.p, HDR);
    wr32(h + 0x18, (u32)(HDR + c.n)); wr32(h + 0x1c, (u32)(HDR + jsav.n));
    wr64(h + 0x168, HDR + c.n + pad + MAC_SIZE);
    wr32(h + 0x160, header_sum(h));
    u64 pn = c.n + pad;
    u8* plain = xalloc(pn); mcpy(plain, c.p, c.n); mset(plain + c.n, (int)pad, pad);
    u8* enc = ctr(plain, pn);
    o0->n = HDR + pn + MAC_SIZE; o0->p = xalloc(o0->n);
    mcpy(o0->p, h, HDR); mcpy(o0->p + HDR, enc, pn);
    mac(o0->p, HDR + pn, o0->p + HDR + pn);
    o1->n = 0x128; o1->p = xalloc(0x128); mcpy(o1->p, old1.p, 0x128);
    wr32(o1->p + 4, (u32)o0->n);
    wr32(o1->p + 8, joaat_s(o0->p, o0->n, 0));
    wr32(o1->p + 0x1c, (u32)(HDR + c.n)); wr32(o1->p + 0x20, (u32)(HDR + jsav.n));
    u32 s = joaat_s(o1->p + 0x24, 0x100, joaat_s(o1->p + 0x10, 8, 0));
    static const u32 offs[] = { 0x18, 0x1c, 0x20, 0x8 };
    for (int k = 0; k < 4; k++) s = joaat_s(o1->p + offs[k], 4, s);
    wr32(o1->p + 0xc, s);
    buf back = unpack(o0->p, o0->n);
    if (back.n != jsav.n || mcmp(back.p, jsav.p, jsav.n)) fail("read_back");
}

/* ---------------- command line ---------------- */
static char* g_argv[16]; static int g_argc;
static void parse_args(void) {
    char* s = GetCommandLineA(); u64 n = slen(s);
    char* buf2 = xalloc(n + 16); char* w = buf2; u64 i = 0;
    while (i < n && g_argc < 16) {
        while (i < n && (s[i] == ' ' || s[i] == '\t')) i++;
        if (i >= n) break;
        g_argv[g_argc++] = w;
        int q = 0;
        while (i < n && (q || (s[i] != ' ' && s[i] != '\t'))) { if (s[i] == '"') { q = !q; i++; continue; } *w++ = s[i++]; }
        *w++ = 0;
    }
}
static int eq(const char* a, const char* b) { while (*a && *a == *b) { a++; b++; } return *a == *b; }

void mainCRTStartup(void) {
    parse_args();
    if (g_argc < 3) fail("usage");
    const char* cmd = g_argv[1];
    if (eq(cmd, "check") && g_argc == 3) { game_load(g_argv[2]); out("{\"ok\": true}"); finish(1); }
    if (eq(cmd, "unpack") && g_argc == 5) {
        game_load(g_argv[2]);
        buf b0 = readall(g_argv[3]);
        buf j = unpack(b0.p, b0.n);
        writeall(g_argv[4], j.p, j.n);
        out("{\"ok\": true, \"size\": "); outn(j.n); out("}"); finish(1);
    }
    if (eq(cmd, "pack") && g_argc == 8) {
        game_load(g_argv[2]);
        buf j = readall(g_argv[3]), o0 = readall(g_argv[4]), o1 = readall(g_argv[5]);
        buf n0, n1; pack(j, o0, o1, &n0, &n1);
        writeall(g_argv[6], n0.p, n0.n); writeall(g_argv[7], n1.p, n1.n);
        out("{\"ok\": true, \"size\": "); outn(n0.n); out("}"); finish(1);
    }
    fail("usage");
}
