// Dark outlines from ids and depth, at the low resolution of the scene.
struct Post { size: vec4<f32>, depth: vec4<f32> };  // w, h, flash, pad / near, far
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

@fragment fn fs(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
    let p = vec2<i32>(at.xy);
    let hi = vec2<i32>(P.size.xy) - 1;
    let me = textureLoad(colorTex, p, 0);
    let id = me.a * 255.0;
    let z = far(p);
    var hard = 0.0;
    var soft = 0.0;
    // Two rings: the outer one only counts for things close to the camera,
    // so near figures get a thicker line than far ones.
    var offsets = array<vec2<i32>, 12>(
        vec2<i32>(1, 0), vec2<i32>(-1, 0), vec2<i32>(0, 1), vec2<i32>(0, -1),
        vec2<i32>(1, 1), vec2<i32>(-1, 1), vec2<i32>(1, -1), vec2<i32>(-1, -1),
        vec2<i32>(2, 0), vec2<i32>(-2, 0), vec2<i32>(0, 2), vec2<i32>(0, -2));
    for (var k = 0; k < 12; k++) {
        let q = clamp(p + offsets[k], vec2<i32>(0), hi);
        let idN = textureLoad(colorTex, q, 0).a * 255.0;
        if (abs(idN - id) < 0.5) { continue; }
        let zN = far(q);
        if (k >= 8 && zN > 15.0) { continue; }
        if (idN > 39.5) {
            // Someone in front of whatever this pixel shows.
            let sameBody = id > 39.5 && floor((id - 40.0) / 16.0) == floor((idN - 40.0) / 16.0);
            if (sameBody) {
                if (zN < z - 0.01 && k < 4) { soft = 1.0; }
            } else if (zN < z + 0.25) { hard = 1.0; }
        } else if (idN > 19.5) {
            if (zN < z - 0.12 && k < 4) { soft = 1.0; }
        } else if (idN > 1.5 && zN < z - 0.05 && k < 4 && idN < 10.0) { hard = 1.0; }
    }
    var c = me.rgb;
    c = mix(c, c * vec3<f32>(0.34, 0.31, 0.42), soft);
    c = mix(c, vec3<f32>(0.055, 0.045, 0.095), hard);
    // A touch of vignette, and the flash of a goal.
    let uv = at.xy / P.size.xy - 0.5;
    c *= 1.0 - dot(uv, uv) * 0.42;
    c = mix(c, vec3<f32>(1.0, 0.97, 0.86), P.size.z);
    return vec4<f32>(c, 1.0);
}
