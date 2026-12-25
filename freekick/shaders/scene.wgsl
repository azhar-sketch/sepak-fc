// The 3D pass, drawn small. Colour alpha carries an id the outline pass reads:
// 0 nothing, 1 ground, 2..19 set, 20..31 crowd, 40+ people and the ball.
struct Frame {
    vp: mat4x4<f32>,
    light: vec4<f32>,   // xyz towards the light
    cam: vec4<f32>,     // xyz eye
    params: vec4<f32>,  // time, crowd excitement, canvas w, canvas h
    region: vec4<f32>,  // shadow map: centre x, centre z, half x, half z
    ball: vec4<f32>,    // ball start x, z, lens
};
@group(0) @binding(0) var<uniform> F: Frame;
@group(0) @binding(1) var shadowTex: texture_2d<f32>;
@group(0) @binding(2) var shadowSmp: sampler;

struct Actor {
    bones: array<mat4x4<f32>, 13>,
    pal: array<vec4<f32>, 12>,
    info: vec4<f32>,  // id base, shirt number, shirt pattern, face
    sway: vec4<f32>,  // cloth offset in world space, blink
};
@group(1) @binding(0) var<uniform> A: Actor;

fn hash(p: vec2<f32>) -> f32 {
    let q = fract(p * vec2<f32>(0.1031, 0.1130));
    let r = q + dot(q, q.yx + 33.33);
    return fract((r.x + r.y) * r.x * 7.13);
}

// Soft toon light: three tones with blurred steps, cool in the shade.
fn shade(albedo: vec3<f32>, n: vec3<f32>, view: vec3<f32>, rim: f32) -> vec3<f32> {
    let l = dot(n, F.light.xyz) * 0.5 + 0.5;
    let t = smoothstep(0.30, 0.50, l) * 0.55 + smoothstep(0.60, 0.80, l) * 0.45;
    let cool = albedo * vec3<f32>(0.46, 0.44, 0.62);
    var c = mix(cool, albedo * vec3<f32>(1.08, 1.04, 0.98), t);
    let r = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 3.0) * rim * smoothstep(-0.2, 0.6, n.y);
    return c + vec3<f32>(0.55, 0.62, 0.75) * r;
}

fn groundShadow(p: vec3<f32>) -> f32 {
    let uv = vec2<f32>((p.x - F.region.x) / F.region.z, (p.z - F.region.y) / F.region.w) * 0.5 + 0.5;
    let o = vec2<f32>(0.0030, 0.0015);
    var s = textureSampleLevel(shadowTex, shadowSmp, uv, 0.0).r * 2.0;
    s += textureSampleLevel(shadowTex, shadowSmp, uv + vec2<f32>(o.x, o.y), 0.0).r;
    s += textureSampleLevel(shadowTex, shadowSmp, uv + vec2<f32>(-o.x, o.y), 0.0).r;
    s += textureSampleLevel(shadowTex, shadowSmp, uv + vec2<f32>(o.x, -o.y), 0.0).r;
    s += textureSampleLevel(shadowTex, shadowSmp, uv + vec2<f32>(-o.x, -o.y), 0.0).r;
    return s / 6.0;
}

// ---- Set: pitch, goal, boards, stand ----
struct SOut {
    @builtin(position) clip: vec4<f32>,
    @location(0) world: vec3<f32>,
    @location(1) n: vec3<f32>,
    @location(2) col: vec4<f32>,
    @location(3) @interpolate(flat) mat: vec2<f32>,
};

@vertex fn vsSet(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                 @location(2) col: vec4<f32>, @location(3) data: vec4<u32>) -> SOut {
    var o: SOut;
    o.clip = F.vp * vec4<f32>(pos, 1.0);
    o.world = pos;
    o.n = nrm;
    o.col = col;
    o.mat = vec2<f32>(f32(data.x), f32(data.y));
    return o;
}

// 1 on a painted line. A line thinner than a pixel is held at one pixel.
fn band(d: f32, half: f32, px: f32) -> f32 {
    return 1.0 - step(max(half, px * 0.62), abs(d));
}

