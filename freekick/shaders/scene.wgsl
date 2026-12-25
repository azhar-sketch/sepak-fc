// The 3D pass. Colour alpha carries an id the ink pass reads:
// 0 the painting, 1 live grass, 3 goal, 20..31 crowd, 40+ people and the ball.
struct Frame {
    vp: mat4x4<f32>,
    light: vec4<f32>,   // xyz towards the sun
    cam: vec4<f32>,     // xyz eye
    params: vec4<f32>,  // time, crowd excitement, canvas w, canvas h
    region: vec4<f32>,  // shadow map: centre x, centre z, half x, half z
    bake: vec4<f32>,    // near, far; pixels a metre covers at 1 m
    right: vec4<f32>,   // camera axes, scaled by the lens
    up: vec4<f32>,
    fwd: vec4<f32>,
    // The camera of the painting, its axes scaled to the picture.
    homeCam: vec4<f32>,
    homeRight: vec4<f32>,
    homeUp: vec4<f32>,
    homeFwd: vec4<f32>,
};
@group(0) @binding(0) var<uniform> F: Frame;
@group(0) @binding(1) var shadowTex: texture_2d<f32>;
@group(0) @binding(2) var smp: sampler;
@group(0) @binding(3) var skyTex: texture_2d<f32>;
@group(0) @binding(4) var fieldTex: texture_2d<f32>;
@group(0) @binding(5) var badgeTex: texture_2d<f32>;
@group(0) @binding(6) var signTex: texture_2d<f32>;

struct Actor {
    bones: array<mat4x4<f32>, 16>,
    pal: array<vec4<f32>, 14>,  // skin, shirt, trim, shorts, sock, boot, hair, hand, arm, number, light hair, sleeve, inner sleeve, sock band
    info: vec4<f32>,            // id base, shirt number, shirt pattern, face style and a fraction for the laugh
    sway: vec4<f32>,            // cloth offset, blink
};
@group(1) @binding(0) var<uniform> A: Actor;

const SHADE = vec3<f32>(0.58, 0.51, 0.70);
const SUN = vec3<f32>(1.07, 1.03, 0.94);

