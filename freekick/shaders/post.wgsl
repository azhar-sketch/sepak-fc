// Ink lines round people and things, from ids and depth.
struct Post { size: vec4<f32>, depth: vec4<f32> };  // w, h, flash, line scale / near, far, focus, blur
@group(0) @binding(0) var<uniform> P: Post;
@group(0) @binding(1) var colorTex: texture_2d<f32>;
@group(0) @binding(2) var depthTex: texture_depth_2d;

struct Frame {
    vp: mat4x4<f32>,
    light: vec4<f32>,   // xyz towards the sun
    cam: vec4<f32>,     // xyz eye
    params: vec4<f32>,  // time, crowd excitement, canvas w, canvas h
    region: vec4<f32>,  // shadow map: centre x, centre z, half x, half z
    bake: vec4<f32>,    // z: pixels a metre covers at 1 m
    right: vec4<f32>,   // camera axes, scaled by the lens
    up: vec4<f32>,
    fwd: vec4<f32>,
};
@group(0) @binding(3) var<uniform> F: Frame;

@vertex fn vs(@builtin(vertex_index) v: u32) -> @builtin(position) vec4<f32> {
    var t = array<vec2<f32>, 3>(vec2<f32>(-1.0, -1.0), vec2<f32>(3.0, -1.0), vec2<f32>(-1.0, 3.0));
    return vec4<f32>(t[v], 0.0, 1.0);
}

fn far(p: vec2<i32>) -> f32 {
    let d = textureLoad(depthTex, p, 0);
    return P.depth.x * P.depth.y / (P.depth.y - d * (P.depth.y - P.depth.x));
}

// How far out of focus something `d` metres away is.
fn haze(d: f32) -> f32 { return smoothstep(1.2, 10.0, d - P.depth.z) * P.depth.w; }

// The same for a pixel; the painting has no depth, so its grass is worked out.
fn hazeAt(p: vec2<i32>) -> f32 {
    if (textureLoad(depthTex, p, 0) < 0.99999) { return haze(far(p)); }
    let ndc = vec2<f32>((f32(p.x) + 0.5) / P.size.x * 2.0 - 1.0, 1.0 - (f32(p.y) + 0.5) / P.size.y * 2.0);
    let ray = F.fwd.xyz + F.right.xyz * ndc.x + F.up.xyz * ndc.y;
    return haze(select(90.0, -F.cam.y / min(ray.y, -0.0001), ray.y < 0.0));
}

// What lies behind the focus melts into soft discs. Sharp things in front
// lend it no colour.
fn melt(p: vec2<i32>, hi: vec2<i32>, amount: f32, own: vec3<f32>) -> vec3<f32> {
    let radius = amount * P.size.y * 0.0085;
    var sum = own;
    var n = 1.0;
    let turn = fract(sin(dot(vec2<f32>(p), vec2<f32>(12.9898, 78.233))) * 43758.547) * 6.283;
    for (var k = 0; k < 18; k++) {
        let r = sqrt((f32(k) + 0.5) / 18.0) * radius;
        let a = f32(k) * 2.39996 + turn;
        let q = clamp(p + vec2<i32>(round(vec2<f32>(cos(a), sin(a)) * r)), vec2<i32>(0), hi);
        let w = step(0.12, hazeAt(q));
        let c = textureLoad(colorTex, q, 0).rgb;
        // Bright spots glow through.
        let light = w * (1.0 + 2.0 * smoothstep(0.75, 1.0, dot(c, vec3<f32>(0.3, 0.6, 0.1))));
        sum += c * light;
        n += light;
    }
    return sum / n;
}

fn body(id: f32) -> f32 { return floor((id - 40.0) / 16.0); }

