// Builds a player, about five heads tall: a loose shirt that flares at the
// hem, wide shorts, drawn hands, hair in locks. Faces +z, feet at y = 0.
import { Vector } from "rive/vector";
import { Hair, buildHair } from "./hair";
import { Mesh, Ring, pack } from "./mesh";
import { Look, Sleeve, Socks, Wrap } from "./kit";
import { clampf } from "./physics";
import { Shape } from "./roster";

// Bones. "Left" is the player's own left, +x.
export enum Bone {
    hips = 0, chest = 1, head = 2, armL = 3, foreL = 4, armR = 5, foreR = 6,
    thighL = 7, shinL = 8, footL = 9, thighR = 10, shinR = 11, footR = 12,
    upper = 13, handL = 14, handR = 15, // the ribs, which carry the head and the arms, and the hands
}

// Where each bone's joint sits at rest, x y z.
export const kRest: StaticArray<f32> = [
    0, 0.90, 0, 0, 1.06, 0, 0, 1.40, 0,
    0.168, 1.318, 0, 0.182, 1.068, 0, -0.168, 1.318, 0, -0.182, 1.068, 0,
    0.086, 0.885, 0, 0.088, 0.485, 0, 0.088, 0.085, 0,
    -0.086, 0.885, 0, -0.088, 0.485, 0, -0.088, 0.085, 0,
    0, 1.21, 0, 0.182, 0.828, 0, -0.182, 0.828, 0,
];
export const kParent: StaticArray<i32> = [-1, 0, 13, 13, 3, 13, 5, 0, 7, 8, 0, 10, 11, 1, 4, 6];
export const kHips: f32 = 0.90;
export const kAnkle: f32 = 0.085;
export const kThigh: f32 = 0.40;
export const kShin: f32 = 0.40;
export const kUpperArm: f32 = 0.25;
export const kForeArm: f32 = 0.30; // to the palm

// Palette slots.
const sSkin: i32 = 0;
const sShirt: i32 = 1;
const sTrim: i32 = 2;
const sShorts: i32 = 3;
const sSock: i32 = 4;
const sBoot: i32 = 5;
const sHand: i32 = 7;
const sArm: i32 = 8;   // skin
const sLeg: i32 = 12;  // skin
const sPlain: i32 = 13; // skin without a face on it
const sInner: i32 = 16; // the tight sleeve under a short one
const sTape: i32 = 17;
const sBand: i32 = 18;  // the top of a sock

function ring(x: f32, y: f32, z: f32, rx: f32, rz: f32, skin: u32, data: u32, fold: f32 = 0): Ring {
    return new Ring(Vector.xyz(x, y, z), Vector.xyz(rx, 0, 0), Vector.xyz(0, 0, rz), skin, data, fold);
}

export function buildBody(m: Mesh, hair: Hair, glove: bool, look: Look, shape: Shape = new Shape()): void {
    head(m, hair, shape);
    shirt(m);
    m.egg(Vector.xyz(0, 0.875, 0), 0.158, 0.110, 0.118, 16, 8, pack(0, 0, 255, 0), pack(sShorts, 4, 0, 0));
    for (let i = 0; i < 2; i++) {
        let s: f32 = i == 0 ? 1 : -1;
        arm(m, s, i, glove, look.sleeve, look.wrap == Wrap.both || look.wrap == (i == 0 ? Wrap.left : Wrap.right));
        if (look.trousers) {
            trouser(m, s, i);
        } else {
            leg(m, s, i, look.socks);
        }
    }
}