fn hash(p: vec2<f32>) -> f32 {
    var q = fract(vec3<f32>(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

fn groundShadow(p: vec2<f32>) -> f32 {
    let c = (p - F.region.xy) / F.region.zw;
    let uv = vec2<f32>(c.x * 0.5 + 0.5, c.y * 0.5 + 0.5);
    let s = textureSampleLevel(shadowTex, smp, uv, 0.0).r;
    let edge = step(max(abs(c.x), abs(c.y)), 0.99);
    return smoothstep(0.25, 0.75, s) * edge;
}

// Gusts that travel over the field.
fn gust(p: vec2<f32>) -> f32 {
    let t = F.params.x;
    let a = sin(p.x * 0.55 + p.y * 0.30 - t * 1.25 + sin(p.y * 0.7 + t * 0.4) * 0.9);
    let b = sin(p.x * 0.23 - p.y * 0.62 - t * 0.9 + 1.7);
    return smoothstep(0.35, 1.5, a + b * 0.75);
}

// Two tones, a warm one and a cool one, with a hard step between them.
fn cel(c: vec3<f32>, lit: f32) -> vec3<f32> {
    return mix(c * SHADE, c * SUN, smoothstep(-0.03, 0.05, lit));
}

// ---- The painting ----
struct BOut { @builtin(position) clip: vec4<f32>, @location(0) ndc: vec2<f32> };

@vertex fn vsBack(@builtin(vertex_index) v: u32) -> BOut {
    var t = array<vec2<f32>, 3>(vec2<f32>(-1.0, -1.0), vec2<f32>(3.0, -1.0), vec2<f32>(-1.0, 3.0));
    var o: BOut;
    o.clip = vec4<f32>(t[v], 1.0, 1.0);
    o.ndc = t[v];
    return o;
}

// Where a place in the world was painted. Past an edge the picture is folded
// back rather than smeared.
fn paintingUv(world: vec3<f32>) -> vec2<f32> {
    let d = world - F.homeCam.xyz;
    let z = max(dot(d, F.homeFwd.xyz), 0.5);
    let uv = vec2<f32>(0.5 + dot(d, F.homeRight.xyz) / z, 0.5 - dot(d, F.homeUp.xyz) / z);
    return 1.0 - abs(1.0 - abs(uv));
}

// ---- The grass of a full pitch, seen from the stands ----
const HALF_W: f32 = 23.0;
const LONG: f32 = 72.0;

// A chalk line `d` metres away, never thinner than the picture can show.
fn chalk(d: f32, px: f32) -> f32 {
    let w = max(0.060, px * 0.75);
    return (1.0 - smoothstep(w - px * 0.5, w + px * 0.7, abs(d))) * min(0.060 / w * 1.5, 1.0);
}

fn span(v: f32, half: f32, px: f32) -> f32 { return 1.0 - smoothstep(half, half + px, abs(v)); }

fn lines(p: vec2<f32>, px: f32) -> f32 {
    let z = min(p.y, LONG - p.y);   // from the nearer goal line
    let x = abs(p.x);
    let on = step(-0.06, z) * step(x, HALF_W + 0.06);
    var k = chalk(x - HALF_W, px) * step(-0.06, z);
    k = max(k, chalk(z, px));
    k = max(k, chalk(p.y - LONG * 0.5, px));
    let c = vec2<f32>(p.x, p.y - LONG * 0.5);
    k = max(k, chalk(length(c) - 6.3, px));
    k = max(k, 1.0 - smoothstep(0.13, 0.13 + px, length(c)));
    k = max(k, max(chalk(x - 13.5, px) * step(z, 11.5), chalk(z - 11.5, px) * step(x, 13.5)));
    k = max(k, max(chalk(x - 6.6, px) * step(z, 3.9), chalk(z - 3.9, px) * step(x, 6.6)));
    k = max(k, 1.0 - smoothstep(0.13, 0.13 + px, length(vec2<f32>(x, z - 8.0))));
    k = max(k, chalk(length(vec2<f32>(x, z - 8.0)) - 6.3, px) * step(11.5, z));
    k = max(k, chalk(length(vec2<f32>(x - HALF_W, z)) - 0.9, px));
    return k * on;
}

fn pitch(p: vec2<f32>, reach: f32) -> vec3<f32> {
    let px = reach / F.bake.z;
    // Two sizes of the same strokes, so that the eye finds no repeat.
    let a = textureSampleLevel(fieldTex, smp, p / 12.0, 0.0).rgb;
    let b = textureSampleLevel(fieldTex, smp, vec2<f32>(p.y, -p.x) / 31.0 + 0.37, 0.0).rgb;
    var c = mix(a, a * b * 1.75, 0.55);
    // Mown in bands across, with ragged edges.
    let band = p.y / 6.0 + (a.g - 0.55) * 0.10 + sin(p.x * 1.7) * 0.008;
    let light = smoothstep(-0.10, 0.10, sin(band * 3.14159));
    c *= mix(vec3<f32>(0.80, 0.84, 0.76), vec3<f32>(1.08, 1.05, 0.92), light);
    // Worn in front of the goals.
    let z = min(p.y, LONG - p.y);
    let worn = smoothstep(5.0, 0.5, length(vec2<f32>(p.x * 0.8, z - 0.8))) + smoothstep(1.6, 0.2, length(vec2<f32>(p.x, z - 8.0))) * 0.6;
    c = mix(c, vec3<f32>(0.72, 0.62, 0.36) * (0.6 + 0.7 * a.g), clamp(worn * (0.15 + 0.9 * smoothstep(0.62, 0.40, a.g)), 0.0, 0.7));
    // Clouds pass over it.
    let t = F.params.x;
    let cloud = sin(p.x * 0.085 + p.y * 0.050 + t * 0.10 + sin(p.y * 0.07 + 1.0) * 1.4) + sin(p.y * 0.105 - p.x * 0.045 - t * 0.07) * 0.8;
    c *= mix(vec3<f32>(1.0), vec3<f32>(0.62, 0.74, 0.86), smoothstep(0.75, 1.0, cloud));
    let k = lines(p, px) * (0.70 + 0.45 * smoothstep(0.42, 0.70, a.g));
    c = mix(c, vec3<f32>(0.99, 0.98, 0.91), clamp(k, 0.0, 0.95));
    // Where the last defender stood, when someone was offside. homeCam is free in a match.
    if (F.homeCam.w > 0.5 && F.homeCam.z > 0.01 && abs(p.x) < 23.0) {
        let past = (p.y - F.homeCam.x) * F.homeCam.y;
        let sweep = step(abs(p.x + 23.0), F.homeCam.z * 2.0 * 46.0);
        let tint = smoothstep(6.0, 0.0, past) * step(0.0, past) * 0.40;
        c = mix(c, vec3<f32>(0.95, 0.25, 0.20), tint * sweep * min(F.homeCam.z * 1.4, 1.0));
        let edge = 1.0 - smoothstep(0.055, 0.055 + px * 1.5, abs(past));
        c = mix(c, vec3<f32>(1.0, 0.86, 0.20), edge * sweep);
    }
    // Off the grass: a path of warm stone.
    let off = max(abs(p.x) - 25.2, max(-p.y - 2.9, p.y - LONG - 2.9)) + (a.g - 0.55) * 0.12;
    let stone = vec3<f32>(0.80, 0.68, 0.55) * (0.82 + 0.35 * b.g);
    c = mix(c, stone, smoothstep(0.0, 0.05, off));
    // Outside the walls: paving, streets and lawns, paler the further they are.
    let far = max(abs(p.x) - 32.0, abs(p.y - 36.0) - 46.0);
    if (far > 0.0) {
        let q = abs(vec2<f32>(p.x, p.y - 36.0));
        let out = max(q.x - 66.0, q.y - 64.0) / 24.0;
        let lane = abs(fract(out) - 0.5) * 24.0;
        var town = mix(vec3<f32>(0.50, 0.66, 0.36), vec3<f32>(0.44, 0.45, 0.52), smoothstep(6.6, 6.2, lane) * step(out, 4.0));
        let way = min(q.x, 400.0);
        town = mix(town, vec3<f32>(0.44, 0.45, 0.52), smoothstep(5.4, 5.0, way));
        town = mix(town, vec3<f32>(0.70, 0.67, 0.66), smoothstep(6.0, 5.0, max(q.x - 60.0, q.y - 60.0)));
        town = mix(town, vec3<f32>(0.95, 0.94, 0.88), step(way, 0.12) * step(fract(p.y / 5.0), 0.5) * step(64.0, q.y));
        c = mix(c, town * (0.85 + 0.28 * b.g), smoothstep(0.0, 0.5, far));
    }
    return c;
}

fn skyAt(ray: vec3<f32>, high: f32) -> vec3<f32> {
    let turn = atan2(ray.x, -ray.z);
    return textureSampleLevel(skyTex, smp, vec2<f32>(1.0 - abs(1.0 - abs(0.5 + turn * 0.3183)), clamp(0.92 - high * 1.15, 0.02, 0.98)), 0.0).rgb;
}

fn matchBack(ray: vec3<f32>) -> vec4<f32> {
    if (ray.y > -0.0001) {
        // The sky, wrapped round.
        return vec4<f32>(skyAt(ray, ray.y / length(ray.xz)), 0.0);
    }
    let reach = -F.cam.y / ray.y;
    let spot = F.cam.xz + ray.xz * reach;
    var c = pitch(spot, reach);
    c *= mix(vec3<f32>(1.0), vec3<f32>(0.34, 0.50, 0.60), groundShadow(spot + vec2<f32>(sin(spot.y * 19.0 + spot.x * 31.0) * 0.035, 0.0)));
    c = mix(c, skyAt(ray, 0.0), smoothstep(130.0, 330.0, length(spot - vec2<f32>(0.0, 36.0))));
    return vec4<f32>(c, 0.0);
}

@fragment fn fsBack(i: BOut) -> @location(0) vec4<f32> {
    let t = F.params.x;
    if (F.light.w > 0.5) { return matchBack(F.fwd.xyz + F.right.xyz * i.ndc.x + F.up.xyz * i.ndc.y); }
    // The painting lies on the grass and stands up where the town begins, so
    // that it holds when the camera moves.
    let ray = F.fwd.xyz + F.right.xyz * i.ndc.x + F.up.xyz * i.ndc.y;
    let reach = -F.cam.y / min(ray.y, -0.0001);
    let spot = F.cam.xz + ray.xz * reach;
    let onGrass = ray.y < 0.0 && spot.y > -10.4;
    let wall = F.cam.xyz + ray * ((-10.4 - F.cam.z) / min(ray.z, -0.0001));
    let uv = paintingUv(select(wall, vec3<f32>(spot.x, 0.0, spot.y), onGrass));
    var f = textureSampleLevel(fieldTex, smp, uv, 0.0);
    // Clouds drift.
    let sky = textureSampleLevel(skyTex, smp, vec2<f32>(uv.x * 0.95 + 0.025 + 0.024 * sin(t * 0.035), uv.y * 2.0), 0.0).rgb;
    if (!onGrass) {
        // Only leaves move: they are the green parts of the town.
        let leafy = clamp((f.g - max(f.r * 0.98, f.b * 1.12)) * 9.0, 0.0, 1.0);
        if (leafy > 0.0) {
            let w = vec2<f32>(sin(t * 1.9 + uv.x * 70.0 + uv.y * 31.0) + 0.5 * sin(t * 3.7 + uv.x * 160.0),
                              0.6 * sin(t * 2.3 + uv.x * 47.0 + uv.y * 90.0));
            f = textureSampleLevel(fieldTex, smp, uv + w * 0.00085 * leafy, 0.0);
        }
        return vec4<f32>(f.rgb + sky * (1.0 - f.a), 0.0);
    }
    let g = gust(spot);
    let near = clamp(10.0 / reach, 0.1, 1.0);
    let sway = vec2<f32>(sin(t * 2.6 + spot.x * 3.1 + spot.y * 1.7) * (0.35 + g), 0.0) * 0.0011 * near;
    var c = textureSampleLevel(fieldTex, smp, uv + sway, 0.0).rgb;
    c *= 1.0 + g * 0.13;
    let s = groundShadow(spot + vec2<f32>(sin(spot.y * 19.0 + spot.x * 31.0) * 0.045, 0.0));
    // Where the painting is already in the shade a shadow adds little.
    let bright = smoothstep(0.20, 0.50, c.g);
    c *= mix(vec3<f32>(1.0), mix(vec3<f32>(0.72, 0.78, 0.86), vec3<f32>(0.30, 0.50, 0.62), bright), s);
    return vec4<f32>(c, 0.0);
}

// ---- Live grass: single blades that take their colour from the painting ----
struct TOut { @builtin(position) clip: vec4<f32>, @location(0) col: vec3<f32> };

@vertex fn vsTuft(@builtin(vertex_index) v: u32, @location(0) at: vec4<f32>) -> TOut {
    // Two quads and a tip.
    var up = array<f32, 9>(0.0, 0.0, 0.5, 0.0, 0.5, 0.5, 0.5, 0.5, 1.0);
    var side = array<f32, 9>(-1.0, 1.0, -0.8, 1.0, 0.8, -0.8, -0.8, 0.8, 0.0);
    let t = F.params.x;
    let h = up[v];
    let seed = at.w;
    let base = vec3<f32>(at.x, 0.0, at.y);
    let g = gust(at.xy);
    let lean = (fract(seed * 7.13) - 0.42) * 0.75 + g * 0.55 + sin(t * (2.0 + fract(seed * 3.3)) + seed * 40.0) * (0.10 + g * 0.16);
    let depth = dot(base - F.cam.xyz, F.fwd.xyz);
    let wide = max(at.z * 0.075, 0.9 * depth / F.bake.z);
    var p = base + vec3<f32>(side[v] * wide * (1.0 - h * 0.35), h * at.z, 0.0);
    p.x += lean * at.z * h * h;
    p.y -= abs(lean) * at.z * h * h * 0.25;
    let tone = textureSampleLevel(fieldTex, smp, paintingUv(base), 0.0).rgb;
    let s = groundShadow(at.xy);
    var o: TOut;
    o.clip = F.vp * vec4<f32>(p, 1.0);
    let lift = mix(0.90, 1.0 + 0.42 * fract(seed * 5.7) + g * 0.12, h);
    let bright = smoothstep(0.20, 0.50, tone.g);
    o.col = tone * lift * mix(vec3<f32>(1.0), mix(vec3<f32>(0.75, 0.80, 0.88), vec3<f32>(0.34, 0.53, 0.64), bright), s);
    return o;
}

@fragment fn fsTuft(i: TOut) -> @location(0) vec4<f32> { return vec4<f32>(i.col, 1.0 / 255.0); }

// ---- The goal ----
struct SOut {
    @builtin(position) clip: vec4<f32>,
    @location(0) world: vec3<f32>,
    @location(1) n: vec3<f32>,
    @location(2) col: vec4<f32>,
    @location(3) mat: vec4<f32>, // kind, id, variant, and one more
};

@vertex fn vsSet(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                 @location(2) col: vec4<f32>, @location(3) data: vec4<u32>) -> SOut {
    var o: SOut;
    var at = pos;
    if (data.x == 13u && data.w > 0u) {   // cloth in the wind
        let loose = f32(data.w) / 255.0;
        at += vec3<f32>(sin(F.params.x * 5.2 + pos.z * 1.9 + loose * 4.0), 0.5 * sin(F.params.x * 4.1 + pos.x * 2.3 + loose * 5.0), sin(F.params.x * 6.0 + pos.x * 1.7 + loose * 4.6)) * 0.13 * loose;
    }
    o.clip = F.vp * vec4<f32>(at, 1.0);
    o.world = at;
    o.n = nrm;
    o.col = col;
    o.mat = vec4<f32>(data);
    return o;
}

// Shapes on the boards round the pitch: no words, no brands.
fn board(p: vec3<f32>, c: vec3<f32>, which: i32, ends: bool) -> vec3<f32> {
    let u = select(p.z, p.x, ends);
    let v = p.y / 0.92;
    let other = select(vec3<f32>(1.0, 0.97, 0.88), vec3<f32>(0.12, 0.16, 0.32), dot(c, vec3<f32>(0.33)) > 0.55);
    let cell = fract(u / 0.92) - 0.5;
    var on = false;
    if (which == 0) { on = abs(fract(u * 0.75 + v * 0.6) - 0.5) < 0.13; }
    else if (which == 1) { on = length(vec2<f32>(cell, v - 0.5)) < 0.28; }
    else if (which == 2) { on = abs(v - 0.5 - 0.16 * sin(u * 4.2)) < 0.13; }
    else if (which == 3) { on = abs(cell) + abs(v - 0.5) < 0.34; }
    else { on = v < 0.24 || (abs(cell) < 0.13 && v < 0.62); }
    return select(c, other, on);
}

const BADGES: f32 = 6.0;
const SIGNS: f32 = 34.0;

// How far along a stand something is: 0 across the pitch, 1 along it, 2 round
// a corner.
fn along(p: vec3<f32>, way: i32) -> f32 {
    if (way == 0) { return p.x; }
    if (way == 1) { return p.z; }
    let c = vec2<f32>(sign(p.x) * 21.7, select(0.4, 71.6, p.z > 36.0));
    let d = p.xz - c;
    return atan2(d.x, d.y) * length(d);
}

// A line of width `w` every whole number, faded where it gets too fine to see.
fn seam(v: f32, w: f32, px: f32) -> f32 {
    let f = abs(fract(v + 0.5) - 0.5);
    return (1.0 - smoothstep(w, w + px, f)) * (1.0 - smoothstep(0.25, 0.8, px));
}

fn averaged(tex: texture_2d<f32>, uv: vec2<f32>, wide: vec2<f32>) -> vec4<f32> {
    var sum = vec4<f32>(0.0);
    for (var k = 0; k < 9; k++) {
        sum += textureSampleLevel(tex, smp, uv + (vec2<f32>(f32(k % 3), f32(k / 3)) - 1.0) * 0.33 * wide, 0.0);
    }
    return sum / 9.0;
}

// The face of the clock over the end that is named after it.
fn clock(q: vec2<f32>) -> vec3<f32> {
    let r = length(q);
    let a = atan2(q.x, q.y) / 6.2831853;
    var c = vec3<f32>(0.99, 0.98, 0.94);
    if (r > 0.88) { return vec3<f32>(0.75, 0.10, 0.14); }
    if (r > 0.68 && abs(fract(a * 12.0 + 0.5) - 0.5) < 0.09) { c = vec3<f32>(0.10, 0.09, 0.15); }
    let t = F.params.x / 60.0 + 0.62;
    let m = vec2<f32>(sin(t * 6.2831853), cos(t * 6.2831853));
    let h = vec2<f32>(sin(1.35), cos(1.35));
    if (dot(q, m) > -0.1 && dot(q, m) < 0.70 && abs(dot(q, vec2<f32>(-m.y, m.x))) < 0.035) { c = vec3<f32>(0.10, 0.09, 0.15); }
    if (dot(q, h) > -0.1 && dot(q, h) < 0.44 && abs(dot(q, vec2<f32>(-h.y, h.x))) < 0.055) { c = vec3<f32>(0.10, 0.09, 0.15); }
    return c;
}

@fragment fn fsSet(i: SOut) -> @location(0) vec4<f32> {
    let fine = fwidth(i.col.rg);
    var n = normalize(i.n);
    let kind = i32(i.mat.x + 0.5);
    let id = i.mat.y / 255.0;
    if (kind == 0) {
        let lit = dot(n, F.light.xyz);
        return vec4<f32>(mix(i.col.rgb * vec3<f32>(0.66, 0.70, 0.84), i.col.rgb, smoothstep(-0.05, 0.10, lit)), id);
    }
    // Things of the stadium are seen from both sides.
    let look = F.cam.xyz - i.world;
    n = select(n, -n, dot(n, look) < 0.0);
    let away = length(look);
    let px = away / F.bake.z;
    let sun = smoothstep(-0.05, 0.10, dot(n, F.light.xyz));
    let way = i32(i.mat.z + 0.5);
    let more = i32(i.mat.w + 0.5);
    let p = i.world;
    var c = i.col.rgb;
    var lift = 0.0;     // how little the shade does to it
    if (kind == 2) {
        c = board(p, c, way, abs(n.z) > abs(n.x));
        lift = 0.8;
    } else if (kind == 3) {
        // Hangings on the back wall.
        let u = fract((p.x + p.z) / 5.0);
        if (abs(u - 0.5) < 0.16 && p.y > 6.6 + abs(u - 0.5) * 3.0) { c = mix(vec3<f32>(0.94, 0.35, 0.23), vec3<f32>(0.12, 0.60, 0.58), step(0.5, fract((p.x + p.z) / 10.0))); }
    } else if (kind == 4) {
        // Seats: a row of shells on concrete.
        let u = along(p, way) / 0.585;
        if (n.y > 0.5) {
            c = mix(vec3<f32>(0.62, 0.60, 0.60), c, 0.55);
        } else {
            let own = hash(vec2<f32>(floor(u), floor(p.y * 3.0)));
            c = mix(c * (0.90 + 0.18 * own), c * 0.55, seam(u, 0.09, px / 0.585));
        }
        if (more == 1) { c *= vec3<f32>(0.80, 0.82, 0.92); }
    } else if (kind == 5) {
        // Sheets of a roof; seen from below it is dark, with beams.
        let u = along(p, way);
        if (F.cam.y > p.y) {
            c = mix(c, c * 0.80, seam(u / 2.4, 0.03, px / 2.4));
            c *= 0.97 + 0.06 * hash(vec2<f32>(floor(u / 2.4), 3.0));
            lift = 0.35;
        } else {
            c = mix(c * vec3<f32>(0.46, 0.50, 0.62), c * vec3<f32>(0.26, 0.28, 0.40), seam(u / 4.8, 0.07, px / 4.8));
            return vec4<f32>(c, id);
        }
    } else if (kind == 6) {
        // Panes: they hold the sky, or the light of the boxes behind them.
        let u = along(p, way) / select(2.6, 1.7, more == 1);
        let v = p.y / select(2.2, 3.1, more == 1);
        let own = hash(vec2<f32>(floor(u + 0.5), floor(v + 0.5) + 7.0));
        let frame = max(seam(u, 0.045, px / 2.0), seam(v, 0.050, px / 2.0));
        if (more == 1) {
            c = mix(vec3<f32>(0.18, 0.22, 0.34), vec3<f32>(1.0, 0.86, 0.58), step(0.45, own) * 0.85);
        } else {
            let slope = clamp(0.35 + 0.4 * n.x + 0.02 * p.y + own * 0.18, 0.0, 1.0);
            c = mix(vec3<f32>(0.25, 0.38, 0.56), vec3<f32>(0.66, 0.84, 0.94), floor(slope * 4.0 + 0.5) / 4.0) * mix(vec3<f32>(1.0), i.col.rgb * 1.4, 0.35);
        }
        c = mix(c, vec3<f32>(0.90, 0.92, 0.94), frame * 0.75);
        lift = 0.65;
    } else if (kind == 7) {
        // Brick, with piers and a band of windows.
        let u = along(p, way);
        let row = p.y / 0.42;
        let brick = max(seam(row, 0.10, px / 0.42), seam(u / 1.0 + floor(row) * 0.5, 0.04, px));
        c *= 0.94 + 0.10 * hash(vec2<f32>(floor(u + floor(row) * 0.5), floor(row)));
        c = mix(c, c * 1.22, brick * 0.7);
        let bay = fract(u / 6.0) - 0.5;
        if (abs(bay) > 0.42) { c = i.col.rgb * 0.78; }
        else if (p.y > 3.6 && fract((p.y - 3.6) / 4.4) < 0.42) {
            let pane = max(seam(bay * 5.0, 0.06, px), seam((p.y - 3.6) / 0.92, 0.05, px));
            c = mix(vec3<f32>(0.32, 0.45, 0.62), vec3<f32>(0.93, 0.92, 0.88), pane);
        }
    } else if (kind == 8 || kind == 9) {
        // Letters and badges, cut out.
        let uv = i.col.rg;
        if (kind == 8) {
            let wide = vec2<f32>(fine.x, fine.y / SIGNS);
            let a = averaged(signTex, vec2<f32>(uv.x, (f32(way) + clamp(uv.y, 0.02, 0.98)) / SIGNS), wide).r;
            if (a < 0.42) { discard; }
            var inks = array<vec3<f32>, 5>(vec3<f32>(1.0, 0.99, 0.95), vec3<f32>(1.0, 0.80, 0.25), vec3<f32>(0.85, 0.10, 0.16), vec3<f32>(0.12, 0.28, 0.75), vec3<f32>(0.10, 0.14, 0.32));
            c = inks[more];
        } else {
            let a = averaged(badgeTex, vec2<f32>((clamp(uv.x, 0.01, 0.99) + f32(way)) / BADGES, clamp(uv.y, 0.01, 0.99)), vec2<f32>(fine.x / BADGES, fine.y));
            if (a.a < 0.5) { discard; }
            c = a.rgb / a.a;
        }
        lift = 0.75;
    } else if (kind == 10) {
        // A house: windows with pale frames.
        let u = along(p, way) / 2.1;
        let v = (p.y - 0.4) / 2.7;
        let q = abs(vec2<f32>(fract(u), fract(v)) - 0.5);
        if (q.x < 0.27 && q.y < 0.30) {
            c = mix(vec3<f32>(0.96, 0.95, 0.90), vec3<f32>(0.36, 0.48, 0.64), step(q.x, 0.21) * step(q.y, 0.25));
        }
    } else if (kind == 11) {
        // Floors: 0 slabs, 1 carpet, 2 flat colour.
        let g = hash(floor(p.xz / 1.2));
        if (way == 0) {
            c *= 0.95 + 0.07 * g;
            c = mix(c, c * 0.80, max(seam(p.x / 1.2, 0.012, px / 1.2), seam(p.z / 1.2, 0.012, px / 1.2)));
            let shine = fract((p.x * 0.8 + p.z * 0.35 - F.cam.x) / 3.0);
            c = mix(c, c * 1.06 + 0.03, step(0.62, shine));
        } else if (way == 1) {
            c *= 0.94 + 0.10 * hash(floor(p.xz * 26.0));
        }
        c *= mix(vec3<f32>(1.0), vec3<f32>(0.52, 0.50, 0.68), groundShadow(p.xz));
        return vec4<f32>(c, id);
    } else if (kind == 13) {
        return vec4<f32>(c * (0.80 + 0.30 * smoothstep(-0.4, 0.4, sin(p.x * 3.0 + p.z * 3.0 + F.params.x * 5.0))), id);
    } else if (kind == 14) {
        let q = vec2<f32>(i.col.r * 2.0 - 1.0, 1.0 - i.col.g * 2.0);
        if (length(q) > 1.0) { discard; }
        return vec4<f32>(clock(q), id);
    } else if (kind == 15) {
        // Fins, one over the other, with light between them.
        let v = p.y / 1.1;
        c = mix(c, vec3<f32>(0.36, 0.50, 0.66), seam(v, 0.16, px / 1.1) * step(3.4, p.y));
        c = mix(c, c * 0.75, seam(along(p, way) / 5.2, 0.025, px / 5.2));
        lift = 0.3;
    } else if (kind == 16) {
        let u = along(p, way);
        if (more == 2) { return vec4<f32>(c, id); } // one pane
        return vec4<f32>(c * (1.0 - 0.35 * seam(u / 1.4, 0.12, px / 1.4)), id);
    } else if (kind == 17) {
        c = mix(c, c * 0.72, seam(p.y / 0.25, 0.14, px / 0.25));
        if (more == 1) { c *= vec3<f32>(0.80, 0.82, 0.92); }
        lift = 0.5;
    }
    return vec4<f32>(mix(c * vec3<f32>(0.62, 0.64, 0.80), c, max(sun, lift)), id);
}

// ---- People ----
struct AOut {
    @builtin(position) clip: vec4<f32>,
    @location(0) world: vec3<f32>,
    @location(1) n: vec3<f32>,
    @location(2) rest: vec3<f32>,
    @location(3) restN: vec3<f32>,
    @location(4) @interpolate(flat) mat: vec2<f32>, // slot, id
    @location(5) uv: vec2<f32>,  // of a picture on a thing
};

@vertex fn vsActor(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                   @location(2) skin: vec4<u32>, @location(3) data: vec4<u32>) -> AOut {
    let w = f32(skin.z) / 255.0;
    let p = vec4<f32>(pos, 1.0);
    let b0 = A.bones[skin.x];
    let b1 = A.bones[skin.y];
    var world = (b0 * p).xyz * w + (b1 * p).xyz * (1.0 - w);
    let n = (b0 * vec4<f32>(nrm, 0.0)).xyz * w + (b1 * vec4<f32>(nrm, 0.0)).xyz * (1.0 - w);
    let loose = f32(skin.w) / 255.0;
    // Loose cloth trails, and a gust gets under it.
    world += A.sway.xyz * loose;
    world += vec3<f32>(sin(F.params.x * 5.0 + pos.y * 14.0 + pos.z * 9.0) * 0.006 + 0.004, 0.0, 0.0) * loose;
    var o: AOut;
    o.clip = F.vp * vec4<f32>(world, 1.0);
    o.world = world;
    o.n = n;
    o.rest = pos;
    o.restN = nrm;
    o.mat = vec2<f32>(f32(data.x), A.info.x + f32(data.y));
    o.uv = vec2<f32>(data.zw) / 255.0;
    return o;
}

fn segment(p: vec2<f32>, a: vec2<f32>, b: vec2<f32>) -> vec2<f32> {
    let ab = b - a;
    let t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
    return vec2<f32>(length(p - a - ab * t), t);
}

// A pen stroke that thins out along its way.
fn stroke(p: vec2<f32>, a: vec2<f32>, b: vec2<f32>, w: f32) -> f32 {
    let s = segment(p, a, b);
    return step(s.x, w * (1.0 - s.y * 0.85));
}

// "10", drawn with a broad brush.
fn ten(p: vec2<f32>, grow: f32) -> f32 {
    let one = min(segment(p, vec2<f32>(-0.052, 0.070), vec2<f32>(-0.058, -0.072)).x,
                  segment(p, vec2<f32>(-0.052, 0.070), vec2<f32>(-0.080, 0.046)).x);
    let q = (p - vec2<f32>(0.036, 0.0)) / vec2<f32>(0.040, 0.066);
    let zero = abs(length(q) - 1.0) * 0.046;
    return step(min(one, zero), 0.0145 + grow);
}

fn bar(p: vec2<f32>, a: vec2<f32>, b: vec2<f32>) -> f32 { return segment(p, a, b).x; }

// One digit in broad strokes, 0.05 to either side and 0.07 up and down.
fn digit(p: vec2<f32>, n: i32) -> f32 {
    let l = -0.034;
    let r = 0.034;
    let t = 0.066;
    var d = 9.0;
    // The seven strokes of a clock's digits, a little softened.
    var on = array<i32, 10>(119, 36, 93, 109, 46, 107, 123, 37, 127, 111);
    let m = on[n];
    if (n == 1) { return min(bar(p, vec2<f32>(0.004, t), vec2<f32>(0.004, -t)), bar(p, vec2<f32>(0.004, t), vec2<f32>(-0.022, 0.044))); }
    if (n == 7) { return min(bar(p, vec2<f32>(l, t), vec2<f32>(r, t)), bar(p, vec2<f32>(r, t), vec2<f32>(-0.012, -t))); }
    if (n == 4) { return min(min(bar(p, vec2<f32>(0.010, t), vec2<f32>(l, -0.022)), bar(p, vec2<f32>(l, -0.022), vec2<f32>(r + 0.006, -0.022))), bar(p, vec2<f32>(0.016, 0.020), vec2<f32>(0.016, -t))); }
    if ((m & 1) != 0) { d = min(d, bar(p, vec2<f32>(l + 0.008, t), vec2<f32>(r - 0.008, t))); }
    if ((m & 2) != 0) { d = min(d, bar(p, vec2<f32>(l, t - 0.010), vec2<f32>(l, 0.008))); }
    if ((m & 4) != 0) { d = min(d, bar(p, vec2<f32>(r, t - 0.010), vec2<f32>(r, 0.008))); }
    if ((m & 8) != 0) { d = min(d, bar(p, vec2<f32>(l + 0.008, 0.0), vec2<f32>(r - 0.008, 0.0))); }
    if ((m & 16) != 0) { d = min(d, bar(p, vec2<f32>(l, -0.008), vec2<f32>(l, 0.010 - t))); }
    if ((m & 32) != 0) { d = min(d, bar(p, vec2<f32>(r, -0.008), vec2<f32>(r, 0.010 - t))); }
    if ((m & 64) != 0) { d = min(d, bar(p, vec2<f32>(l + 0.008, -t), vec2<f32>(r - 0.008, -t))); }
    return d;
}

fn numberAt(p: vec2<f32>, n: i32, grow: f32) -> f32 {
    if (n == 10) { return ten(p, grow); }
    var d = 9.0;
    if (n < 10) { d = digit(p, n); }
    else { d = min(digit(p + vec2<f32>(0.050, 0.0), n / 10), digit(p - vec2<f32>(0.050, 0.0), n % 10)); }
    return step(d, 0.0145 + grow);
}

// Inside a shield one unit wide to either side.
fn shield(q: vec2<f32>) -> bool {
    let low = clamp((-0.10 - q.y) / 1.10, 0.0, 1.0);
    return q.y < 0.92 + 0.10 * abs(q.x) && q.y > -1.20 && abs(q.x) < 0.88 * sqrt(1.0 - low * low);
}

// The badge of a club, from a strip of six, averaged over what a pixel covers.
fn badge(q: vec2<f32>, which: i32, size: f32) -> vec4<f32> {
    var sum = vec4<f32>(0.0);
    for (var k = 0; k < 16; k++) {
        let o = (vec2<f32>(f32(k % 4), f32(k / 4)) - 1.5) * 0.25 * size;
        let u = clamp(vec2<f32>(q.x + o.x, -q.y - o.y) * 0.5 + 0.5, vec2<f32>(0.01), vec2<f32>(0.99));
        sum += textureSampleLevel(badgeTex, smp, vec2<f32>((u.x + f32(which)) / 6.0, u.y), 0.0);
    }
    return sum / 16.0;
}

fn shirt(i: AOut) -> vec3<f32> {
    let base = A.pal[1].rgb;
    let trim = A.pal[2].rgb;
    let p = i.rest;
    var c = base;
    let kind = i32(A.info.z + 0.5);
    let part = i32(i.mat.y - A.info.x + 0.5);
    if (part > 1) {         // sleeves
        c = A.pal[11].rgb;
        if (kind == 11 && abs(p.z) < 0.014) { return trim; }
        if (kind > 1) { return c; }
    }
    if (kind >= 9) {
        let ax = abs(p.x);
        let front = i.restN.z > -0.15 && p.z > -0.02;
        if (kind == 9 && front) {        // a suit: lapels, a shirt and a tie
            let v = (p.y - 1.08) * 0.36;
            if (p.y > 1.08 && ax < v) {
                c = vec3<f32>(0.97, 0.96, 0.93);
                if (ax < 0.013 + (1.40 - p.y) * 0.030 || (p.y > 1.375 && ax < 0.022)) { c = trim; }
            } else if (p.y > 1.08 && ax < v + 0.042 && ax < 0.115) { c = base * 0.72; }
            else if (ax < 0.004 && p.y < 1.08) { c = base * 0.55; }
            else if (abs(p.x) < 0.012 && (abs(p.y - 1.03) < 0.010 || abs(p.y - 0.95) < 0.010)) { c = base * 0.45; }
            else if (p.y > 1.225 && p.y < 1.245 && p.x > 0.075 && p.x < 0.135) { c = vec3<f32>(0.97, 0.96, 0.93); }
        }
        if (kind == 10) {                // a vest that is seen from afar
            if (abs(p.y - 1.00) < 0.028 || abs(p.y - 0.90) < 0.028 || (abs(ax - 0.10) < 0.022 && p.y > 1.0)) { c = vec3<f32>(0.88, 0.90, 0.92); }
            if (front && ax < 0.005) { c = base * 0.6; }
            if (p.y > 1.37) { c = trim; }
        }
        if (kind == 11 && front) {       // a training top
            if (ax < 0.006) { c = trim; }
            if (p.y > 1.255 - ax * 0.55 && p.y < 1.285 - ax * 0.55) { c = trim; }
        }
        if (kind == 11 && !front && abs(p.y - 1.20) < 0.018) { c = trim; }
        if (kind == 11 && front) {
            let q = (p.xy - vec2<f32>(0.080, 1.185)) / 0.042;
            if (max(abs(q.x), abs(q.y)) < 1.0) {
                let b = badge(q, i32(A.info.y + 0.5), length(F.cam.xyz - i.world) / F.bake.z / 0.042);
                c = c * (1.0 - b.a) + b.rgb;
            }
        }
        return c;
    }
    if (kind == 1) {        // a sash that falls from the shoulder
        let d = p.y - 1.13 + p.x * 0.85 * sign(p.z + 0.0001) + sin(p.x * 30.0) * 0.004;
        if (abs(d) < 0.052) { c = trim; }
        if (abs(d + 0.078) < 0.010) { c = trim; }
    } else if (kind == 2) { // one hoop round the chest
        if (abs(p.y - 1.185 + sin(p.x * 26.0) * 0.003) < 0.034) { c = trim; }
        if (abs(p.y - 1.132) < 0.008) { c = trim; }
    } else if (kind == 3) { // keeper: dark yoke with a notch
        if (p.y > 1.235 - abs(p.x) * 0.35) { c = trim; }
    } else if (kind == 4) { // fine stripes, tone on tone, and a white seam at the side
        if (fract(p.x / 0.046 + 0.5) < 0.24) { c = base * 0.80; }
        if (abs(p.z + 0.012) < 0.009 && p.y < 1.21) { c = trim; }
    } else if (kind == 5) { // pale chevrons that fade out to the waist
        let v = fract((p.y + abs(p.x) * 0.62) * 11.0);
        if (v < 0.44 * smoothstep(0.92, 1.24, p.y)) { c = mix(base, vec3<f32>(1.0), 0.30); }
        if (abs(p.z + 0.012) < 0.007 && p.y < 1.21) { c = trim; }
    } else if (kind == 6) { // rippling darker lines, and a cream seam
        let v = fract((p.y + sin(p.x * 52.0) * 0.007) * 19.0);
        if (v < 0.30) { c = base * 0.80; }
        if (abs(p.z + 0.012) < 0.007 && p.y < 1.21) { c = trim; }
    } else if (kind == 7) { // black down the sides, and slanting shards at the hem
        let v = fract((p.y * 0.7 + p.x * sign(p.z + 0.0001)) * 13.0);
        if (v < 0.55 * smoothstep(1.12, 0.80, p.y)) { c = base * 0.70; }
        if (abs(p.z) < 0.058 - (p.y - 0.80) * 0.075) { c = trim; }
    } else if (kind == 8) { // broad stripes, barely darker, and a white side
        if (fract(p.x / 0.090 + 0.25) < 0.5) { c = base * 0.88; }
        if (abs(p.z) < 0.030 - (p.y - 0.80) * 0.030) { c = trim; }
    }
    if (i.restN.z > 0.1 && p.z > 0.0) {
        // On the heart.
        let d = p.xy - vec2<f32>(0.080, 1.250);
        let q = d / 0.047;
        if (kind == 2 || kind == 3) {
            let r = d / 0.031;
            if (shield(r / 1.20)) { c = base * 0.42; }
            if (shield(r)) { c = select(vec3<f32>(1.0, 0.98, 0.92), base, length(r) < 0.42 && length(r) > 0.20); }
        } else if (max(abs(q.x), abs(q.y)) < 1.0) {
            let b = badge(q, max(kind - 3, 0), length(F.cam.xyz - i.world) / F.bake.z / 0.047);
            c = c * (1.0 - b.a) + b.rgb;
        }
    }
    if (A.info.y > 0.5 && i.restN.z < -0.1) {
        let q = vec2<f32>(-p.x, p.y - 1.13);
        let n = i32(A.info.y + 0.5);
        if (numberAt(q, n, 0.007) > 0.5) { c = base * 0.42; }
        if (numberAt(q, n, 0.0) > 0.5) { c = A.pal[9].rgb; }
    }
    return c;
}

// Pen lines where the cloth pulls: from the armpits and round the waist.
fn creases(p: vec3<f32>, back: f32) -> f32 {
    let q = vec2<f32>(p.x * back, p.y);
    var k = 0.0;
    k = max(k, stroke(q, vec2<f32>(0.165, 1.225), vec2<f32>(0.085, 1.150), 0.0058));
    k = max(k, stroke(q, vec2<f32>(-0.165, 1.215), vec2<f32>(-0.105, 1.165), 0.0055));
    k = max(k, stroke(q, vec2<f32>(-0.180, 1.010), vec2<f32>(-0.050, 0.955), 0.0060));
    k = max(k, stroke(q, vec2<f32>(0.185, 0.960), vec2<f32>(0.075, 0.930), 0.0058));
    k = max(k, stroke(q, vec2<f32>(0.190, 0.900), vec2<f32>(0.040, 0.865), 0.0055));
    k = max(k, stroke(q, vec2<f32>(-0.070, 0.800), vec2<f32>(-0.095, 0.890), 0.0055));
    return k;
}

fn unpack(c: f32) -> vec3<f32> {
    let n = u32(c + 0.5);
    return vec3<f32>(f32((n >> 16u) & 255u), f32((n >> 8u) & 255u), f32(n & 255u)) / 255.0;
}

// Styles 0 to 3 are for anybody. 4 is a face of his own, from roster.as, in the
// fourth numbers of the palette: beard, its strength and colour, brows and
// their slant, eyes, iris, their tilt, mouth, lips, brow colour, eyes apart,
// smile, and marks as bits: lids 2, years 2, freckles, slit, mole, hairline 3, fade 2.
fn face(i: AOut, skin: vec3<f32>) -> vec3<f32> {
    let p = (i.rest - vec3<f32>(0.0, 1.565, 0.0)) / vec3<f32>(0.122, 0.155, 0.132);
    if (p.z < 0.12) { return skin; }
    let f = i32(A.info.w + 0.005);
    let own = f == 4;
    let glad = clamp(fract(A.info.w + 0.005) * 2.05, 0.0, 1.0);
    let hair = A.pal[6].rgb;
    let ink = vec3<f32>(0.13, 0.08, 0.11);
    let ax = abs(p.x);
    var c = skin;
    var wide = 1.0;      // of the mouth
    var lips = 0.0;
    var iris = vec3<f32>(0.20, 0.11, 0.09);
    var open = 1.0;
    var tilt = 0.0;
    var thick = 1.0;
    var slant = 0.0;
    var browInk = hair * 0.55;
    var at = 0.40;
    var marks = 0u;
    if (own) {
        marks = u32(A.pal[13].w + 0.5);
        wide = A.pal[8].w;
        lips = A.pal[9].w;
        iris = unpack(A.pal[6].w);
        open = A.pal[5].w;
        tilt = A.pal[7].w;
        thick = A.pal[3].w;
        slant = A.pal[4].w;
        if (A.pal[10].w > 0.5) { browInk = unpack(A.pal[10].w) * 0.72; }
        at += A.pal[11].w;
        let kind = i32(A.pal[0].w + 0.5);
        let grow = (hash(floor(p.xy * 26.0)) - 0.5) * 0.05;
        // How far into the beard: along the jaw, on the lip, round the mouth.
        let lipAt = min(0.052 - abs(p.y + 0.475 + ax * ax * 0.9) - ax * 0.05, (0.23 - ax) * 0.5);
        let bare = 1.0 - length(vec2<f32>(ax / (0.21 * wide), (p.y + 0.605) / 0.085));
        let jaw = select(select(-0.56, -0.54, kind == 1), -0.44, kind == 3) + ax * ax * ax * 0.52 - p.y;
        // The parts of a beard.
        let chin = 0.30 - 0.30 * length(vec2<f32>(ax / 0.30, (p.y + 0.70) / 0.25));
        let tuft = min(0.075 - ax - max(-p.y - 0.80, 0.0) * 0.5, min(-0.655 - p.y, p.y + 1.05));
        let sides = min(0.050 - abs(ax - 0.235 - (p.y + 0.6) * 0.10), min(-0.42 - p.y, p.y + 0.90));
        var in = -1.0;
        if ((kind >= 1 && kind <= 3) || kind == 7 || kind == 11 || kind == 12) { in = max(jaw, lipAt); }
        if (kind == 4) { in = max(chin, lipAt); }
        if (kind == 5) { in = lipAt + 0.012; }
        if (kind == 6) { in = min(jaw, -0.72 + ax * ax * 0.95 - p.y); }
        if (kind == 8) { in = max(max(tuft, lipAt), min(-0.80 - p.y + ax * 0.12, 0.34 - ax)); }
        if (kind == 9) { in = max(sides, lipAt + 0.008); }
        if (kind == 10) { in = tuft; }
        if (kind == 13) { in = max(max(lipAt, tuft), min(-0.76 - p.y + ax * ax * 0.5, 0.52 - ax)); }
        if (kind >= 2 && kind != 5 && bare > 0.0) { in = -1.0; }
        if (kind == 12 && lipAt > 0.0) { in = 0.1; }
        in += select(grow, grow * 0.25, kind == 7 || kind == 6 || kind == 8);
        if (kind == 11) { in -= step(0.40, hash(floor(p.xy * 34.0))) * 0.6 * step(0.30, ax); }
        if (in > 0.0) {
            let full = A.pal[1].w * select(1.0, 0.55, kind == 1 || kind == 11);
            let sure = kind == 7 || kind == 12 || kind == 6;
            c = mix(skin, unpack(A.pal[2].w), full * select(0.62, 1.0, in > select(0.07, 0.02, sure) || kind == 4 || kind == 5 || (kind >= 8 && kind != 11)));
        }
        // The hairline, cropped close, and down in front of the ears.
        let line = (marks >> 7u) & 7u;
        if (line > 0u) {
            var top = 0.60;
            var side = 0.74;
            if (line == 1u) { top = 0.575 + smoothstep(0.50, 0.62, ax) * 0.02; }
            if (line == 2u) { top = 0.60 - ax * ax * 0.22; }
            if (line == 3u) { top = 0.62 + smoothstep(0.12, 0.48, ax) * 0.17; side = 0.80; }
            if (line == 4u) { top = 0.56 + smoothstep(0.0, 0.34, ax) * 0.10; }
            if (line == 5u) { top = 0.74; side = 0.80; }
            let over = max(p.y - top, min(ax - side - max(0.10 - p.y, 0.0) * 0.35, p.y + 0.16)) + grow * select(0.6, 0.1, line == 1u);
            if (over > 0.0) {
                let thin = 0.10 + 0.82 * smoothstep(0.10 + 0.14 * f32((marks >> 10u) & 3u), 0.45 + 0.14 * f32((marks >> 10u) & 3u), p.y);
                c = mix(skin, hair, floor(thin * 4.0 + 0.5) / 4.0);
            }
        }
        // Freckles, a mole, and the lines of the years.
        if ((marks & 16u) != 0u && ax < 0.68 && p.y < -0.12 && p.y > -0.42 && hash(floor(p.xy * 21.0)) > 0.80) { c = skin * vec3<f32>(0.80, 0.62, 0.52); }
        if ((marks & 64u) != 0u && length(vec2<f32>(p.x + 0.34, p.y + 0.44)) < 0.026) { c = skin * vec3<f32>(0.42, 0.30, 0.28); }
        let years = f32((marks >> 2u) & 3u);
        if (years > 0.0) {
            var worn = 0.0;
            if (abs(p.y + 0.255 + (ax - at) * (ax - at) * 1.4 - 0.02) < 0.012 && abs(ax - at) < 0.13) { worn = 0.55; }
            if (years > 1.0 && abs(ax - 0.17 - (-0.32 - p.y) * 0.42) < 0.013 && p.y < -0.34 && p.y > -0.56) { worn = 0.75; }
            if (years > 2.0 && ax < 0.36 - abs(p.y - 0.42) && (abs(p.y - 0.36) < 0.010 || abs(p.y - 0.46) < 0.010)) { worn = 0.55; }
            c = mix(c, c * vec3<f32>(0.74, 0.58, 0.60), worn);
        }
    } else if (f == 1 || f == 3) {
        // Stubble or a short beard.
        if (p.y < -0.36 + ax * 0.42) { c = mix(skin, hair, select(0.20, 0.78, f == 3)); }
    }
    c = mix(c, c * vec3<f32>(1.0, 0.72, 0.66), smoothstep(0.20, 0.05, length((vec2<f32>(ax - 0.56, p.y + 0.34)) * vec2<f32>(0.8, 1.2))) * 0.45);
    // Mouth, and the shade under the nose.
    let smile = select(select(0.0, 0.10, f == 2), A.pal[12].w, own);
    if (glad < 0.25) {
        let up = p.y + 0.60 - smile * ax * 2.0;
        if (lips > 0.0 && abs(up + 0.012) < (0.055 + 0.050 * lips) * sqrt(max(1.0 - ax * ax / (0.040 * wide * wide), 0.0))) { c = skin * vec3<f32>(0.84, 0.60, 0.58); }
        if (abs(up) < 0.030 && ax < 0.21 * wide) { c = vec3<f32>(0.36, 0.13, 0.13); }
    } else {
        // An open laugh: corners up, teeth above.
        let w = (0.20 + 0.10 * glad) * wide;
        let top = -0.55 + ax * ax * 1.1;
        let low = top - (0.05 + 0.24 * glad) * sqrt(max(1.0 - ax * ax / (w * w), 0.0));
        if (ax < w && p.y < top + 0.022 && p.y > low - 0.022) { c = vec3<f32>(0.36, 0.10, 0.12); }
        if (ax < w * 0.88 && p.y < top && p.y > max(low, top - 0.085)) { c = vec3<f32>(0.99, 0.97, 0.92); }
    }
    if (abs(p.y + 0.36) < 0.030 && ax < 0.085) { c = skin * vec3<f32>(0.68, 0.50, 0.50); }
    // Eyes: narrow, with a heavy upper lid.
    let ex = ax - at;
    let ey = (p.y + 0.09 - tilt * ex * 2.0) / open;
    if (A.sway.w > 0.5) {
        if (abs(ey) < 0.030 && abs(ex) < 0.18) { c = ink; }
    } else {
        // The upper lid and the lower one, for each cut of eyes.
        let lids = marks & 3u;
        var up = 0.115 - abs(ex) * 0.20;
        var low = -0.115 + abs(ex) * 0.22;
        if (lids == 1u) { up = 0.108 - max(ex, 0.0) * 0.30 - max(-ex, 0.0) * 0.52; low = -0.100 + abs(ex) * abs(ex) * 2.4; }
        if (lids == 2u) { up = 0.082 - max(ex, 0.0) * 0.26; }
        if (lids == 3u) { up = 0.132 - ex * ex * 2.6; low = -0.125 + ex * ex * 2.4; }
        if (own && ey > up && ey < up + select(0.075, 0.105, lids == 2u) && abs(ex) < 0.19) { c = c * vec3<f32>(0.88, 0.76, 0.76); }
        if (abs(ex) < 0.175 && ey < up && ey > low && ey > -0.115 + glad * (0.075 - ex * ex * 1.6)) {
            c = vec3<f32>(0.98, 0.96, 0.92);
            if (abs(ex + 0.02) < 0.085) { c = iris; }
            if (own && length(vec2<f32>(ex + 0.02, ey + 0.005)) < 0.042) { c = ink; }
            if (length(vec2<f32>(ex + 0.045, ey - 0.045)) < 0.034) { c = vec3<f32>(1.0); }
        }
        if (abs(ey - up) < select(0.032, 0.026, lids == 3u) && abs(ex) < 0.20) { c = ink; }
    }
    let brow = 0.17 + ex * (select(0.17, 0.04, own) + slant * 2.0) + glad * 0.05;
    if (abs(p.y - brow) < (select(0.040, 0.034, own) - ex * 0.05) * thick && ax > at - 0.23 && ax < at + 0.26) {
        if ((marks & 32u) == 0u || p.x < 0.0 || abs(ax - at - 0.12 - (p.y - brow) * 0.4) > 0.020) { c = browInk; }
    }
    return c;
}

fn ballPattern(rest: vec3<f32>) -> vec3<f32> {
    let n = normalize(rest);
    let t = 0.8506508;
    let s = 0.5257311;
    let a = abs(n);
    // Distance to the nearest of the twelve corners of an icosahedron.
    let d = max(max(a.y * t + a.x * s, a.z * t + a.y * s), a.x * t + a.z * s);
    // Second nearest: seams run between the patches.
    if (d > 0.935) { return vec3<f32>(0.13, 0.12, 0.18); }
    let e = min(min(abs(a.y * t + a.x * s - (a.z * t + a.y * s)), abs(a.z * t + a.y * s - (a.x * t + a.z * s))), abs(a.x * t + a.z * s - (a.y * t + a.x * s)));
    if (e < 0.018 && d < 0.90) { return vec3<f32>(0.62, 0.62, 0.68); }
    return vec3<f32>(1.0, 0.99, 0.95);
}

// ---- Things that move: vehicles, silver, what hands hold ----
const PANE = vec3<f32>(0.17, 0.24, 0.38);

// Glass with slanting bars of light across it.
fn pane(u: f32, v: f32) -> vec3<f32> {
    let bar = fract(u * 0.55 + v * 0.42);
    return mix(PANE, vec3<f32>(0.52, 0.70, 0.84), step(0.60, bar) * 0.75 + step(0.50, bar) * step(bar, 0.54) * 0.5);
}

// A coach in the club's colours; `p` and `n` are at rest, its nose at +z.
fn coach(p: vec3<f32>, n: vec3<f32>, away: f32) -> vec4<f32> { // the last says how flat it is lit
    let base = A.pal[1].rgb;
    let trim = A.pal[2].rgb;
    let dark = vec3<f32>(0.12, 0.13, 0.20);
    if (n.y > 0.80) { return vec4<f32>(mix(base, vec3<f32>(1.0), 0.12), 0.0); }
    if (n.z > 0.62) {
        if (p.y > 2.74 && p.y < 3.04 && abs(p.x) < 0.80) { return vec4<f32>(mix(dark, vec3<f32>(1.0, 0.80, 0.30), step(abs(p.y - 2.89), 0.07) * step(0.35, fract(p.x * 9.0)) * step(abs(p.x), 0.66)), 1.0); }
        if (p.y > 1.48 && p.y < 3.10) { return vec4<f32>(select(pane(p.x, p.y), dark, abs(p.x) < 0.012), 1.0); }
        if (abs(p.y - 0.80) < 0.12 && abs(p.x) > 0.62 && abs(p.x) < 1.02) { return vec4<f32>(1.0, 0.97, 0.80, 1.0); }
        if (abs(p.y - 1.38) < 0.035) { return vec4<f32>(trim, 0.0); }
        return vec4<f32>(base, 0.0);
    }
    if (n.z < -0.62) {
        if (p.y > 1.95 && p.y < 2.92 && abs(p.x) < 1.02) { return vec4<f32>(pane(p.x, p.y), 1.0); }
        if (abs(p.x) > 0.86 && p.y > 0.95 && p.y < 1.55) { return vec4<f32>(select(vec3<f32>(0.92, 0.12, 0.12), vec3<f32>(1.0, 0.62, 0.15), p.y > 1.36), 1.0); }
        if (abs(p.y - 0.70) < 0.07 && abs(p.x) < 0.30) { return vec4<f32>(0.96, 0.92, 0.60, 0.5); }
        if (abs(p.y - 1.74) < 0.05) { return vec4<f32>(trim, 0.0); }
        return vec4<f32>(base, 0.0);
    }
    // The wheels sit in dark arches.
    if (min(length(vec2<f32>(p.z - 3.75, p.y - 0.50)), length(vec2<f32>(p.z + 3.35, p.y - 0.50))) < 0.64) { return vec4<f32>(dark, 0.0); }
    if (p.y > 1.60 && p.y < 2.84 && p.z > -5.55) {
        let f = abs(fract((p.z + 0.725) / 1.45) - 0.5);
        if (f > 0.475 + 0.010 && p.z < 5.0) { return vec4<f32>(dark, 0.0); }
        return vec4<f32>(pane(p.z, p.y), 1.0);
    }
    // A wave of the second colour runs back and up from the nose.
    let w = 1.36 + 0.16 * sin(p.z * 0.42 + 0.6);
    if (abs(p.y - w) < 0.075) { return vec4<f32>(trim, 0.0); }
    if (p.y > 2.84 && abs(p.y - 2.97) < 0.03) { return vec4<f32>(trim, 0.0); }
    if (p.z < -3.9 && fract((p.y * 0.8 + p.z) * 1.7) < 0.30 && p.y > 0.5) { return vec4<f32>(mix(base, vec3<f32>(1.0), 0.18), 0.0); }
    return vec4<f32>(base, 0.0);
}

fn police(p: vec3<f32>, n: vec3<f32>) -> vec4<f32> {
    let dark = vec3<f32>(0.12, 0.13, 0.20);
    let own = A.pal[1].rgb;     // painted in one colour, when it is not the police
    let civil = max(own.r, max(own.g, own.b)) > 0.01;
    let up = p.y > 0.985 && p.z > -2.05 && p.z < 1.2;
    if (up && n.y < 0.86 && p.y < 1.42) {
        if (abs(n.x) > 0.6 && (abs(p.z + 0.45) < 0.045 || p.z > 0.80 || p.z < -1.62)) { return vec4<f32>(select(vec3<f32>(0.96, 0.96, 0.95), own, civil), 0.0); }
        return vec4<f32>(pane(p.x + p.z, p.y * 2.0), 1.0);
    }
    if (n.z > 0.45 && abs(p.y - 0.60) < 0.075 && abs(p.x) > 0.44) { return vec4<f32>(1.0, 0.97, 0.84, 1.0); }
    if (n.z > 0.45 && p.y < 0.58 && p.y > 0.42 && abs(p.x) < 0.36) { return vec4<f32>(dark, 0.0); }
    if (n.z < -0.45 && abs(p.y - 0.76) < 0.07 && abs(p.x) > 0.46) { return vec4<f32>(0.92, 0.12, 0.12, 1.0); }
    if (min(length(vec2<f32>(p.z - 1.42, p.y - 0.33)), length(vec2<f32>(p.z + 1.38, p.y - 0.33))) < 0.42) { return vec4<f32>(dark, 0.0); }
    if (civil) { return vec4<f32>(own, 0.0); }
    if (abs(n.x) > 0.5 && p.y > 0.50 && p.y < 0.86) { // the checks
        let k = floor(p.z / 0.36) + floor((p.y - 0.50) / 0.18);
        return vec4<f32>(select(vec3<f32>(0.93, 0.95, 0.20), vec3<f32>(0.12, 0.30, 0.78), abs(k % 2.0) > 0.5), 0.0);
    }
    return vec4<f32>(0.96, 0.96, 0.95, 0.0);
}

fn thing(i: AOut, slot: i32, fine: vec2<f32>) -> vec4<f32> {
    let view = normalize(F.cam.xyz - i.world);
    var n = normalize(i.n);
    n = select(n, -n, dot(n, view) < 0.0);
    let lit = dot(n, F.light.xyz);
    var c = vec3<f32>(1.0);
    var flat_ = 0.0;
    if (slot < 34) { c = A.pal[slot - 20].rgb; }
    if (slot == 34) {
        // Bands of light run round polished metal.
        c = A.pal[9].rgb;
        let r = reflect(-view, n);
        let k = r.y * 2.2 + r.x * 1.3;
        c = mix(c * vec3<f32>(0.58, 0.46, 0.44), c, smoothstep(-0.55, -0.45, k));
        c = mix(c, c * 1.18 + 0.10, smoothstep(0.55, 0.62, k));
        c = mix(c, vec3<f32>(1.0, 0.99, 0.92), smoothstep(1.55, 1.62, k) * step(k, 2.25));
        flat_ = 0.85;
    } else if (slot == 35) { c = pane(i.rest.x + i.rest.z, i.rest.y); flat_ = 1.0; }
    else if (slot == 36) { c = A.pal[7].rgb; flat_ = 1.0; }
    else if (slot == 37 || slot == 38) {
        var q = vec4<f32>(0.0);
        if (slot == 37) { q = coach(i.rest, normalize(i.restN), length(F.cam.xyz - i.world)); } else { q = police(i.rest, normalize(i.restN)); }
        c = q.rgb;
        flat_ = q.a;
    } else if (slot == 39) {
        let on = step(0.5, fract(F.params.x * 2.6 + i.uv.x * 0.5));
        c = mix(vec3<f32>(0.10, 0.20, 0.55), vec3<f32>(0.45, 0.80, 1.0), on);
        flat_ = 1.0;
    } else if (slot == 40) {
        let a = averaged(badgeTex, vec2<f32>((clamp(i.uv.x, 0.01, 0.99) + A.info.z) / BADGES, clamp(i.uv.y, 0.01, 0.99)), vec2<f32>(fine.x / BADGES, fine.y));
        if (a.a < 0.5) { discard; }
        c = a.rgb / a.a;
        flat_ = 0.7;
    } else if (slot == 41) {
        let row = i.mat.y - A.info.x;
        let a = averaged(signTex, vec2<f32>(i.uv.x, (row + clamp(i.uv.y, 0.02, 0.98)) / SIGNS), vec2<f32>(fine.x, fine.y / SIGNS)).r;
        if (a < 0.42) { discard; }
        c = A.pal[10].rgb;
        flat_ = 0.7;
    }
    let o = mix(c * vec3<f32>(0.62, 0.60, 0.76), c * vec3<f32>(1.05, 1.02, 0.96), max(smoothstep(-0.04, 0.06, lit), flat_));
    return vec4<f32>(o, select(i.mat.y, A.info.x + 5.0, slot == 41) / 255.0);
}

@fragment fn fsActor(i: AOut, @builtin(front_facing) front: bool) -> @location(0) vec4<f32> {
    let fine = fwidth(i.uv);
    if (i.world.y < 0.0) { discard; }
    let slot = i32(i.mat.x + 0.5);
    if (slot >= 20) { return thing(i, slot, fine); }
    let view = normalize(F.cam.xyz - i.world);
    let p = i.rest;
    var n = normalize(i.n);
    var c = A.pal[0].rgb;
    if (slot > 0 && slot < 11) { c = A.pal[slot].rgb; }
    if (slot == 16) { c = A.pal[12].rgb; }
    if (slot == 17) { c = vec3<f32>(0.99, 0.98, 0.95); }
    if (slot == 18) { c = A.pal[13].rgb; }
    let club = i32(A.info.z + 0.5);
    if (club >= 9 && slot == 12) { c = A.pal[3].rgb; }   // trousers
    var bias = 0.0;      // pushes a spot into the light or the shade
    var ink = 0.0;
    if (slot == 0) {
        c = face(i, c);
        bias = 0.10;
        // Hair throws a shadow on the forehead.
        if (p.y > 1.632 - abs(p.x) * 0.25) { bias = -1.0; }
    } else if (slot == 1 || slot == 2) {
        if (slot == 1) { c = shirt(i); }
        // White sleeves end in the colour of the body.
        if (slot == 2 && club == 8 && i.mat.y - A.info.x > 1.5) { c = A.pal[1].rgb; }
        let back = select(1.0, -1.0, i.restN.z < 0.0);
        ink = creases(p, back);
        // Soft folds: slanting valleys that go dark in the light.
        let f = sin(p.y * 47.0 + p.x * 21.0 * back + sin(p.x * 17.0 + p.y * 9.0) * 1.7);
        bias = -smoothstep(0.50, 1.0, f) * smoothstep(1.20, 0.90, p.y) * 0.95 - smoothstep(0.7, 1.0, sin(p.x * 60.0 + p.y * 30.0)) * smoothstep(0.90, 0.80, p.y) * 0.6;
    } else if (slot == 3) {
        if (abs(p.x) > 0.178 && p.y < 0.86) { c = select(A.pal[2].rgb, A.pal[1].rgb, club == 8); }
        let f = sin(p.y * 40.0 - abs(p.x) * 46.0 + sin(p.z * 22.0) * 1.2);
        bias = -smoothstep(0.55, 1.0, f) * 0.7;
        if (p.y > 0.76) { bias -= 0.8; }                 // under the shirt
        ink = max(stroke(vec2<f32>(abs(p.x), p.y), vec2<f32>(0.02, 0.80), vec2<f32>(0.10, 0.70), 0.0055),
                  stroke(vec2<f32>(abs(p.x), p.y), vec2<f32>(0.20, 0.66), vec2<f32>(0.13, 0.61), 0.0055));
    } else if (slot == 4) {
        if (abs(p.y - 0.135) < 0.004 || abs(p.y - 0.165) < 0.003) { ink = 0.6; }
    } else if (slot == 5) {
        if (p.y < 0.026) { c = vec3<f32>(0.96, 0.93, 0.86); }
        else if (p.z > 0.02 && p.z < 0.10 && fract(p.z * 45.0) < 0.35 && p.y > 0.062) { c = vec3<f32>(0.96, 0.93, 0.86); }
    } else if (slot == 6 || slot == 10) {
        // A band of shine with a ragged edge.
        let a = atan2(p.x, p.z);
        let y = p.y - 1.650 - sin(a * 13.0) * 0.010 - sin(a * 29.0) * 0.006;
        if (abs(y) < 0.011) { c = c * 1.5 + vec3<f32>(0.10, 0.09, 0.10); }
        bias = -smoothstep(0.55, 0.95, sin(a * 17.0 + p.y * 40.0)) * 0.5;
    } else if (slot == 7 || slot == 8) {
        if (slot == 8 && p.y > 1.055) { bias = -1.0; }   // under the sleeve
        let q = vec2<f32>(p.z, p.y);
        if (slot == 7 && p.y < 0.745 && (abs(p.z - 0.012) < 0.0028 || abs(p.z + 0.008) < 0.0028 || abs(p.z - 0.031) < 0.0028)) { ink = 0.8; }
    } else if (slot == 16) {
        if (p.y > 1.055) { bias = -1.0; }
        if (abs(p.y - 1.070 + p.z * 0.35) < 0.0035 || abs(p.y - 1.040 - p.z * 0.30) < 0.0030) { ink = 0.55; } // at the elbow
    } else if (slot == 17) {
        // Turn upon turn, a little askew.
        let v = fract((p.y + p.z * 0.16 + sin(atan2(p.z, abs(p.x) - 0.182)) * 0.003) * 46.0);
        if (v < 0.17) { ink = 0.42; }
    } else if (slot == 11) {
        c = ballPattern(p);
    } else if (slot == 12) {
        if (p.y > 0.515) { bias = -1.0; }                // under the shorts
        if (p.z > 0.0 && stroke(vec2<f32>(abs(p.x) - 0.088, p.y), vec2<f32>(-0.022, 0.478), vec2<f32>(0.016, 0.470), 0.0045) > 0.5) { ink = 0.6; }
        if (p.z < 0.0 && stroke(vec2<f32>(abs(p.x) - 0.088, p.y), vec2<f32>(-0.024, 0.492), vec2<f32>(0.020, 0.486), 0.0050) > 0.5) { ink = 0.7; }
    } else if (slot == 13) {
        if (p.y < 1.45) { bias = -0.9; }                 // under the chin
    }
    if (slot == 14 || slot == 15) {
        // Shaved: from skin to hair in soft steps, longer behind the ears.
        let grain = (hash(floor(vec2<f32>(atan2(p.x, p.z) * 60.0, p.y * 420.0))) - 0.5) * 0.10;
        var low = select(1.500, 1.492, slot == 15) - smoothstep(0.02, -0.10, p.z) * 0.030;
        if (i32(A.info.w + 0.005) == 4) { low += (f32((u32(A.pal[13].w + 0.5) >> 10u) & 3u) - 1.0) * 0.030; }
        let k = clamp((p.y - low) / 0.115 + grain, 0.0, 1.0);
        c = mix(A.pal[0].rgb, A.pal[6].rgb, floor(k * 4.0 + 0.5) / 4.0 * 0.92);
        if (slot == 15) {
            // Dark roots under the bleach, showing where it is cut shortest.
            let root = vec3<f32>(0.30, 0.19, 0.14);
            let up = floor(clamp((p.y - low - 0.030) / 0.120 + grain, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
            c = mix(mix(A.pal[0].rgb, root, floor(k * 3.0 + 0.5) / 3.0 * 0.85), A.pal[6].rgb, up);
            let dot2 = hash(floor(vec2<f32>(atan2(p.x, p.z) * 34.0, p.y * 240.0)));
            c *= 1.0 - 0.16 * step(0.80, dot2);
        }
        if (slot == 15 && p.z < 0.07) {
            let l = p.y - 1.628 + p.z * 0.42;
            if (abs(l) < 0.0065 || (abs(l + 0.026) < 0.0055 && p.z < -0.01)) { c = vec3<f32>(0.42, 0.27, 0.19); }
        }
    }
    if (dot(n, view) < -0.2) { c *= 0.55; n = -n; bias = -1.0; }
    let lit = dot(n, F.light.xyz) + bias - 0.02;
    var o = cel(c, lit);
    if (slot == 11) { o = mix(c * vec3<f32>(0.66, 0.68, 0.82), c, smoothstep(-0.12, 0.10, lit)); }
    // Sun along the edge, and the green of the grass from below.
    let edge = 1.0 - max(dot(n, view), 0.0);
    o += c * vec3<f32>(0.34, 0.28, 0.16) * smoothstep(0.62, 0.74, edge) * smoothstep(0.10, 0.40, lit);
    o += vec3<f32>(0.02, 0.05, 0.01) * smoothstep(0.1, -0.8, n.y);
    o = mix(o, o * vec3<f32>(0.30, 0.22, 0.30), ink);
    return vec4<f32>(o, i.mat.y / 255.0);
}

// ---- What the kicker leaves behind ----
struct GOut { @invariant @builtin(position) clip: vec4<f32>, @location(0) world: vec3<f32>, @location(1) n: vec3<f32>, @location(2) @interpolate(flat) slot: f32 };

@vertex fn vsGhost(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                   @location(2) skin: vec4<u32>, @location(3) data: vec4<u32>) -> GOut {
    let w = f32(skin.z) / 255.0;
    let b0 = A.bones[skin.x];
    let b1 = A.bones[skin.y];
    var world = (b0 * vec4<f32>(pos, 1.0)).xyz * w + (b1 * vec4<f32>(pos, 1.0)).xyz * (1.0 - w);
    world += A.sway.xyz * f32(skin.w) / 255.0;
    // It falls behind a little more than he really left it.
    world += A.pal[10].xyz * (A.info.z * 0.75);
    var o: GOut;
    o.clip = F.vp * vec4<f32>(world, 1.0);
    // It stays where it is on the screen, but its depth is moved behind him:
    // info holds its own distance and the one to be drawn at.
    let d = A.info.y + (o.clip.w - A.info.x) * 0.08;
    o.clip.z = (F.bake.y - F.bake.x * F.bake.y / d) / (F.bake.y - F.bake.x) * o.clip.w;
    o.world = world;
    o.n = (b0 * vec4<f32>(nrm, 0.0)).xyz * w + (b1 * vec4<f32>(nrm, 0.0)).xyz * (1.0 - w);
    o.slot = f32(data.x);
    return o;
}

@fragment fn fsGhost(i: GOut) -> @location(0) vec4<f32> {
    if (i.world.y < 0.0) { discard; }
    let n = normalize(i.n);
    let view = normalize(F.cam.xyz - i.world);
    let tint = A.pal[11].rgb;
    let slot = i32(i.slot + 0.5);
    // Two flat tones and a bright rim. A little of the kit stays while it is new.
    var c = tint * select(0.74, 1.08, dot(n, F.light.xyz) > 0.05);
    if (slot > 0 && slot < 10) { c = mix(c, A.pal[slot].rgb, 0.22 * (1.0 - A.info.z)); }
    let rim = smoothstep(0.45, 0.80, 1.0 - abs(dot(n, view)));
    c = mix(c, mix(tint, vec3<f32>(1.0), 0.75), rim);
    return vec4<f32>(c, A.sway.w * mix(0.80, 0.95, rim));
}

// ---- The crowd ----
struct COut {
    @builtin(position) clip: vec4<f32>,
    @location(0) n: vec3<f32>,
    @location(1) rest: vec3<f32>,
    @location(2) @interpolate(flat) col: vec3<f32>,
    @location(3) @interpolate(flat) hair: vec3<f32>,
    @location(4) @interpolate(flat) mat: vec4<f32>, // slot, id, seed, and how much sun he gets
};

@vertex fn vsCrowd(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                   @location(2) skin: vec4<u32>, @location(3) data: vec4<u32>,
                   @location(4) at: vec4<f32>, @location(5) shirtCol: vec4<f32>,
                   @location(6) skinCol: vec4<f32>, @location(7) hairCol: vec4<f32>) -> COut {
    let t = F.params.x;
    let joy = F.params.y;
    let seed = at.w;
    let beat = 2.0 + fract(seed * 7.3) * 1.2 + joy * 5.0;
    let hop = abs(sin(t * beat + seed * 6.283));
    let tall = 0.86 + fract(seed * 5.1) * 0.20;
    var p = pos * vec3<f32>(0.96 + fract(seed * 9.7) * 0.18, 1.0, 1.0);
    // Arms go up with the joy; some always wave.
    let arm = f32(skin.x) / 255.0;   // 1 at the hand
    let wave = step(0.90, fract(seed * 13.9)) * (0.5 + 0.5 * sin(t * 0.5 + seed * 50.0));
    let up = clamp(joy * 1.7 - fract(seed * 3.7) * 0.6 + wave, 0.0, 1.0);
    p.y += arm * up * 1.02;
    p.z += arm * up * 0.06;
    p.x += arm * up * (sin(t * 6.0 + seed * 20.0) * 0.10 - sign(pos.x) * 0.03);
    p.x += sin(t * 1.1 + seed * 6.283) * 0.020 * pos.y;
    p.y = p.y * tall + hop * (0.010 + joy * 0.26);
    // The way he faces.
    let turn = shirtCol.w * 6.2831853;
    let sn = sin(turn);
    let cs = cos(turn);
    let world = vec3<f32>(p.x * cs + p.z * sn, p.y, p.z * cs - p.x * sn) + at.xyz;
    var o: COut;
    o.clip = F.vp * vec4<f32>(world, 1.0);
    o.n = vec3<f32>(nrm.x * cs + nrm.z * sn, nrm.y, nrm.z * cs - nrm.x * sn);
    o.rest = pos;
    var c = shirtCol.rgb;
    // At a ground some came with the visitors.
    let there = F.light.w > 0.5;
    if (there && skinCol.w > 0.5) { c = F.homeRight.xyz * (0.86 + 0.24 * fract(seed * 41.0)); }
    if (data.x == 0u) { c = skinCol.rgb; }
    if (data.x == 2u) { c = hairCol.rgb; }
    if (data.x == 3u) { c = mix(vec3<f32>(0.20, 0.22, 0.34), vec3<f32>(0.55, 0.45, 0.36), fract(seed * 17.0)); }
    o.col = c;
    o.hair = hairCol.rgb;
    // Nobody inks a crowd so far off.
    let id = select(20.0 + floor(fract(seed * 11.7) * 12.0), 2.0, there && o.clip.w > 46.0);
    o.mat = vec4<f32>(f32(data.x), id, seed, select(-1.0, hairCol.w, there));
    return o;
}

@fragment fn fsCrowd(i: COut) -> @location(0) vec4<f32> {
    var c = i.col;
    let slot = i32(i.mat.x + 0.5);
    let p = i.rest;
    if (slot == 0 && p.y > 1.30 && p.z > 0.05) {
        let ax = abs(p.x);
        if (abs(p.y - 1.475) < 0.016 && abs(ax - 0.047) < 0.016) { c = vec3<f32>(0.14, 0.09, 0.12); }
        if (abs(p.y - 1.510) < 0.007 && abs(ax - 0.050) < 0.026) { c = i.hair * 0.6; }
        let open = 0.008 + F.params.y * 0.022;
        if (abs(p.y - 1.405) < open && ax < 0.030) { c = vec3<f32>(0.45, 0.12, 0.13); }
    }
    if (slot == 1 && fract(i.mat.z * 23.0) > 0.62 && fract(p.y * 9.0) < 0.45) { c = mix(c, vec3<f32>(0.98, 0.94, 0.84), 0.85); }
    // They stand in the shade of the trees, with patches of sun.
    var sunny = step(0.45, fract(i.mat.z * 31.0));
    if (i.mat.w >= 0.0) { sunny = i.mat.w; }
    let lit = dot(normalize(i.n), F.light.xyz) - 0.05;
    var o = cel(c, lit);
    o *= mix(vec3<f32>(0.70, 0.74, 0.88), vec3<f32>(1.0), sunny);
    return vec4<f32>(o, i.mat.y / 255.0);
}

// ---- Net: cords with a width ----
struct NOut { @builtin(position) clip: vec4<f32>, @location(0) glow: f32 };

@vertex fn vsNet(@builtin(vertex_index) v: u32, @location(0) a: vec4<f32>, @location(1) b: vec4<f32>) -> NOut {
    var end = array<f32, 6>(0.0, 0.0, 1.0, 0.0, 1.0, 1.0);
    var side = array<f32, 6>(-1.0, 1.0, -1.0, 1.0, 1.0, -1.0);
    let ca = F.vp * vec4<f32>(a.xyz, 1.0);
    let cb = F.vp * vec4<f32>(b.xyz, 1.0);
    let half = F.params.zw * 0.5;
    let d = normalize((cb.xy / cb.w - ca.xy / ca.w) * half + vec2<f32>(0.0001, 0.0));
    var c = mix(ca, cb, end[v]);
    let glow = mix(a.w, b.w, end[v]);
    let wide = max(0.0085 * F.bake.z / c.w, 0.62) + glow * 0.9;
    c = vec4<f32>(c.xy + vec2<f32>(-d.y, d.x) * side[v] * wide / half * c.w, c.zw);
    var o: NOut;
    o.clip = c;
    o.glow = glow;
    return o;
}

@fragment fn fsNet(i: NOut) -> @location(0) vec4<f32> {
    return vec4<f32>(vec3<f32>(0.97, 0.98, 0.97), clamp(0.72 + i.glow, 0.0, 1.0));
}
