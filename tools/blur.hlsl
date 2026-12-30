// Motion blur for the recorder: finds how things moved between two pictures and fills in what was
// between them. Compiled into win/shaders.blood by tools/shaders.py.
// Movements are in pixels of the whole picture, from the older picture to the newer one, and belong
// to where things are halfway between the two.

Texture2D<float4> T0 : register(t0);
Texture2D<float4> T1 : register(t1);
Texture2D<float4> T2 : register(t2);
Texture2D<float4> T3 : register(t3);
Texture2D<float4> T4 : register(t4);
SamplerState Soft : register(s0);

cbuffer Numbers : register(b0) {
    float4 Size;   // width, height, 1 / width, 1 / height of the whole picture
    float4 Step;   // pixels of the whole picture in one texel, reach, spacing of the window
    float4 Part;   // from, to, weight, whether there is an older picture
};

struct Spot { float4 at : SV_Position; float2 uv : TEXCOORD0; };

Spot whole(uint id : SV_VertexID) {
    Spot s;
    s.uv = float2((id << 1) & 2, id & 2);
    s.at = float4(s.uv * float2(2, -2) + float2(-1, 1), 0, 1);
    return s;
}

// How a turn of the camera moves what is at uv. A turn is how far the middle goes, and how much faster it
// gets towards the edges, which depends on how wide the game looks.
float2 turned(float3 turn, float2 uv) {
    float2 p = (uv * 2 - 1) * float2(1, Size.y * Size.z);
    return turn.xy + turn.z * p * dot(p, turn.xy);
}

// A video's picture in the colours of a screen: T0 its brightness, T1 its colours, BT.709 in limited range. The
// colours are half as large, each in the middle of four pixels, where the scaler that made them puts them.
float4 develop(Spot s) : SV_Target {
    float y = (T0.Load(int3(s.at.xy, 0)).r * 255 - 16) / 219;
    float2 c = (T1.SampleLevel(Soft, s.uv, 0).rg * 255 - 128) / 224;
    return float4(saturate(float3(y + 1.5748 * c.y, y - 0.1873 * c.x - 0.4681 * c.y, y + 1.8556 * c.x)), 1);
}

// T0 the new picture, T1 the one before. Alpha says how surely this belongs to what is drawn over a
// game, a crosshair or numbers: it stands out and stays the same, but for the noise that a stream or a sharpening filter adds.
float4 take(Spot s) : SV_Target {
    int3 p = int3(s.at.xy, 0);
    float3 c = T0.Load(p).rgb;
    if (Part.w < 0.5) return float4(c, 0);
    float4 old = T1.Load(p);
    float3 d = abs(c - old.rgb);
    float off = max(d.r, max(d.g, d.b)) * 255;
    if (off > 40) return float4(c, 0);
    float3 most = 0;
    [unroll] for (int y = -1; y <= 1; y++) [unroll] for (int x = -1; x <= 1; x++)
        most = max(most, max(abs(T0.SampleLevel(Soft, s.uv + int2(x, y) * 2 * Size.zw, 0).rgb - c), abs(T0.SampleLevel(Soft, s.uv + int2(x, y) * 9 * Size.zw, 0).rgb - c)));
    if (max(most.r, max(most.g, most.b)) < 0.08) return float4(c, 0);
    // An edge along the way the camera turns (T2, a picture ago) stays the same too, and is not drawn over anything.
    float2 cam = turned(T2.Load(int3(0, 0, 0)).xyz, s.uv);
    float3 e = abs(c - T1.SampleLevel(Soft, s.uv - cam * Size.zw, 0).rgb);
    if (length(cam) > 4 && max(e.r, max(e.g, e.b)) * 255 < 14) return float4(c, old.a - 0.25);
    return float4(c, off < 14 ? old.a + 1.0 / 12 : old.a - 0.25);
}

float4 light(Spot s) : SV_Target {
    return dot(T0.SampleLevel(Soft, s.uv, 0).rgb, float3(0.299, 0.587, 0.114));
}