@fragment fn fs(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
    let p = vec2<i32>(at.xy);
    let hi = vec2<i32>(P.size.xy) - 1;
    let me = textureLoad(colorTex, p, 0);
    let id = me.a * 255.0;
    var c = me.rgb;
    if (P.depth.w > 0.0) {
        let soft = hazeAt(p);
        if (soft > 0.02) { c = melt(p, hi, soft, c); }
    }
    let r = P.size.w;   // half the widest line, in pixels
    // Most of the picture is painting with nobody near it.
    let q0 = textureLoad(colorTex, clamp(p + vec2<i32>(vec2<f32>(r, r)), vec2<i32>(0), hi), 0).a * 255.0;
    let q1 = textureLoad(colorTex, clamp(p + vec2<i32>(vec2<f32>(-r, r)), vec2<i32>(0), hi), 0).a * 255.0;
    let q2 = textureLoad(colorTex, clamp(p + vec2<i32>(vec2<f32>(r, -r)), vec2<i32>(0), hi), 0).a * 255.0;
    let q3 = textureLoad(colorTex, clamp(p + vec2<i32>(vec2<f32>(-r, -r)), vec2<i32>(0), hi), 0).a * 255.0;
    let quiet = max(max(abs(q0 - id), abs(q1 - id)), max(abs(q2 - id), abs(q3 - id))) < 0.5;
    if (!(quiet && id < 1.5)) {
        let z = far(p);
        var hard = 0.0;
        var soft = 0.0;
        var dirs = array<vec2<f32>, 8>(
            vec2<f32>(1.0, 0.0), vec2<f32>(-1.0, 0.0), vec2<f32>(0.0, 1.0), vec2<f32>(0.0, -1.0),
            vec2<f32>(0.71, 0.71), vec2<f32>(-0.71, 0.71), vec2<f32>(0.71, -0.71), vec2<f32>(-0.71, -0.71));
        // The pen presses harder in some places than in others.
        let press = 0.80 + 0.25 * sin(at.x * 0.045 + at.y * 0.031) + 0.15 * sin(at.y * 0.11 - at.x * 0.07);
        for (var ring = 1; ring <= 3; ring++) {
            let far1 = f32(ring) * r / 3.0;
            for (var k = 0; k < 8; k++) {
                let step1 = dirs[k] * max(far1, 1.0);
                let q = clamp(p + vec2<i32>(round(step1)), vec2<i32>(0), hi);
                let idN = textureLoad(colorTex, q, 0).a * 255.0;
                if (abs(idN - id) < 0.5 || idN < 2.5) { continue; }
                let zN = far(q);
                // Lines thin out with distance.
                let wide = r * clamp(12.5 / zN, 0.34, 1.0) * press;
                if (far1 > wide + 0.5) { continue; }
                let ink = clamp(wide - far1 + 0.9, 0.0, 1.0) * (1.0 - min(haze(zN) * 1.15, 1.0));
                if (idN > 39.5) {
                    if (id > 39.5 && body(id) == body(idN)) {
                        if (zN < z - 0.004 && far1 <= wide * 0.75 + 0.2) { soft = max(soft, ink); }
                    } else if (zN < z + select(0.25, 0.0, id > 0.5 && id < 1.5)) { hard = max(hard, ink); }
                } else if (idN > 19.5) {
                    if (zN < z - 0.10) { hard = max(hard, ink * 0.75); }
                } else if (zN < z - 0.05) { hard = max(hard, ink * 0.8); }
            }
        }
        c = mix(c, c * vec3<f32>(0.24, 0.17, 0.24), soft * 0.92);
        c = mix(c, vec3<f32>(0.115, 0.065, 0.105), hard * 0.94);
    }
    // The flash of a goal, and light falling off towards the corners.
    let uv = at.xy / P.size.xy - 0.5;
    c *= 1.0 - dot(uv, uv) * (0.16 + 0.42 * P.depth.w);
    c = mix(c, vec3<f32>(1.0, 0.97, 0.86), P.size.z);
    return vec4<f32>(c, 1.0);
}

// ---- Trail, grass, confetti, stars: small shapes that face the camera,
// laid over the ink ----
struct POut { @builtin(position) clip: vec4<f32>, @location(0) col: vec4<f32>, @location(1) uv: vec2<f32>, @location(2) @interpolate(flat) kind: f32, @location(3) away: f32 };

// `at.w` holds the size; whole metres on top of it pick the shape:
// 0 soft dot, 1 leaf that spins, 2 four pointed star.
@vertex fn vsFx(@builtin(vertex_index) v: u32, @location(0) at: vec4<f32>, @location(1) col: vec4<f32>) -> POut {
    var corners = array<vec2<f32>, 6>(
        vec2<f32>(-1.0, -1.0), vec2<f32>(1.0, -1.0), vec2<f32>(1.0, 1.0),
        vec2<f32>(-1.0, -1.0), vec2<f32>(1.0, 1.0), vec2<f32>(-1.0, 1.0));
    let kind = floor(at.w);
    let size = at.w - kind;
    let q = corners[v];
    var r = q * size;
    if (kind == 1.0) {
        let a = F.params.x * 6.0 + at.x * 9.0 + at.z * 5.0;
        r = vec2<f32>(q.x * cos(a) - q.y * sin(a) * 0.45, q.x * sin(a) + q.y * cos(a) * 0.45) * size;
    }
    var o: POut;
    let c = F.vp * vec4<f32>(at.xyz, 1.0);
    let half = F.params.zw * 0.5;
    o.clip = vec4<f32>(c.xy + r * F.bake.z / half, c.zw);
    o.col = col;
    o.uv = q;
    o.kind = kind;
    o.away = c.w;
    return o;
}

@fragment fn fsFx(i: POut) -> @location(0) vec4<f32> {
    // Behind something: the depth of the scene decides, as this pass has none.
    let behind = far(vec2<i32>(i.clip.xy)) < i.away - 0.06;
    var a = select(i.col.a, 0.0, behind);
    let d = length(i.uv);
    if (i.kind < 0.5) { a *= smoothstep(1.0, 0.72, d); }
    else if (i.kind < 1.5) { a *= step(d, 1.0); }
    else { a *= step(sqrt(abs(i.uv.x)) + sqrt(abs(i.uv.y)), 1.0); }
    return vec4<f32>(i.col.rgb, a);
}