fn pitch(p: vec3<f32>, fw: vec2<f32>) -> vec3<f32> {
    let stripe = step(0.5, fract((p.z + 1.1) / 5.5));
    var c = mix(vec3<f32>(0.235, 0.560, 0.235), vec3<f32>(0.325, 0.675, 0.270), stripe);
    let cell = floor(p.xz * vec2<f32>(9.0, 5.0));
    let near = 1.0 - smoothstep(9.0, 24.0, distance(p, F.cam.xyz));
    let h = hash(cell);
    c *= 1.0 + (h - 0.5) * 0.10 * near;
    c += vec3<f32>(0.05, 0.08, 0.02) * step(0.93, h) * near;
    // Worn grass in the goalmouth.
    let worn = (1.0 - smoothstep(0.4, 2.6, length(p.xz * vec2<f32>(0.42, 1.0) - vec2<f32>(0.0, 0.7)))) * step(0.42, hash(cell + 7.0));
    c = mix(c, vec3<f32>(0.56, 0.56, 0.30), worn * 0.5);
    let w = 0.06;
    let ax = abs(p.x);
    var l = band(p.z, w, fw.y) * step(ax, 40.0);
    l = max(l, band(p.z - 5.5, w, fw.y) * step(ax, 9.16));
    l = max(l, band(ax - 9.16, w, fw.x) * step(0.0, p.z) * step(p.z, 5.5));
    l = max(l, band(p.z - 16.5, w, fw.y) * step(ax, 20.16));
    l = max(l, band(ax - 20.16, w, fw.x) * step(0.0, p.z) * step(p.z, 16.5));
    l = max(l, 1.0 - step(0.16, length((p.xz - vec2<f32>(0.0, 11.0)) * vec2<f32>(1.0, 0.8))));
    let arc = length(p.xz - vec2<f32>(0.0, 11.0)) - 9.15;
    l = max(l, band(arc, w, max(fw.x, fw.y)) * step(16.5, p.z));
    return mix(c, vec3<f32>(0.93, 0.96, 0.90), l * 0.92);
}

// Advertising boards: made-up blocks and chevrons, no brands.
fn board(p: vec3<f32>, col: vec3<f32>) -> vec3<f32> {
    let u = fract(p.x / 1.1) - 0.5;
    let v = p.y - 0.45;
    let chevron = step(abs(abs(v) * 1.1 + u * 0.9 - 0.05), 0.13);
    let edge = step(0.36, abs(v));
    let c = mix(col, vec3<f32>(0.97, 0.94, 0.84), chevron);
    return mix(c, col * 0.55, edge);
}

@fragment fn fsSet(i: SOut) -> @location(0) vec4<f32> {
    let fw = fwidth(i.world.xz);
    let m = i32(i.mat.x + 0.5);
    let view = normalize(F.cam.xyz - i.world);
    var c: vec3<f32>;
    if (m == 1) {
        c = pitch(i.world, fw);
        let s = groundShadow(i.world);
        c = mix(c, c * vec3<f32>(0.42, 0.47, 0.60), clamp(s, 0.0, 1.0) * 0.86);
    } else if (m == 2) {
        c = board(i.world, i.col.rgb);
    } else if (m == 3) {
        c = i.col.rgb;
    } else {
        c = shade(i.col.rgb, normalize(i.n), view, 0.0);
    }
    return vec4<f32>(c, i.mat.y / 255.0);
}

// ---- People and the ball ----
struct AOut {
    @builtin(position) clip: vec4<f32>,
    @location(0) world: vec3<f32>,
    @location(1) n: vec3<f32>,
    @location(2) rest: vec3<f32>,
    @location(3) restN: vec3<f32>,
    @location(4) @interpolate(flat) mat: vec2<f32>,  // slot, id
};

@vertex fn vsActor(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                   @location(2) skin: vec4<u32>, @location(3) data: vec4<u32>) -> AOut {
    let w = f32(skin.z) / 255.0;
    let p = vec4<f32>(pos, 1.0);
    let b0 = A.bones[skin.x];
    let b1 = A.bones[skin.y];
    var world = (b0 * p).xyz * w + (b1 * p).xyz * (1.0 - w);
    let n = (b0 * vec4<f32>(nrm, 0.0)).xyz * w + (b1 * vec4<f32>(nrm, 0.0)).xyz * (1.0 - w);
    world += A.sway.xyz * (f32(skin.w) / 255.0);
    var o: AOut;
    o.clip = F.vp * vec4<f32>(world, 1.0);
    o.world = world;
    o.n = n;
    o.rest = pos;
    o.restN = nrm;
    o.mat = vec2<f32>(f32(data.x), A.info.x + f32(data.y));
    return o;
}

// A 3x5 digit; `p` runs 0..3, 0..5 from the top left.
fn digit(d: i32, p: vec2<f32>) -> f32 {
    if (p.x < 0.0 || p.y < 0.0 || p.x >= 3.0 || p.y >= 5.0) { return 0.0; }
    var rows = 0x7B6F;                       // 0
    if (d == 1) { rows = 0x2C97; }
    if (d == 2) { rows = 0x73E7; }
    if (d == 3) { rows = 0x73CF; }
    if (d == 4) { rows = 0x5BC9; }
    if (d == 5) { rows = 0x79CF; }
    if (d == 6) { rows = 0x79EF; }
    if (d == 7) { rows = 0x7292; }
    if (d == 8) { rows = 0x7BEF; }
    if (d == 9) { rows = 0x7BCF; }
    let bit = 14 - (i32(p.y) * 3 + i32(p.x));
    return f32((rows >> u32(bit)) & 1);
}