function shirt(m: Mesh): void {
    let d = pack(sShirt, 1, 0, 0);
    let trim = pack(sTrim, 1, 0, 0);
    let ribs = pack(Bone.upper, Bone.chest, 255, 0);
    let first = m.vertexCount;
    // The weights pass from bone to bone over a hand's breadth, so that the
    // back bends in a curve and not at a hinge.
    m.loft([
        ring(0, 1.418, -0.004, 0.066, 0.062, ribs, trim),
        ring(0, 1.398, -0.002, 0.080, 0.070, ribs, trim),
        ring(0, 1.392, 0, 0.090, 0.074, ribs, d),
        ring(0, 1.366, 0, 0.130, 0.088, ribs, d),
        ring(0, 1.330, 0, 0.170, 0.103, ribs, d),
        ring(0, 1.285, 0.002, 0.185, 0.114, pack(Bone.upper, Bone.chest, 242, 0), d),
        ring(0, 1.240, 0.003, 0.187, 0.119, pack(Bone.upper, Bone.chest, 185, 0), d),
        ring(0, 1.195, 0.004, 0.184, 0.122, pack(Bone.upper, Bone.chest, 108, 0), d, 0.01),
        ring(0, 1.150, 0.004, 0.180, 0.123, pack(Bone.chest, Bone.upper, 218, 6), d, 0.015),
        ring(0, 1.105, 0.003, 0.178, 0.123, pack(Bone.chest, Bone.hips, 205, 20), d, 0.02),
        ring(0, 1.060, 0.002, 0.178, 0.124, pack(Bone.chest, Bone.hips, 135, 40), d, 0.025),
        ring(0, 1.015, 0.001, 0.180, 0.126, pack(Bone.hips, Bone.chest, 185, 65), d, 0.03),
        ring(0, 0.965, 0, 0.187, 0.133, pack(Bone.hips, Bone.chest, 235, 100), d, 0.04),
        ring(0, 0.910, 0, 0.198, 0.148, pack(Bone.hips, Bone.chest, 255, 145), d, 0.05),
        ring(0, 0.840, 0, 0.213, 0.168, pack(Bone.hips, Bone.chest, 255, 210), d, 0.08),
        ring(0, 0.785, 0, 0.224, 0.180, pack(Bone.hips, Bone.chest, 255, 255), d, 0.10),
        ring(0, 0.790, 0, 0.208, 0.164, pack(Bone.hips, Bone.chest, 255, 255), d, 0.10),
    ], 26, true, false);
    // The cloth at the shoulders goes with the arms.
    for (let i = first; i < m.vertexCount; i++) {
        let p = m.position(i);
        let out = clampf((Mathf.abs(p.x) - 0.095) / 0.085, 0, 1);
        if (p.y > 1.262 && out > 0) {
            let high = clampf((p.y - 1.262) / 0.05, 0, 1);
            m.reskin(i, pack(Bone.upper, p.x > 0 ? Bone.armL : Bone.armR, <i32>(255 - 130 * out * out * high), 0));
        }
    }
}

