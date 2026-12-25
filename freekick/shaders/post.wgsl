// Ink lines round people and things, from ids and depth.
struct Post { size: vec4<f32>, depth: vec4<f32> };  // w, h, flash, line scale / near, far
@group(0) @binding(0) var<uniform> P: Post;
@group(0) @binding(1) var colorTex: texture_2d<f32>;
@group(0) @binding(2) var depthTex: texture_depth_2d;

@vertex fn vs(@builtin(vertex_index) v: u32) -> @builtin(position) vec4<f32> {
    var t = array<vec2<f32>, 3>(vec2<f32>(-1.0, -1.0), vec2<f32>(3.0, -1.0), vec2<f32>(-1.0, 3.0));
    return vec4<f32>(t[v], 0.0, 1.0);
}

fn far(p: vec2<i32>) -> f32 {
    let d = textureLoad(depthTex, p, 0);
    return P.depth.x * P.depth.y / (P.depth.y - d * (P.depth.y - P.depth.x));
}

fn body(id: f32) -> f32 { return floor((id - 40.0) / 16.0); }

@fragment fn fs(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
    let p = vec2<i32>(at.xy);
    let hi = vec2<i32>(P.size.xy) - 1;
    let me = textureLoad(colorTex, p, 0);
    let id = me.a * 255.0;
    var c = me.rgb;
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
                let ink = clamp(wide - far1 + 0.9, 0.0, 1.0);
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
    c *= 1.0 - dot(uv, uv) * 0.16;
    c = mix(c, vec3<f32>(1.0, 0.97, 0.86), P.size.z);
    return vec4<f32>(c, 1.0);
}