fn number(value: i32, uv: vec2<f32>) -> f32 {
    if (value >= 10) {
        return max(digit(value / 10, uv + vec2<f32>(3.5, 2.5)), digit(value % 10, uv + vec2<f32>(-0.5, 2.5)));
    }
    return digit(value, uv + vec2<f32>(1.5, 2.5));
}

fn shirt(i: AOut) -> vec3<f32> {
    let base = A.pal[1].rgb;
    let trim = A.pal[2].rgb;
    let p = i.rest;
    var c = base;
    let kind = i32(A.info.z + 0.5);
    if (kind == 1) {        // a broad band that falls from the shoulder
        let d = p.y - 1.02 + p.x * 0.75 * sign(p.z + 0.0001);
        if (abs(d) < 0.075) { c = trim; }
    } else if (kind == 2) { // uneven pinstripes
        let f = fract(p.x * 9.0 + 0.5);
        if (f < 0.30) { c = trim; }
    } else if (kind == 3) { // keeper: dark yoke with teeth
        let teeth = abs(fract(p.x * 8.0) - 0.5) * 0.09;
        if (p.y > 1.12 + teeth) { c = trim; }
    }
    // Number on the back.
    if (p.z < 0.0 && i.restN.z < -0.2) {
        let uv = vec2<f32>(-p.x / 0.036, (1.02 - p.y) / 0.044);
        let own = number(i32(A.info.y + 0.5), uv);
        let grow = max(max(number(i32(A.info.y + 0.5), uv + vec2<f32>(0.6, 0.0)), number(i32(A.info.y + 0.5), uv - vec2<f32>(0.6, 0.0))),
                       max(number(i32(A.info.y + 0.5), uv + vec2<f32>(0.0, 0.6)), number(i32(A.info.y + 0.5), uv - vec2<f32>(0.0, 0.6))));
        if (grow > 0.5) { c = base * 0.35; }
        if (own > 0.5) { c = A.pal[9].rgb; }
    }
    return c;
}

// The face is painted on the head: narrow eyes, heavy brows, a jaw with
// stubble. `f` is the face style.
fn face(i: AOut, skin: vec3<f32>) -> vec3<f32> {
    let p = (i.rest - vec3<f32>(0.0, 1.475, 0.0)) / vec3<f32>(0.175, 0.205, 0.19);
    if (p.z < 0.12) { return skin; }
    let f = i32(A.info.w + 0.5);
    let hair = A.pal[6].rgb;
    let ax = abs(p.x);
    var c = skin;
    let beard = select(0.0, 1.0, f == 1 || f == 3);
    let jaw = smoothstep(-0.28, -0.42, p.y - ax * 0.34);
    c = mix(c, mix(skin, hair, 0.82), jaw * mix(0.26, 0.95, beard));
    // Mouth: a flat, set line.
    if (abs(p.y + 0.50) < 0.055 && ax < 0.27) { c = vec3<f32>(0.42, 0.17, 0.16); }
    // Cheekbones and the shade under the brow.
    c = mix(c, skin * vec3<f32>(0.80, 0.70, 0.70), smoothstep(0.16, 0.0, abs(p.y + 0.16 + (ax - 0.5) * 0.3)) * smoothstep(0.42, 0.72, ax) * 0.55);
    let ex = ax - 0.40;
    if (abs(p.y - 0.02) < 0.115 && abs(ex) < 0.20) {
        c = vec3<f32>(0.96, 0.95, 0.92);
        if (abs(ex + 0.03) < 0.095) { c = vec3<f32>(0.09, 0.07, 0.09); }
        if (A.sway.w > 0.5) { c = skin * 0.72; }
    }
    let brow = 0.21 + (ax - 0.4) * 0.16;
    if (abs(p.y - brow) < 0.072 && ax > 0.13 && ax < 0.68) { c = mix(hair, vec3<f32>(0.06, 0.05, 0.06), 0.45); }
    return c;
}

fn ballPattern(rest: vec3<f32>) -> vec3<f32> {
    let n = normalize(rest);
    let t = 0.8506508;
    let s = 0.5257311;
    let a = abs(n);
    // Distance to the nearest of the twelve corners of an icosahedron.
    let d = max(max(a.y * t + a.x * s, a.z * t + a.y * s), a.x * t + a.z * s);
    var c = vec3<f32>(0.98, 0.98, 0.95);
    if (d > 0.957) { c = vec3<f32>(0.10, 0.11, 0.20); }
    else if (d > 0.925) { c = vec3<f32>(1.0, 0.42, 0.26); }
    return c;
}