function arm(m: Mesh, s: f32, side: i32, glove: bool, sleeve: Sleeve, taped: bool): void {
    let up = side == 0 ? Bone.armL : Bone.armR;
    let fore = side == 0 ? Bone.foreL : Bone.foreR;
    let part = 2 + side;
    let x = s * 0.168;
    let cloth = pack(sShirt, part, 0, 0);
    let trim = pack(sTrim, part, 0, 0);
    let rigid = pack(up, up, 255, 0);
    let skin = pack(sArm, part, 0, 0);
    let low = pack(fore, fore, 255, 0);
    let wrist = side == 0 ? Bone.handL : Bone.handR;
    let palm = pack(wrist, wrist, 255, 0);
    let ex = x + s * 0.014;
    let rings = [
        ring(x - s * 0.014, 1.368, 0, 0.026, 0.040, pack(up, Bone.upper, 120, 0), cloth),
        ring(x - s * 0.002, 1.346, 0, 0.054, 0.062, pack(up, Bone.upper, 170, 0), cloth),
        ring(x + s * 0.004, 1.290, 0, 0.066, 0.074, pack(up, Bone.upper, 235, 0), cloth),
    ];
    if (sleeve == Sleeve.long) {
        // It narrows to the cuff and gathers a little above it.
        rings.push(ring(x + s * 0.008, 1.210, 0, 0.066, 0.074, pack(up, up, 255, 25), cloth, 0.02));
        rings.push(ring(x + s * 0.011, 1.150, 0, 0.062, 0.069, pack(up, fore, 246, 25), cloth, 0.04));
        rings.push(ring(ex, 1.115, 0, 0.060, 0.066, pack(up, fore, 218, 25), cloth, 0.05));
        rings.push(ring(ex, 1.088, -0.001, 0.058, 0.065, pack(up, fore, 168, 20), cloth, 0.06));
        rings.push(ring(ex, 1.062, -0.002, 0.057, 0.064, pack(fore, up, 145, 20), cloth, 0.06));
        rings.push(ring(ex, 1.035, 0, 0.056, 0.062, pack(fore, up, 200, 20), cloth, 0.05));
        rings.push(ring(ex, 1.000, 0, 0.054, 0.060, pack(fore, up, 240, 25), cloth, 0.05));
        rings.push(ring(ex, 0.950, 0, 0.050, 0.055, pack(fore, fore, 255, 25), cloth, 0.06));
        rings.push(ring(ex, 0.912, 0, 0.047, 0.052, pack(fore, fore, 255, 20), cloth, 0.07));
        rings.push(ring(ex, 0.890, 0, 0.038, 0.043, low, cloth, 0.03));
        rings.push(ring(ex, 0.884, 0, 0.037, 0.042, low, trim));
        rings.push(ring(ex, 0.850, 0, 0.034, 0.039, pack(fore, wrist, 190, 0), trim));
        rings.push(ring(ex, 0.853, 0, 0.025, 0.029, pack(fore, wrist, 190, 0), trim));
    } else {
        rings.push(ring(x + s * 0.008, 1.210, 0, 0.071, 0.080, pack(up, up, 255, 40), cloth, 0.03));
        rings.push(ring(x + s * 0.011, 1.140, 0, 0.078, 0.087, pack(up, up, 255, 90), cloth, 0.06));
        rings.push(ring(x + s * 0.012, 1.108, 0, 0.081, 0.090, pack(up, up, 255, 110), trim, 0.06));
        rings.push(ring(x + s * 0.012, 1.092, 0, 0.082, 0.091, pack(up, up, 255, 115), trim, 0.06));
        rings.push(ring(x + s * 0.012, 1.096, 0, 0.070, 0.078, pack(up, up, 255, 115), trim, 0.06));
    }
    m.loft(rings, 16, true, false);
    if (sleeve == Sleeve.inner) {
        let tight = pack(sInner, part, 0, 0);
        m.loft([
            ring(x + s * 0.006, 1.200, 0, 0.044, 0.048, rigid, tight),
            ring(x + s * 0.011, 1.145, 0, 0.043, 0.047, pack(up, fore, 246, 0), tight),
            ring(ex, 1.115, 0, 0.042, 0.046, pack(up, fore, 218, 0), tight),
            ring(ex, 1.088, -0.001, 0.041, 0.046, pack(up, fore, 168, 0), tight),
            ring(ex, 1.062, -0.002, 0.041, 0.046, pack(fore, up, 145, 0), tight),
            ring(ex, 1.035, 0, 0.042, 0.047, pack(fore, up, 200, 0), tight),
            ring(ex, 1.005, 0.001, 0.0425, 0.048, pack(fore, up, 240, 0), tight),
            ring(ex, 0.965, 0.001, 0.041, 0.046, low, tight),
            ring(ex, 0.900, 0, 0.035, 0.038, low, tight),
            ring(ex, 0.852, 0, 0.0285, 0.033, pack(fore, wrist, 200, 0), tight),
            ring(ex, 0.854, 0, 0.022, 0.026, pack(fore, wrist, 200, 0), tight),
        ], 12, false, false);
    }
    if (taped) {
        // Tape round the wrist, over the cuff if there is one, and once round the palm.
        let tape = pack(sTape, part, 0, 0);
        let over: f32 = sleeve == Sleeve.long ? <f32>0.006 : sleeve == Sleeve.inner ? <f32>0.003 : 0;
        let top: f32 = sleeve == Sleeve.long ? <f32>0.900 : 0.918;
        m.loft([
            ring(ex, top - 0.004, 0, 0.026, 0.030, low, tape),
            ring(ex, top, 0, 0.0385 + over, 0.042 + over, low, tape),
            ring(ex, 0.886, 0, 0.0365 + over, 0.040 + over, low, tape),
            ring(ex, 0.858, 0, 0.0325 + over, 0.0365 + over, pack(fore, wrist, 215, 0), tape),
            ring(ex, 0.834, 0, 0.0295, 0.034, pack(fore, wrist, 128, 0), tape),
            ring(ex, 0.812, 0.002, 0.0275, 0.035, pack(wrist, fore, 235, 0), tape),
            ring(ex, 0.790, 0.006, 0.0265, 0.0435, palm, tape),
            ring(ex - s * 0.001, 0.768, 0.006, 0.0258, 0.0460, palm, tape),
            ring(ex - s * 0.001, 0.770, 0.006, 0.0180, 0.0380, palm, tape),
        ], 14, true, false);
    }
    m.loft([
        ring(x + s * 0.006, 1.200, 0, 0.040, 0.044, rigid, skin),
        ring(x + s * 0.011, 1.145, 0, 0.039, 0.043, pack(up, fore, 246, 0), skin),
        ring(ex, 1.115, 0, 0.038, 0.042, pack(up, fore, 218, 0), skin),
        ring(ex, 1.088, -0.001, 0.037, 0.042, pack(up, fore, 168, 0), skin),
        ring(ex, 1.062, -0.002, 0.037, 0.042, pack(fore, up, 145, 0), skin),
        ring(ex, 1.035, 0, 0.038, 0.043, pack(fore, up, 200, 0), skin),
        ring(ex, 1.005, 0.001, 0.0385, 0.044, pack(fore, up, 240, 0), skin),
        ring(ex, 0.965, 0.001, 0.037, 0.042, low, skin),
        ring(ex, 0.900, 0, 0.031, 0.034, low, skin),
        ring(ex, 0.860, 0, 0.026, 0.030, pack(fore, wrist, 220, 0), skin),
        ring(ex, 0.832, 0, 0.0235, 0.028, pack(fore, wrist, 128, 0), skin),
        ring(ex, 0.812, 0, 0.0230, 0.028, pack(wrist, fore, 230, 0), skin),
    ], 12, false, true);
    // Palm, four fingers and a thumb.
    let hand = pack(sHand, part, 0, 0);
    let g: f32 = glove ? 1.55 : 1;
    let y0: f32 = 0.825;
    if (glove) {
        m.loft([ring(ex, 0.868, 0, 0.034, 0.038, low, hand), ring(ex, 0.822, 0, 0.040, 0.044, palm, hand)], 12, true, true);
    }
    m.loft([
        ring(ex, y0, 0.002, 0.021 * g, 0.026 * g, palm, hand),
        ring(ex, y0 - 0.035 * g, 0.006, 0.022 * g, 0.040 * g, palm, hand),
        ring(ex - s * 0.002, y0 - 0.070 * g, 0.006, 0.021 * g, 0.043 * g, palm, hand),
        ring(ex - s * 0.004, y0 - 0.082 * g, 0.006, 0.018 * g, 0.041 * g, palm, hand),
    ], 12, true, true);
    for (let f = 0; f < 4; f++) {
        let z = 0.006 + (1.5 - <f32>f) * 0.0205 * g;
        let len: f32 = (f == 0 ? <f32>0.058 : f == 3 ? 0.046 : 0.066) * g;
        let y1 = y0 - 0.074 * g;
        let curl = 0.004 + 0.005 * <f32>f; // relaxed: the little finger most
        m.loft([
            ring(ex - s * 0.003, y1, z, 0.0125 * g, 0.0112 * g, palm, hand),
            ring(ex - s * (0.010 + curl * 0.4), y1 - len * 0.52, z, 0.0120 * g, 0.0108 * g, palm, hand),
            ring(ex - s * (0.021 + curl), y1 - len * 0.86, z, 0.0098 * g, 0.0090 * g, palm, hand),
            ring(ex - s * (0.027 + curl * 1.3), y1 - len * 0.92, z, 0.0045 * g, 0.0045 * g, palm, hand),
        ], 7, false, true);
    }
    m.loft([
        ring(ex - s * 0.004, y0 - 0.012 * g, 0.022 * g, 0.012 * g, 0.014 * g, palm, hand),
        ring(ex - s * 0.012, y0 - 0.042 * g, 0.046 * g, 0.0125 * g, 0.0135 * g, palm, hand),
        ring(ex - s * 0.018, y0 - 0.070 * g, 0.055 * g, 0.0105 * g, 0.0115 * g, palm, hand),
        ring(ex - s * 0.020, y0 - 0.082 * g, 0.056 * g, 0.0050 * g, 0.0050 * g, palm, hand),
    ], 8, true, true);
}