float4 halve(Spot s) : SV_Target { return T0.SampleLevel(Soft, s.uv, 0).r; }

// How badly the older picture (T0) and the newer one (T1) fit when things moved by v around uv.
float misfit(float2 uv, float2 v) {
    float2 h = v * 0.5 * Size.zw;
    float2 o = Step.x * Step.z * Size.zw;
    float sum = 0, n = 0;
    [unroll] for (int y = -2; y <= 2; y++) [unroll] for (int x = -2; x <= 2; x++) {
        float2 q = uv + float2(x, y) * o;
        float2 a = q - h, b = q + h;
        float on = all(a > 0) && all(a < 1) && all(b > 0) && all(b < 1);
        sum += on * abs(T0.SampleLevel(Soft, a, 0).r - T1.SampleLevel(Soft, b, 0).r);
        n += on;
    }
    return n < 7 ? 1 : sum / n;
}

// How much of what is in both pictures around uv would not be there halfway if things moved by v: a wall fits the wall
// on the other side of a knife that hangs before it.
float skipped(float2 uv, float2 v) {
    float2 h = v * 0.5 * Size.zw;
    float2 o = Step.x * Step.z * Size.zw;
    float sum = 0;
    [unroll] for (int y = -2; y <= 2; y++) [unroll] for (int x = -2; x <= 2; x++) {
        float2 q = uv + float2(x, y) * o;
        float a = T0.SampleLevel(Soft, q, 0).r, b = T1.SampleLevel(Soft, q, 0).r;
        float m = (T0.SampleLevel(Soft, q - h, 0).r + T1.SampleLevel(Soft, q + h, 0).r) / 2;
        sum += max(0, min(abs(m - a), abs(m - b)) - abs(a - b));
    }
    return sum / 25;
}

void attempt(float2 uv, float2 v, float extra, inout float3 best) {
    float c = misfit(uv, v) + extra;
    if (c < best.z) best = float3(v, c);
}

void attempt2(float2 uv, float2 v, float extra, inout float3 best, inout float3 close) {
    float c = misfit(uv, v) + extra;
    if (c < best.z) best = float3(v, c);
    if (c < close.z && length(v) < 50) close = float3(v, c);
}

// The best movement, unless it skips over what a small one explains about as well.
void unskip(float2 uv, inout float3 best, float3 close) {
    if (length(best.xy) >= 50 && close.z < best.z + skipped(uv, best.xy)) best = close;
}

// How much there is to see here that says how things moved: 1, or 0.75 for an edge, which only says it one
// way, or 0.25 for a plain wall or sky, which looks the same however it moved.
float telling(float2 uv, float2 v) {
    float4 d;
    float o = 3 * Step.x;
    d.x = misfit(uv, v + float2(o, 0)); d.y = misfit(uv, v - float2(o, 0));
    d.z = misfit(uv, v + float2(0, o)); d.w = misfit(uv, v - float2(0, o));
    bool2 says = float2(min(d.x, d.y), min(d.z, d.w)) > 0.014;
    return all(says) ? 1 : any(says) ? 0.75 : 0.25;
}

// The smallest pictures: every movement within reach.
float4 search(Spot s) : SV_Target {
    float3 best = float3(0, 0, misfit(s.uv, 0) - 0.002), close = best;
    int rx = (int)Step.y, ry = rx / 2;
    [loop] for (int y = -ry; y <= ry; y++) [loop] for (int x = -rx; x <= rx; x++) {
        float2 v = float2(x, y) * Step.x;
        attempt2(s.uv, v, length(v) * 0.00001, best, close);
    }
    unskip(s.uv, best, close);
    return float4(best, telling(s.uv, best.xy));
}