@fragment fn fsActor(i: AOut, @builtin(front_facing) front: bool) -> @location(0) vec4<f32> {
    let slot = i32(i.mat.x + 0.5);
    let view = normalize(F.cam.xyz - i.world);
    var c = A.pal[min(slot, 11)].rgb;
    if (slot == 0) { c = face(i, c); }
    else if (slot == 1) { c = shirt(i); }
    else if (slot == 3) {
        if (abs(i.rest.x) > 0.196 && i.rest.y < 0.75) { c = A.pal[2].rgb; }
    } else if (slot == 4) {
        if (i.rest.y > 0.355) { c = A.pal[2].rgb; }
    } else if (slot == 11) { c = ballPattern(i.rest); }
    var n = normalize(i.n);
    if (dot(n, view) < -0.25) { c = c * 0.45; n = -n; }
    let lit = shade(c, n, view, select(0.35, 0.16, slot == 11));
    // A little contact shade near the grass.
    let ground = smoothstep(0.0, 0.5, i.world.y) * 0.22 + 0.78;
    return vec4<f32>(lit * ground, i.mat.y / 255.0);
}

// ---- Crowd ----
@vertex fn vsCrowd(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                   @location(2) skin: vec4<u32>, @location(3) data: vec4<u32>,
                   @location(4) at: vec4<f32>, @location(5) shirtCol: vec4<f32>,
                   @location(6) skinCol: vec4<f32>, @location(7) hairCol: vec4<f32>) -> SOut {
    let t = F.params.x;
    let joy = F.params.y;
    let seed = at.w;
    let beat = 2.2 + fract(seed * 7.3) * 1.6 + joy * 4.5;
    let hop = abs(sin(t * beat + seed * 6.283));
    var p = pos;
    let arm = f32(skin.x) / 255.0;   // 1 at the hand
    let up = clamp(joy * 1.6 - fract(seed * 3.7) * 0.6, 0.0, 1.0);
    p.y += arm * up * 0.62;
    p.x += arm * up * sin(t * 7.0 + seed * 20.0) * 0.09;
    p.x += sin(t * 1.3 + seed * 6.283) * 0.022 * p.y;
    p.y += hop * (0.018 + joy * 0.24);
    var o: SOut;
    let world = p + at.xyz;
    o.clip = F.vp * vec4<f32>(world, 1.0);
    o.world = world;
    o.n = nrm;
    var c = shirtCol;
    if (data.x == 0u) { c = skinCol; }
    if (data.x == 2u) { c = hairCol; }
    o.col = c;
    o.mat = vec2<f32>(9.0, 20.0 + floor(fract(seed * 11.7) * 12.0));
    return o;
}

@fragment fn fsCrowd(i: SOut) -> @location(0) vec4<f32> {
    let view = normalize(F.cam.xyz - i.world);
    var c = shade(i.col.rgb, normalize(i.n), view, 0.0);
    // Rows further up fall into the dark of the stand.
    let back = smoothstep(-6.0, -21.0, i.world.z);
    c = mix(c, c * vec3<f32>(0.46, 0.46, 0.66), back * 0.85);
    return vec4<f32>(c * 0.92, i.mat.y / 255.0);
}

// ---- Net: one pixel wide lines ----
struct NOut { @builtin(position) clip: vec4<f32>, @location(0) glow: f32 };

@vertex fn vsNet(@location(0) pos: vec4<f32>) -> NOut {
    var o: NOut;
    o.clip = F.vp * vec4<f32>(pos.xyz, 1.0);
    o.glow = pos.w;
    return o;
}

@fragment fn fsNet(i: NOut) -> @location(0) vec4<f32> {
    return vec4<f32>(vec3<f32>(0.90, 0.93, 0.98), clamp(0.44 + i.glow, 0.0, 0.95));
}

// ---- Trail, grass, confetti, flashes: squares that face the camera ----
struct POut { @builtin(position) clip: vec4<f32>, @location(0) col: vec4<f32> };

@vertex fn vsFx(@builtin(vertex_index) v: u32, @location(0) at: vec4<f32>, @location(1) col: vec4<f32>) -> POut {
    var corners = array<vec2<f32>, 6>(
        vec2<f32>(-1.0, -1.0), vec2<f32>(1.0, -1.0), vec2<f32>(1.0, 1.0),
        vec2<f32>(-1.0, -1.0), vec2<f32>(1.0, 1.0), vec2<f32>(-1.0, 1.0));
    var o: POut;
    var clip = F.vp * vec4<f32>(at.xyz, 1.0);
    let aspect = F.params.w / F.params.z;
    let k = F.ball.z;  // the lens
    let c = corners[v];
    clip.x += c.x * at.w * k * aspect;
    clip.y += c.y * at.w * k;
    o.clip = clip;
    o.col = col;
    return o;
}

@fragment fn fsFx(i: POut) -> @location(0) vec4<f32> { return i.col; }