function leg(m: Mesh, s: f32, side: i32, socks: Socks): void {
    let thigh = side == 0 ? Bone.thighL : Bone.thighR;
    let shin = side == 0 ? Bone.shinL : Bone.shinR;
    let foot = side == 0 ? Bone.footL : Bone.footR;
    let part = 5 + side;
    let x = s * 0.086;
    let cloth = pack(sShorts, 9 + side, 0, 0);
    m.loft([
        ring(x, 0.930, 0, 0.070, 0.082, pack(Bone.hips, thigh, 210, 0), cloth),
        ring(x, 0.850, 0, 0.088, 0.102, pack(Bone.hips, thigh, 120, 0), cloth),
        ring(x + s * 0.004, 0.770, 0, 0.098, 0.114, pack(thigh, Bone.hips, 235, 20), cloth, 0.02),
        ring(x + s * 0.008, 0.670, 0, 0.107, 0.124, pack(thigh, thigh, 255, 60), cloth, 0.05),
        ring(x + s * 0.011, 0.590, 0, 0.115, 0.130, pack(thigh, thigh, 255, 100), cloth, 0.08),
        ring(x + s * 0.012, 0.560, 0, 0.118, 0.133, pack(thigh, thigh, 255, 110), cloth, 0.09),
        ring(x + s * 0.012, 0.565, 0, 0.102, 0.116, pack(thigh, thigh, 255, 110), cloth, 0.09),
    ], 20, false, false);
    let skin = pack(sLeg, part, 0, 0);
    let low = pack(shin, shin, 255, 0);
    m.loft([
        ring(x, 0.740, 0, 0.074, 0.080, pack(thigh, thigh, 255, 0), skin),
        ring(x + s * 0.001, 0.620, 0.003, 0.064, 0.070, pack(thigh, thigh, 255, 0), skin),
        ring(x + s * 0.002, 0.565, 0.005, 0.057, 0.062, pack(thigh, shin, 246, 0), skin),
        ring(x + s * 0.002, 0.532, 0.007, 0.054, 0.060, pack(thigh, shin, 212, 0), skin),
        ring(x + s * 0.002, 0.503, 0.008, 0.053, 0.060, pack(thigh, shin, 160, 0), skin),
        ring(x + s * 0.002, 0.474, 0.006, 0.051, 0.058, pack(shin, thigh, 150, 0), skin),
        ring(x + s * 0.003, 0.444, 0.001, 0.051, 0.057, pack(shin, thigh, 206, 0), skin),
        ring(x + s * 0.004, 0.405, -0.007, 0.053, 0.059, pack(shin, thigh, 244, 0), skin),
        ring(x + s * 0.004, 0.320, -0.014, 0.052, 0.059, low, skin),
        ring(x + s * 0.004, 0.255, -0.011, 0.045, 0.051, low, skin),
        ring(x + s * 0.003, 0.195, -0.006, 0.036, 0.040, low, skin),
        ring(x + s * 0.003, 0.145, -0.002, 0.033, 0.037, low, skin),
        ring(x + s * 0.003, 0.095, 0, 0.033, 0.037, low, skin),
    ], 14, false, true);
    let sock = pack(sSock, part, 0, 0);
    let band = pack(sBand, part, 0, 0);
    let sx = x + s * 0.003;
    let knit: Array<Ring> = [];
    if (socks == Socks.full) { // up to the knee
        let knee = pack(shin, thigh, 215, 0);
        knit.push(ring(sx, 0.434, 0, 0.046, 0.052, knee, band));
        knit.push(ring(sx, 0.438, 0, 0.058, 0.064, knee, band));
        knit.push(ring(sx, 0.404, -0.007, 0.060, 0.066, pack(shin, thigh, 244, 0), band));
        knit.push(ring(sx, 0.400, -0.007, 0.059, 0.065, pack(shin, thigh, 246, 0), sock));
        knit.push(ring(sx, 0.340, -0.012, 0.059, 0.066, low, sock));
        knit.push(ring(sx, 0.285, -0.011, 0.056, 0.062, low, sock));
    } else if (socks == Socks.medium) { // half way up the calf
        knit.push(ring(sx, 0.286, -0.011, 0.046, 0.052, low, band));
        knit.push(ring(sx, 0.290, -0.012, 0.057, 0.063, low, band));
        knit.push(ring(sx, 0.260, -0.010, 0.054, 0.060, low, band));
        knit.push(ring(sx, 0.256, -0.010, 0.053, 0.058, low, sock));
    } else { // just over the boot
        knit.push(ring(sx, 0.161, -0.002, 0.034, 0.038, low, band));
        knit.push(ring(sx, 0.165, -0.002, 0.044, 0.049, low, band));
        knit.push(ring(sx, 0.140, -0.001, 0.043, 0.048, low, band));
        knit.push(ring(sx, 0.137, -0.001, 0.042, 0.047, low, sock));
    }
    if (socks != Socks.short) {
        knit.push(ring(sx, 0.200, -0.005, 0.045, 0.050, low, sock));
        knit.push(ring(sx, 0.150, -0.002, 0.041, 0.046, low, sock));
    }
    knit.push(ring(sx, 0.090, 0, 0.041, 0.046, low, sock));
    m.loft(knit, 14, true, true);
    boot(m, side, sx, foot);
}