// Larger pictures: the best of what was found around here (T2), then a closer look. What repeats, such
// as windows, fits more than one way, and near an edge nothing fits: then the camera (T3) decides.
float4 refine(Spot s) : SV_Target {
    float w, h;
    T2.GetDimensions(w, h);
    float3 best = float3(T2.SampleLevel(Soft, s.uv, 0).xy, 0);
    best.z = misfit(s.uv, best.xy) - 0.001;
    float rest = misfit(s.uv, 0);
    if (rest < best.z) best = float3(0, 0, rest);
    float3 close = float3(0, 0, rest);
    if (length(best.xy) < 50 && best.z < rest) close = best;
    int2 at = int2(s.uv * float2(w, h));
    [loop] for (uint i = 1; i < 9; i += 2) {
        int2 q = clamp(at + int2(i % 3, i / 3) - int2(1, 1), 0, int2(w, h) - 1);
        attempt2(s.uv, T2.Load(int3(q, 0)).xy, 0, best, close);
    }
    // What moved a picture ago (T4) mostly goes on like that.
    float2 went = T4.SampleLevel(Soft, s.uv, 0).xy;
    attempt2(s.uv, went, 0.0005, best, close);
    attempt2(s.uv, T4.SampleLevel(Soft, s.uv - went * Size.zw, 0).xy, 0.0005, best, close);
    // Small things that move on their own were too small to be seen in the smallest pictures.
    int r = (int)Step.y;
    if (r > 1) {
        [loop] for (int y = -r; y <= r; y++) [loop] for (int x = -r; x <= r; x++)
            attempt2(s.uv, float2(x, y) * Step.x, 0.002, best, close);
    }
    unskip(s.uv, best, close);
    float2 turn = turned(T3.Load(int3(0, 0, 0)).xyz, s.uv);
    // Where even standing still fits, the camera has little say: that may be a hand or a gun.
    float c = misfit(s.uv, turn);
    if (c < 1) c = min(c + skipped(s.uv, turn) * 1.5, 0.99);
    if (rest > 0.012 ? c * 0.75 - 0.004 < best.z : c < best.z + 0.003 && c < rest * 0.6) best = float3(turn, rest > 0.012 ? c * 0.75 - 0.004 : c - 0.003);
    // The turn brings this in from outside the picture, or takes it out: there is nothing to compare.
    if (c >= 1 && rest > 0.012) return float4(turn, c, 0);
    [loop] for (float reach = 1; reach > Step.w; reach *= 0.5) {
        float2 from = best.xy;
        [loop] for (uint k = 0; k < 9; k++) if (k != 4) attempt(s.uv, from + (float2(k % 3, k / 3) - 1) * (reach * Step.x), 0.0002, best);
    }
    // Hardly better than anything else: this is hidden in one of the two pictures, which alpha says.
    if (rest > 0.012 && best.z > 0.012 && best.z > 0.55 * rest) return float4(turn, best.z, 0);
    // Plain walls and sky fit whatever they do: what is around them knows.
    if (length(turn) > 3 && max(rest, max(misfit(s.uv, turn), misfit(s.uv, turn * 0.5))) < 0.012) return float4(best.xy, best.z, 0.25);
    return float4(best, telling(s.uv, best.xy));
}

// What was hidden moved like what is around it, and not like what hid it: a hand or a gun does not go
// with the camera (T1). What could have moved in any way goes with whichever of the two is nearest.
float4 fill(Spot s) : SV_Target {
    float4 here = T0.Load(int3(s.at.xy, 0));
    if (here.a > 0.5) return here;
    float w, h;
    T0.GetDimensions(w, h);
    float3 turn = T1.Load(int3(0, 0, 0)).xyz;
    float2 cam = turned(turn, s.uv);
    float3 with_ = 0, own = 0;
    [loop] for (float far = 1.5; far < 60; far *= 1.4) [loop] for (uint k = 0; k < 12; k++) {
        float2 o;
        sincos(k * 0.5236 + far, o.y, o.x);
        int2 q = int2(s.at.xy + o * far);
        if (any(q < 0) || any(q >= int2(w, h))) continue;
        float4 v = T0.Load(int3(q, 0));
        if (v.a < 0.5) continue;
        float much = 1 / (far * far);
        float2 there = turned(turn, (q + 0.5) / float2(w, h));
        if (length(v.xy - there) < 0.4 * length(there) + 5) with_ += float3(v.xy - there, 1) * much;
        else own += float3(v.xy, 1) * much;
    }
    if (own.z > with_.z * (here.a > 0.1 ? 1.5 : 3)) return float4(own.xy / own.z, here.z, 1);
    return with_.z > 0 ? float4(cam + with_.xy / with_.z, here.z, 1) : float4(cam, here.z, 1);
}

