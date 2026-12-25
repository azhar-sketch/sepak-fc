// Flattens the people, the ball and the goal onto the grass, seen from above.
struct Frame {
    vp: mat4x4<f32>,
    light: vec4<f32>,
    cam: vec4<f32>,
    params: vec4<f32>,
    region: vec4<f32>,
    bake: vec4<f32>,
    right: vec4<f32>,
    up: vec4<f32>,
    fwd: vec4<f32>,
};
@group(0) @binding(0) var<uniform> F: Frame;
struct Actor {
    bones: array<mat4x4<f32>, 16>,
    pal: array<vec4<f32>, 12>,
    info: vec4<f32>,
    sway: vec4<f32>,
};
@group(1) @binding(0) var<uniform> A: Actor;

fn drop(p: vec3<f32>) -> vec4<f32> {
    let g = p.xz - F.light.xz / F.light.y * max(p.y, 0.0);
    let c = (g - F.region.xy) / F.region.zw;
    // Row 0 of the texture is the smallest z.
    return vec4<f32>(c.x, -c.y, 0.5, 1.0);
}

@vertex fn vsActor(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                   @location(2) skin: vec4<u32>, @location(3) data: vec4<u32>) -> @builtin(position) vec4<f32> {
    let w = f32(skin.z) / 255.0;
    let p = vec4<f32>(pos, 1.0);
    return drop((A.bones[skin.x] * p).xyz * w + (A.bones[skin.y] * p).xyz * (1.0 - w));
}

@vertex fn vsSet(@location(0) pos: vec3<f32>, @location(1) nrm: vec3<f32>,
                 @location(2) col: vec4<f32>, @location(3) data: vec4<u32>) -> @builtin(position) vec4<f32> {
    return drop(pos);
}

@fragment fn fs() -> @location(0) vec4<f32> { return vec4<f32>(1.0, 1.0, 1.0, 1.0); }