// A long leg of cloth, straight down to the shoe.
function trouser(m: Mesh, s: f32, side: i32): void {
    let thigh = side == 0 ? Bone.thighL : Bone.thighR;
    let shin = side == 0 ? Bone.shinL : Bone.shinR;
    let x = s * 0.086;
    let cloth = pack(sShorts, 9 + side, 0, 0);
    let low = pack(shin, shin, 255, 0);
    m.loft([
        ring(x, 0.930, 0, 0.070, 0.082, pack(Bone.hips, thigh, 210, 0), cloth),
        ring(x, 0.850, 0, 0.086, 0.100, pack(Bone.hips, thigh, 120, 0), cloth),
        ring(x, 0.770, 0, 0.088, 0.101, pack(thigh, Bone.hips, 235, 0), cloth),
        ring(x, 0.660, 0.002, 0.081, 0.092, pack(thigh, thigh, 255, 0), cloth),
        ring(x, 0.565, 0.004, 0.074, 0.083, pack(thigh, shin, 246, 0), cloth),
        ring(x, 0.503, 0.006, 0.071, 0.079, pack(thigh, shin, 160, 0), cloth),
        ring(x, 0.444, 0.002, 0.070, 0.077, pack(shin, thigh, 206, 0), cloth),
        ring(x, 0.360, -0.006, 0.069, 0.076, low, cloth),
        ring(x, 0.250, -0.006, 0.066, 0.074, low, cloth),
        ring(x, 0.150, 0, 0.065, 0.074, low, cloth, 0.04),
        ring(x, 0.070, 0.006, 0.066, 0.078, low, cloth, 0.06),
        ring(x, 0.074, 0.004, 0.050, 0.058, low, cloth),
    ], 18, false, true);
    boot(m, side, x + s * 0.003, side == 0 ? Bone.footL : Bone.footR);
}