// Four times as fine: of the movements found around here (T2) the one that fits this very place, so that it
// changes where things end and not somewhere near.
float4 sharpen(Spot s) : SV_Target {
    float w, h;
    T2.GetDimensions(w, h);
    int2 at = (int2)floor(s.uv * float2(w, h));
    float3 here = T2.Load(int3(at, 0)).xyz;
    float3 best = float3(here.xy, misfit(s.uv, here.xy) - 0.003);
    float apart = 0;
    [loop] for (uint i = 0; i < 9; i++) if (i != 4) {
        float2 v = T2.Load(int3(clamp(at + (int2(i % 3, i / 3) - 1) * 2, 0, int2(w, h) - 1), 0)).xy;
        if (length(v - here.xy) > 1.5) attempt(s.uv, v, length(v) > 8 ? skipped(s.uv, v) * 0.5 : 0, best);
    }
    return float4(best.xy, max(best.z, 0), 1);
}

// The movement most like those around it, so a single wrong one goes.
float4 agree(Spot s) : SV_Target {
    int2 at = int2(s.at.xy);
    float w, h;
    T0.GetDimensions(w, h);
    float3 all_[9];
    [unroll] for (uint i = 0; i < 9; i++) all_[i] = T0.Load(int3(clamp(at + int2(i % 3, i / 3) - int2(1, 1), 0, int2(w, h) - 1), 0)).xyz;
    float least = 1e9;
    float3 best = all_[4];
    [unroll] for (int k = 0; k < 9; k++) {
        float sum = k == 4 ? -0.5 : 0;
        [unroll] for (int j = 0; j < 9; j++) sum += length(all_[k].xy - all_[j].xy);
        if (sum < least) { least = sum; best = all_[k]; }
    }
    return float4(best, 1);
}

// Brightness (T0) without what changes slowly from place to place (T1, a small picture).
float4 edges(Spot s) : SV_Target {
    float w, h;
    T1.GetDimensions(w, h);
    float sum = 0;
    [unroll] for (int y = -1; y <= 1; y++) [unroll] for (int x = -1; x <= 1; x++)
        sum += T1.SampleLevel(Soft, s.uv + float2(x, y) / float2(w, h), 0).r * (x ? 1 : 2) * (y ? 1 : 2);
    return T0.Load(int3(s.at.xy, 0)).r - sum / 16;
}

// One texel for each way the camera may have turned, around the best so far (T2): how well one of three large parts of
// the older picture (T0) is found again in the newer one (T1). They are where games show what is far away, not a
// gun or numbers: those are sharp and stand still while everything turns, and would have the most to say.
float4 pan(Spot s) : SV_Target {
    static const float4 PARTS[3] = { float4(0.3125, 0.1667, 0.375, 0.3056), float4(0.5156, 0.1667, 0.375, 0.3056), float4(0.1094, 0.25, 0.375, 0.3056) };
    float w, h;
    T0.GetDimensions(w, h);
    int2 v = (int2)floor(s.at.xy) - (int2)Step.yz;
    if (Part.x > 0) v += (int2)round(T2.Load(int3(0, 0, 0)).xy / Step.x);
    float best = -1;
    [loop] for (int i = 0; i < 3; i++) {
        int2 from = (int2)round(PARTS[i].xy * float2(w, h)), many = (int2)round(PARTS[i].zw * float2(w, h));
        if (any(from + v < 0) || any(from + many + v > int2(w, h))) continue;
        float n = 0, a = 0, b = 0, aa = 0, bb = 0, ab = 0;
        int by = (int)Step.w;
        [loop] for (int y = 0; y < many.y; y += by) [loop] for (int x = 0; x < many.x; x += by) {
            int2 q = from + int2(x, y);
            float o = T0.Load(int3(q, 0)).r, m = T1.Load(int3(q + v, 0)).r;
            n++; a += o; b += m; aa += o * o; bb += m * m; ab += o * m;
        }
        float spread = (aa - a * a / n) * (bb - b * b / n);
        // A plain wall says nothing.
        if (spread > n * n * 1e-12) best = max(best, (ab - a * b / n) / sqrt(spread));
    }
    return float4(v * Step.x, 0, best);
}

// One texel: the best of them (T0). The last time (Step.x), between it and those beside it.
float4 camera(Spot s) : SV_Target {
    int w, h;
    T0.GetDimensions(w, h);
    float4 best = float4(0, 0, 0, 0);
    int2 at = -1;
    [loop] for (int y = 0; y < h; y++) [loop] for (int x = 0; x < w; x++) {
        float4 v = T0.Load(int3(x, y, 0));
        if (v.a > best.a) { best = v; at = int2(x, y); }
    }
    if (Step.x > 0 && at.x >= 0) {
        float2 low = float2(T0.Load(int3(max(at.x - 1, 0), at.y, 0)).a, T0.Load(int3(at.x, max(at.y - 1, 0), 0)).a);
        float2 high = float2(T0.Load(int3(min(at.x + 1, w - 1), at.y, 0)).a, T0.Load(int3(at.x, min(at.y + 1, h - 1), 0)).a);
        float2 d = low + high - 2 * best.a;
        if (at.x > 0 && at.x < w - 1 && d.x < 0) best.x += clamp((low.x - high.x) / (2 * d.x), -0.5, 0.5) * Step.x;
        if (at.y > 0 && at.y < h - 1 && d.y < 0) best.y += clamp((low.y - high.y) / (2 * d.y), -0.5, 0.5) * Step.x;
    }
    return best;
}

// One texel for each of how wide the game may look: how well the turn (T2) then explains all of the picture. What
// stands still says nothing about it.
float4 wide(Spot s) : SV_Target {
    static const float WIDE[8] = { 0, 0.2, 0.4, 0.7, 1, 1.4, 1.9, 2.6 };
    float4 turn = T2.Load(int3(0, 0, 0));
    turn.z = WIDE[(uint)s.at.x];
    float got = 0;
    [loop] for (int i = 0; i < 40; i++) {
        float sum = 0, rest = 0, n = 0;
        [loop] for (int k = 0; k < 30; k++) {
            float2 q = (float2(i % 8, i / 8) + (float2(k % 6, k / 6) + 0.5) / float2(6, 5)) / float2(8, 5);
            float2 v = turned(turn.xyz, q) * 0.5 * Size.zw;
            if (any(q - abs(v) < 0) || any(q + abs(v) > 1)) continue;
            sum += abs(T0.SampleLevel(Soft, q - v, 0).r - T1.SampleLevel(Soft, q + v, 0).r);
            rest += abs(T0.SampleLevel(Soft, q, 0).r - T1.SampleLevel(Soft, q, 0).r);
            n++;
        }
        if (n > 14 && rest / n > 0.004) got += saturate(1 - sum / rest);
    }
    // Nobody can tell from a small turn.
    return float4(turn.xyz, length(turn.xy) < 6 ? 1 - turn.z : 1 + got - turn.z * 0.1);
}

// What moves on its own, unlike the camera (T1), near enough to pass over here. Alpha is how much around
// here nothing explains: movements that fit badly, or that have nothing to do with their neighbours'.
float4 passing(Spot s) : SV_Target {
    float3 turn = T1.Load(int3(0, 0, 0)).xyz;
    float3 best = 0;
    float odd = 0, n = 0;
    [loop] for (int y = -7; y <= 7; y++) [loop] for (int x = -7; x <= 7; x++) {
        float2 o = float2(x, y) * 20;
        float2 q = s.uv + o * Size.zw;
        if (any(q < 0) || any(q > 1)) continue;
        float3 f = T0.SampleLevel(Soft, q, 0).xyz;
        float2 v = f.xy, right = T0.SampleLevel(Soft, q + float2(20, 0) * Size.zw, 0).xy, below = T0.SampleLevel(Soft, q + float2(0, 20) * Size.zw, 0).xy;
        odd += f.z > 0.05 || max(length(v - right), length(v - below)) > 10 + 0.3 * length(v);
        n++;
        float own = length(v - turned(turn, q));
        if (own > best.z && own > 3 && length(o) < length(v) * 0.5 + 40) best = float3(v, own);
    }
    return float4(best, odd / max(n, 1));
}