function boot(m: Mesh, side: i32, sx: f32, foot: Bone): void {
    let boot = pack(sBoot, 7 + side, 0, 0);
    let f = pack(foot, foot, 255, 0);
    let zs: StaticArray<f32> = [-0.082, -0.070, -0.030, 0.030, 0.085, 0.130, 0.160, 0.174];
    let ys: StaticArray<f32> = [0.050, 0.056, 0.060, 0.056, 0.044, 0.036, 0.032, 0.028];
    let rx: StaticArray<f32> = [0.020, 0.038, 0.046, 0.046, 0.050, 0.048, 0.036, 0.014];
    let ry: StaticArray<f32> = [0.030, 0.052, 0.060, 0.056, 0.044, 0.035, 0.026, 0.012];
    let rings: Array<Ring> = [];
    for (let i = 0; i < 8; i++) {
        rings.push(new Ring(Vector.xyz(sx, ys[i], zs[i]), Vector.xyz(rx[i], 0, 0), Vector.xyz(0, ry[i], 0), f, boot));
    }
    m.loft(rings, 14, true, true);
}

// 1 at `at`, down to nothing `wide` away.
function bump(v: f32, at: f32, wide: f32): f32 {
    let t = clampf(1 - Mathf.abs(v - at) / wide, 0, 1);
    return t * t * (3 - 2 * t);
}