// One texel: the turn (T1), and how much of the picture no movement (T0) explains, as where something blows up. What is
// made up between two such pictures is torn.
float4 torn(Spot s) : SV_Target {
    float sum = 0;
    [loop] for (int i = 0; i < 2304; i++) {
        float2 q = (float2(i % 64, i / 64) + 0.5) / float2(64, 36);
        float2 v = T0.SampleLevel(Soft, q, 0).xy;
        float apart = max(length(v - T0.SampleLevel(Soft, q + float2(24, 0) * Size.zw, 0).xy), length(v - T0.SampleLevel(Soft, q + float2(0, 24) * Size.zw, 0).xy));
        sum += max(smoothstep(0.03, 0.08, T0.SampleLevel(Soft, q, 0).z), smoothstep(8, 24, apart - 0.2 * length(v)));
    }
    return float4(T1.Load(int3(0, 0, 0)).xy, sum / 2304, 1);
}

float alike(float2 a, float2 b) { return saturate(1.6 - length(a - b) / (1.5 + 0.2 * length(b))); }

float3 linear_(float3 c) { return c * c; }

// How unlike the two pictures are around uv, if things there moved by v.
float unlike(float2 uv, float2 v) {
    float2 h = v * 0.5 * Size.zw;
    float3 sum = 0;
    [unroll] for (int i = 0; i < 5; i++) {
        float2 o = float2(i == 1 ? 5 : i == 2 ? -5 : 0, i == 3 ? 5 : i == 4 ? -5 : 0) * Size.zw;
        sum += abs(T0.SampleLevel(Soft, uv + o - h, 0).rgb - T1.SampleLevel(Soft, uv + o + h, 0).rgb);
    }
    return max(sum.r, max(sum.g, sum.b)) / 5;
}

// Where two things meet that move differently, their movements mixed are neither's: the one of them, or the
// camera's, that fits best there.
float2 settled(float2 uv, float2 v, float2 cam) {
    float w, h;
    T2.GetDimensions(w, h);
    int2 at = (int2)floor(uv * float2(w, h) - 0.5);
    float2 near_[5];
    near_[4] = cam;
    float apart = 0;
    [unroll] for (int i = 0; i < 4; i++) {
        near_[i] = T2.Load(int3(clamp(at + int2(i & 1, i >> 1), 0, int2(w, h) - 1), 0)).xy;
        apart = max(apart, length(near_[i] - v));
    }
    if (apart < 1.5 + 0.05 * length(v)) return v;
    float least = unlike(uv, v) - 0.004;
    float2 best = v;
    [unroll] for (int k = 0; k < 5; k++) {
        float u = unlike(uv, near_[k]);
        if (u < least) { least = u; best = near_[k]; }
    }
    return best;
}

// Everything seen here from Part.x to Part.y of the way between two pictures: T0 older, T1 newer,
// T2 the movements, T3 what passes, T4 the camera's.
float4 blend(Spot s) : SV_Target {
    float4 here = T1.Load(int3(s.at.xy, 0));
    float from = Part.x, to = Part.y;
    if (Part.w < 0.5 || here.a > 0.7) return float4(linear_(here.rgb), 1) * Part.z;
    float2 cam = turned(T4.Load(int3(0, 0, 0)).xyz, s.uv);
    float2 v = settled(s.uv, T2.SampleLevel(Soft, s.uv, 0).xy, cam);
    float4 over = T3.SampleLevel(Soft, s.uv, 0);
    // Not a movement but another picture, as when a menu opens or a scene ends: the nearer of the two, never both.
    bool older = from + to < 1;
    float other = smoothstep(0.55, 0.70, over.a);
    float3 whole_ = linear_(older ? T0.Load(int3(s.at.xy, 0)).rgb : here.rgb);
    if (other > 0.99) return float4(whole_, 1) * Part.z;
    // What passes is in front only of what goes with the camera.
    bool two = over.z > 3 && length(over.xy - v) > 2 + 0.15 * length(v) && length(v - cam) < 2 + 0.2 * length(cam);
    // Most of what is near something that passes never has it in front.
    if (two) {
        float near_ = 0;
        [unroll] for (int p = 0; p < 5; p++) near_ = max(near_, alike(T2.SampleLevel(Soft, s.uv + over.xy * (0.5 - lerp(from, to, p / 4.0)) * Size.zw, 0).xy, over.xy));
        two = near_ > 0;
    }
    // Legs that swing and hands that turn may move in no way that was found. What is there is streaked in the
    // nearer picture alone then, and not mixed with the ground behind it. While the camera turns fast that would stand
    // out, and so would what is only hidden by something that passes.
    float calmly = 1 - smoothstep(14, 32, length(cam));
    float lost = 0, miss = 0;
    [unroll] for (int y = -1; y <= 1; y++) [unroll] for (int x = -1; x <= 1; x++) miss += T2.SampleLevel(Soft, s.uv + float2(x, y) * 6 * Size.zw, 0).z / 9;
    lost = calmly * smoothstep(0.015, 0.04, miss);
    float2 lone = v;
    lone *= min(1, 200 / max(length(lone), 0.01));
    float far = max(length(v), two ? length(over.xy) : 0) * (to - from);
    int n = clamp((int)ceil(far / 3.6), 1, 24);
    // Where everything around here moves alike, nothing can be in front of anything.
    float2 way = v * Size.zw;
    bool calm = !two && min(min(alike(T2.SampleLevel(Soft, s.uv + way * 0.5, 0).xy, v), alike(T2.SampleLevel(Soft, s.uv - way * 0.5, 0).xy, v)),
        min(alike(T2.SampleLevel(Soft, s.uv + way * 0.25, 0).xy, v), alike(T2.SampleLevel(Soft, s.uv - way * 0.25, 0).xy, v))) > 0.99;
    // What may be seen here: what is here halfway, what passes, and what goes with the camera behind both.
    float2 may[3] = { over.xy, v, cam };
    float front[3] = { 4.0, length(v - cam) > 3 + 0.1 * length(cam) ? 4.0 : 1, 1 };
    float4 sum = 0;
    float3 streak = 0;
    [loop] for (int i = 0; i < n; i++) {
        float t = from + (to - from) * (i + 0.5) / n;
        if (lost > 0) streak += lerp(linear_(T0.SampleLevel(Soft, s.uv - lone * t * Size.zw, 0).rgb), linear_(T1.SampleLevel(Soft, s.uv + lone * (1 - t) * Size.zw, 0).rgb), t) / n;
        if (lost > 0.99) continue;
        // Both pictures show the same then: one of them is enough, in turn.
        if (calm) {
            bool first = t < 0.5;
            float2 q = s.uv + (first ? -v * t : v * (1 - t)) * Size.zw;
            float4 c = first ? T0.SampleLevel(Soft, q, 0) : T1.SampleLevel(Soft, q, 0);
            float clear_ = (1 - saturate(c.a * 1.1)) * (all(q > 0) && all(q < 1));
            if (clear_ > 0.5) { sum += float4(linear_(c.rgb), 1) * 0.5 * clear_; continue; }
        }
        float4 now = 0;
        [loop] for (int k = calm ? 1 : 0; k < (calm ? 2 : 3); k++) {
            float2 m = may[k];
            if (k == 0 && !two || k == 2 && (length(cam - v) < 1.5 || now.a > 0.6)) continue;
            if (k == 1 && now.a > 1.5) break;
            float ta = 1, tb = 1, is = 1;
            if (!calm) {
                is = alike(T2.SampleLevel(Soft, s.uv + m * (0.5 - t) * Size.zw, 0).xy, m);
                if (is < 0.02 && k != 1) continue;
            }
            float2 qa = s.uv - m * t * Size.zw, qb = s.uv + m * (1 - t) * Size.zw;
            float4 a = T0.SampleLevel(Soft, qa, 0), b = T1.SampleLevel(Soft, qb, 0);
            if (!calm) {
                float3 d = abs(a.rgb - b.rgb);
                float off = max(d.r, max(d.g, d.b));
                // Alike in both pictures: nothing stands in front in either.
                if (off > 0.03) {
                    ta = 0.05 + alike(T2.SampleLevel(Soft, qa, 0).xy, m);
                    tb = 0.05 + alike(T2.SampleLevel(Soft, qb, 0).xy, m);
                }
                is = (is + 0.01) * (0.1 + exp(-off * off * 15.0)) * front[k];
            }
            float wa = (1 - t) * ta * (1 - saturate(a.a * 1.1)) * (all(qa > 0) && all(qa < 1)) + 0.0005;
            float wb = t * tb * (1 - saturate(b.a * 1.1)) * (all(qb > 0) && all(qb < 1)) + 0.0005;
            now += float4((linear_(a.rgb) * wa + linear_(b.rgb) * wb) / (wa + wb), 1) * is * min(wa + wb, 1);
        }
        sum += float4(now.rgb / max(now.a, 1e-6), 1) * (min(now.a, 0.5) + 0.002);
    }
    return float4(lerp(lerp(sum.rgb / max(sum.a, 1e-5), streak, lost), whole_, other), 1) * Part.z;
}