function head(m: Mesh, hair: Hair, shape: Shape): void {
    let skin = pack(Bone.head, Bone.head, 255, 0);
    let face = pack(sSkin, 0, 0, 0);
    let plain = pack(sPlain, 0, 0, 0);
    m.loft([
        ring(0, 1.500, -0.018, 0.050, 0.052, skin, plain),
        ring(0, 1.440, -0.014, 0.047, 0.049, pack(Bone.head, Bone.upper, 150, 0), plain),
        ring(0, 1.360, -0.006, 0.058, 0.056, pack(Bone.upper, Bone.upper, 255, 0), plain),
    ], 14, false, false);
    // A round skull that narrows to the chin, with a corner at the jaw.
    let rings: Array<Ring> = [];
    let first = m.vertexCount;
    let start = m.index.length;
    for (let i = 0; i <= 20; i++) {
        let y = Mathf.cos(<f32>i / 20 * Mathf.PI);
        let r: f32;
        if (y >= 0) {
            r = Mathf.sqrt(Mathf.max(1 - y * y, 0.0004));
        } else {
            r = Mathf.pow(Mathf.max(1 - Mathf.pow(-y, 2.6), 0.0004), 0.62) * (1 + y * 0.24);
        }
        let front: f32 = y < 0 ? y * y * 0.030 : 0;
        // Below the eyes the jaw is his own.
        let low = clampf(-y * 1.6, 0, 1);
        let tall = y < 0 ? 0.155 * (1 + shape.chin) : 0.155 * (1 + shape.crown);
        let wide = 1 + shape.jaw * low + shape.cheek * bump(y, -0.18, 0.24) + shape.temple * clampf(y * 1.5, 0, 1) + shape.square * bump(y, -0.80, 0.24);
        rings.push(ring(0, 1.565 + y * tall, front, 0.122 * r * wide, 0.132 * r * (1 + shape.jaw * 0.3 * low), skin, face));
    }
    m.loft(rings, 26, true, true);
    // What stands out of it: brow, cheekbones, lips, chin and the beard.
    for (let i = first; i < m.vertexCount; i++) {
        let p = m.position(i);
        let x = Mathf.abs(p.x) / 0.122;
        let y = (p.y - 1.565) / 0.155;
        let z = p.z / 0.132;
        if (z < 0) {
            continue;
        }
        let f = clampf(z * 1.6, 0, 1);
        let out = shape.brow * 0.007 * bump(y, 0.15, 0.13) * bump(x, 0.30, 0.42) * f
            - shape.brow * 0.004 * bump(y, -0.06, 0.12) * bump(x, 0.42, 0.22) * f
            + shape.bone * 0.007 * bump(y, -0.27, 0.13) * bump(x, 0.60, 0.22)
            - shape.bone * 0.006 * bump(y, -0.56, 0.16) * bump(x, 0.55, 0.20)
            + shape.lips * 0.007 * bump(y, -0.60, 0.11) * bump(x, 0, 0.24) * f
            + shape.point * 0.009 * bump(y, -0.90, 0.14) * bump(x, 0, 0.30) * f;
        let hairy = clampf((-0.40 + x * x * x * 0.52 - y) * 6, 0, 1) * (1 - 0.75 * bump(y, -0.60, 0.09) * bump(x, 0, 0.20));
        out += shape.beard * 0.012 * hairy;
        let down = shape.beard > 0.6 ? (shape.beard - 0.6) * 0.045 * bump(x, 0, 0.55) * clampf((-0.62 - y) * 3, 0, 1) : 0;
        let away = Vector.xyz(p.x, (p.y - 1.565) * 0.6, p.z).normalized();
        m.move(i, p + away * out - Vector.xyz(0, down, 0));
    }
    m.again(first, start);
    // The nose: bridge, tip and wings.
    let w = shape.nose;
    let far = 0.0045 * shape.beak;
    m.egg(Vector.xyz(0, 1.549, 0.1275 + far * 0.6), 0.0075 + 0.0015 * w, 0.028, 0.012 + far * 0.5, 7, 6, skin, plain);
    m.egg(Vector.xyz(0, 1.526 - 0.003 * shape.beak, 0.134 + far), 0.0105 * (0.5 + 0.5 * w), 0.0115, 0.013, 8, 6, skin, plain);
    m.egg(Vector.xyz(0.0085 * w, 1.522, 0.128), 0.0068 * w, 0.0085, 0.0095, 6, 5, skin, plain);
    m.egg(Vector.xyz(-0.0085 * w, 1.522, 0.128), 0.0068 * w, 0.0085, 0.0095, 6, 5, skin, plain);
    let ear = shape.ears;
    m.egg(Vector.xyz(0.119 + 0.003 * ear, 1.545, -0.006), 0.009 + 0.004 * ear, 0.031 * (0.6 + 0.4 * ear), 0.022, 7, 6, skin, plain);
    m.egg(Vector.xyz(-0.119 - 0.003 * ear, 1.545, -0.006), 0.009 + 0.004 * ear, 0.031 * (0.6 + 0.4 * ear), 0.022, 7, 6, skin, plain);

    buildHair(m, hair, skin, shape.volume);
}