// Blur has no fine detail along the way things went. Where nothing fitted (T1), and so what was made up is torn,
// it is evened out along that way and a little across it. T2 what passes, T3 the newer picture, T4 the camera's.
float4 finish(Spot s) : SV_Target {
    float4 c = T0.Load(int3(s.at.xy, 0));
    float3 all_ = c.rgb / max(c.a, 1e-4);
    if (Part.w > 0.5 && T3.Load(int3(s.at.xy, 0)).a <= 0.7) {
        float3 near_[9], mean = 0;
        [unroll] for (int k = 0; k < 9; k++) { near_[k] = T1.SampleLevel(Soft, s.uv + (int2(k % 3, k / 3) - 1) * 6.0 * Size.zw, 0).xyz; mean += near_[k] / 9; }
        float apart = 0, miss = mean.z;
        [unroll] for (int l = 0; l < 9; l++) apart += length(near_[l].xy - mean.xy) / 9;
        float torn = max(smoothstep(0.015, 0.04, miss), smoothstep(4.0, 14.0, apart * Part.x)) * (1 - smoothstep(14, 32, length(turned(T4.Load(int3(0, 0, 0)).xyz, s.uv))));
        float4 over = T2.SampleLevel(Soft, s.uv, 0);
        float2 v = (over.z > 3 ? over.xy : T1.SampleLevel(Soft, s.uv, 0).xy) * Part.x;
        float fast = length(v);
        if (torn > 0.01 && fast > 6 && over.a < 0.55) {
            float2 along = v * min(0.6, 40 / fast), across = float2(-v.y, v.x) / fast * min(fast * 0.1, 10.0);
            float4 sum = float4(all_, 1) * 0.5;
            [loop] for (int j = -2; j <= 2; j++) [loop] for (int i = -5; i <= 5; i++) {
                float2 q = s.uv + (along * (i / 10.0) + across * (j / 2.0)) * torn * Size.zw;
                float4 o = T0.SampleLevel(Soft, q, 0);
                // Not what lies over the game.
                sum += float4(o.rgb / max(o.a, 1e-4), 1) * (T3.SampleLevel(Soft, q, 0).a < 0.5) * exp(-0.06 * i * i - 0.3 * j * j);
            }
            all_ = sum.rgb / sum.a;
        }
    }
    return float4(sqrt(max(all_, 0)), 1);
}
