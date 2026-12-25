// Builds a player, about five heads tall: a loose shirt that flares at the
// hem, wide shorts, drawn hands, hair in locks. Faces +z, feet at y = 0.
import { Vector } from "rive/vector";
import { Mesh, Ring, pack } from "./mesh";

// Bones. "Left" is the player's own left, +x.
export enum Bone {
    hips = 0, chest = 1, head = 2, armL = 3, foreL = 4, armR = 5, foreR = 6,
    thighL = 7, shinL = 8, footL = 9, thighR = 10, shinR = 11, footR = 12,
}

// Where each bone's joint sits at rest, x y z.
export const kRest: StaticArray<f32> = [
    0, 0.90, 0, 0, 1.06, 0, 0, 1.40, 0,
    0.168, 1.318, 0, 0.182, 1.068, 0, -0.168, 1.318, 0, -0.182, 1.068, 0,
    0.086, 0.885, 0, 0.088, 0.485, 0, 0.088, 0.085, 0,
    -0.086, 0.885, 0, -0.088, 0.485, 0, -0.088, 0.085, 0,
];
export const kParent: StaticArray<i32> = [-1, 0, 1, 1, 3, 1, 5, 0, 7, 8, 0, 10, 11];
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
const sHair: i32 = 6;
const sHand: i32 = 7;
const sArm: i32 = 8;   // skin, or the keeper's long sleeve
const sLeg: i32 = 12;  // skin
const sPlain: i32 = 13; // skin without a face on it

export enum Hair { crop = 0, quiff = 1, curls = 2, buzz = 3, bun = 4, band = 5 }

function ring(x: f32, y: f32, z: f32, rx: f32, rz: f32, skin: u32, data: u32, fold: f32 = 0): Ring {
    return new Ring(Vector.xyz(x, y, z), Vector.xyz(rx, 0, 0), Vector.xyz(0, 0, rz), skin, data, fold);
}

export function buildBody(m: Mesh, hair: Hair, glove: bool): void {
    head(m, hair);
    shirt(m);
    m.egg(Vector.xyz(0, 0.875, 0), 0.158, 0.110, 0.118, 16, 8, pack(0, 0, 255, 0), pack(sShorts, 4, 0, 0));
    for (let i = 0; i < 2; i++) {
        let s: f32 = i == 0 ? 1 : -1;
        arm(m, s, i, glove);
        leg(m, s, i);
    }
}

function shirt(m: Mesh): void {
    let d = pack(sShirt, 1, 0, 0);
    let trim = pack(sTrim, 1, 0, 0);
    let chest = pack(Bone.chest, Bone.hips, 255, 0);
    m.loft([
        ring(0, 1.418, -0.004, 0.066, 0.062, chest, trim),
        ring(0, 1.398, -0.002, 0.080, 0.070, chest, trim),
        ring(0, 1.392, 0, 0.092, 0.074, chest, d),
        ring(0, 1.368, 0, 0.140, 0.088, chest, d),
        ring(0, 1.330, 0, 0.178, 0.104, chest, d),
        ring(0, 1.260, 0.002, 0.190, 0.118, chest, d),
        ring(0, 1.170, 0.004, 0.186, 0.124, chest, d, 0.01),
        ring(0, 1.080, 0.002, 0.182, 0.124, pack(Bone.chest, Bone.hips, 200, 20), d, 0.02),
        ring(0, 0.990, 0, 0.184, 0.128, pack(Bone.chest, Bone.hips, 110, 70), d, 0.03),
        ring(0, 0.910, 0, 0.192, 0.136, pack(Bone.hips, Bone.chest, 255, 140), d, 0.05),
        ring(0, 0.840, 0, 0.204, 0.148, pack(Bone.hips, Bone.chest, 255, 210), d, 0.08),
        ring(0, 0.785, 0, 0.214, 0.157, pack(Bone.hips, Bone.chest, 255, 255), d, 0.10),
        ring(0, 0.790, 0, 0.196, 0.140, pack(Bone.hips, Bone.chest, 255, 255), d, 0.10),
    ], 26, true, false);
}

function arm(m: Mesh, s: f32, side: i32, glove: bool): void {
    let up = side == 0 ? Bone.armL : Bone.armR;
    let fore = side == 0 ? Bone.foreL : Bone.foreR;
    let part = 2 + side;
    let x = s * 0.168;
    let cloth = pack(sShirt, part, 0, 0);
    let trim = pack(sTrim, part, 0, 0);
    let rigid = pack(up, up, 255, 0);
    m.loft([
        ring(x - s * 0.014, 1.372, 0, 0.026, 0.040, rigid, cloth),
        ring(x - s * 0.002, 1.350, 0, 0.054, 0.062, rigid, cloth),
        ring(x + s * 0.004, 1.290, 0, 0.066, 0.074, rigid, cloth),
        ring(x + s * 0.008, 1.210, 0, 0.071, 0.080, pack(up, up, 255, 40), cloth, 0.03),
        ring(x + s * 0.011, 1.140, 0, 0.078, 0.087, pack(up, up, 255, 90), cloth, 0.06),
        ring(x + s * 0.012, 1.108, 0, 0.081, 0.090, pack(up, up, 255, 110), trim, 0.06),
        ring(x + s * 0.012, 1.092, 0, 0.082, 0.091, pack(up, up, 255, 115), trim, 0.06),
        ring(x + s * 0.012, 1.096, 0, 0.070, 0.078, pack(up, up, 255, 115), trim, 0.06),
    ], 16, true, false);
    let skin = pack(sArm, part, 0, 0);
    let low = pack(fore, fore, 255, 0);
    let ex = x + s * 0.014;
    m.loft([
        ring(x + s * 0.006, 1.200, 0, 0.040, 0.043, rigid, skin),
        ring(x + s * 0.011, 1.120, 0, 0.039, 0.042, rigid, skin),
        ring(ex, 1.085, 0, 0.036, 0.039, pack(up, fore, 170, 0), skin),
        ring(ex, 1.050, 0, 0.036, 0.040, pack(fore, up, 170, 0), skin),
        ring(ex, 0.990, 0, 0.038, 0.042, low, skin),
        ring(ex, 0.900, 0, 0.031, 0.034, low, skin),
        ring(ex, 0.835, 0, 0.024, 0.028, low, skin),
        ring(ex, 0.815, 0, 0.023, 0.028, low, skin),
    ], 12, false, true);
    // Palm, four fingers and a thumb.
    let hand = pack(sHand, part, 0, 0);
    let g: f32 = glove ? 1.55 : 1;
    let y0: f32 = 0.825;
    if (glove) {
        m.loft([ring(ex, 0.868, 0, 0.034, 0.038, low, hand), ring(ex, 0.822, 0, 0.040, 0.044, low, hand)], 12, true, true);
    }
    m.loft([
        ring(ex, y0, 0.002, 0.021 * g, 0.026 * g, low, hand),
        ring(ex, y0 - 0.035 * g, 0.006, 0.022 * g, 0.040 * g, low, hand),
        ring(ex - s * 0.002, y0 - 0.070 * g, 0.006, 0.021 * g, 0.043 * g, low, hand),
        ring(ex - s * 0.004, y0 - 0.082 * g, 0.006, 0.018 * g, 0.041 * g, low, hand),
    ], 12, true, true);
    for (let f = 0; f < 4; f++) {
        let z = 0.006 + (1.5 - <f32>f) * 0.0205 * g;
        let len: f32 = (f == 0 ? <f32>0.058 : f == 3 ? 0.046 : 0.066) * g;
        let y1 = y0 - 0.074 * g;
        m.loft([
            ring(ex - s * 0.003, y1, z, 0.0125 * g, 0.0112 * g, low, hand),
            ring(ex - s * 0.007, y1 - len * 0.55, z, 0.0120 * g, 0.0108 * g, low, hand),
            ring(ex - s * 0.016, y1 - len * 0.92, z, 0.0098 * g, 0.0090 * g, low, hand),
            ring(ex - s * 0.019, y1 - len, z, 0.0045 * g, 0.0045 * g, low, hand),
        ], 7, false, true);
    }
    m.loft([
        ring(ex - s * 0.004, y0 - 0.012 * g, 0.022 * g, 0.012 * g, 0.014 * g, low, hand),
        ring(ex - s * 0.012, y0 - 0.042 * g, 0.046 * g, 0.0125 * g, 0.0135 * g, low, hand),
        ring(ex - s * 0.018, y0 - 0.070 * g, 0.055 * g, 0.0105 * g, 0.0115 * g, low, hand),
        ring(ex - s * 0.020, y0 - 0.082 * g, 0.056 * g, 0.0050 * g, 0.0050 * g, low, hand),
    ], 8, true, true);
}

function leg(m: Mesh, s: f32, side: i32): void {
    let thigh = side == 0 ? Bone.thighL : Bone.thighR;
    let shin = side == 0 ? Bone.shinL : Bone.shinR;
    let foot = side == 0 ? Bone.footL : Bone.footR;
    let part = 5 + side;
    let x = s * 0.086;
    let cloth = pack(sShorts, 9 + side, 0, 0);
    m.loft([
        ring(x, 0.930, 0, 0.074, 0.096, pack(Bone.hips, thigh, 210, 0), cloth),
        ring(x, 0.850, 0, 0.094, 0.120, pack(Bone.hips, thigh, 120, 0), cloth),
        ring(x + s * 0.004, 0.770, 0, 0.100, 0.122, pack(thigh, Bone.hips, 235, 20), cloth, 0.02),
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
        ring(x + s * 0.002, 0.540, 0.004, 0.055, 0.060, pack(thigh, thigh, 255, 0), skin),
        ring(x + s * 0.002, 0.505, 0.006, 0.053, 0.058, pack(thigh, shin, 175, 0), skin),
        ring(x + s * 0.002, 0.465, 0.004, 0.050, 0.054, pack(shin, thigh, 175, 0), skin),
        ring(x + s * 0.004, 0.400, -0.008, 0.053, 0.058, low, skin),
        ring(x + s * 0.004, 0.320, -0.012, 0.052, 0.058, low, skin),
    ], 14, false, true);
    let sock = pack(sSock, part, 0, 0);
    let sx = x + s * 0.003;
    m.loft([
        ring(sx, 0.348, -0.012, 0.050, 0.056, low, sock),
        ring(sx, 0.342, -0.012, 0.059, 0.065, low, sock),
        ring(sx, 0.290, -0.010, 0.058, 0.064, low, sock),
        ring(sx, 0.200, -0.005, 0.046, 0.050, low, sock),
        ring(sx, 0.150, -0.002, 0.042, 0.046, low, sock),
        ring(sx, 0.090, 0, 0.041, 0.046, low, sock),
    ], 14, true, true);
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

function head(m: Mesh, hair: Hair): void {
    let skin = pack(Bone.head, Bone.head, 255, 0);
    let face = pack(sSkin, 0, 0, 0);
    let plain = pack(sPlain, 0, 0, 0);
    m.loft([
        ring(0, 1.500, -0.018, 0.050, 0.052, skin, plain),
        ring(0, 1.440, -0.014, 0.047, 0.049, pack(Bone.head, Bone.chest, 170, 0), plain),
        ring(0, 1.360, -0.006, 0.058, 0.056, pack(Bone.chest, Bone.chest, 255, 0), plain),
    ], 14, false, false);
    // A round skull that narrows to the chin, with a corner at the jaw.
    let rings: Array<Ring> = [];
    for (let i = 0; i <= 16; i++) {
        let y = Mathf.cos(<f32>i / 16 * Mathf.PI);
        let r: f32;
        if (y >= 0) {
            r = Mathf.sqrt(Mathf.max(1 - y * y, 0.0004));
        } else {
            r = Mathf.pow(Mathf.max(1 - Mathf.pow(-y, 2.6), 0.0004), 0.62) * (1 + y * 0.24);
        }
        let front: f32 = y < 0 ? y * y * 0.030 : 0;
        rings.push(ring(0, 1.565 + y * 0.155, front, 0.122 * r, 0.132 * r, skin, face));
    }
    m.loft(rings, 22, true, true);
    m.egg(Vector.xyz(0, 1.528, 0.131), 0.013, 0.024, 0.018, 7, 6, skin, plain);
    m.egg(Vector.xyz(0.121, 1.545, -0.006), 0.013, 0.031, 0.022, 7, 6, skin, plain);
    m.egg(Vector.xyz(-0.121, 1.545, -0.006), 0.013, 0.031, 0.022, 7, 6, skin, plain);

    let h = pack(sHair, 11, 0, 0);
    switch (hair) {
        case Hair.crop:
            m.egg(Vector.xyz(0, 1.606, -0.022), 0.131, 0.126, 0.132, 18, 10, skin, h);
            m.egg(Vector.xyz(0, 1.545, -0.052), 0.108, 0.115, 0.098, 16, 9, skin, h);
            locks(m, 34, 0.105, 0.42, 0.046, 0.40, 5, skin, h);
            nape(m, 7, skin, h);
            break;
        case Hair.quiff:
            m.egg(Vector.xyz(0, 1.600, -0.024), 0.128, 0.124, 0.130, 18, 10, skin, h);
            m.egg(Vector.xyz(0, 1.545, -0.050), 0.108, 0.105, 0.096, 14, 8, skin, h);
            locks(m, 26, 0.080, 0.70, 0.044, -0.35, 9, skin, h);
            for (let i = 0; i < 5; i++) {
                let x = (<f32>i - 2) * 0.036;
                lock(m, Vector.xyz(x, 1.690, 0.062), Vector.xyz(x * 1.5 + 0.02, 1.775 - Mathf.abs(x) * 0.4, 0.120), Vector.xyz(x * 1.7 + 0.05, 1.770, 0.030), 0.036, skin, h);
            }
            break;
        case Hair.curls:
            m.egg(Vector.xyz(0, 1.604, -0.024), 0.130, 0.126, 0.130, 16, 9, skin, h);
            for (let i = 0; i < 34; i++) {
                let n = scalp(i, 34);
                if (n.z > 0.55 && n.y < 0.42) {
                    continue;
                }
                m.egg(Vector.xyz(n.x * 0.128, 1.606 + n.y * 0.126, -0.018 + n.z * 0.126), 0.040, 0.037, 0.040, 8, 6, skin, h);
            }
            break;
        case Hair.buzz:
            m.egg(Vector.xyz(0, 1.590, -0.014), 0.126, 0.137, 0.133, 18, 10, skin, h);
            break;
        case Hair.bun:
            m.egg(Vector.xyz(0, 1.602, -0.022), 0.129, 0.124, 0.131, 18, 10, skin, h);
            m.egg(Vector.xyz(0, 1.700, -0.095), 0.046, 0.044, 0.046, 11, 8, skin, h);
            m.egg(Vector.xyz(0, 1.550, -0.050), 0.108, 0.100, 0.096, 14, 8, skin, h);
            locks(m, 18, 0.050, 0.95, 0.036, 0.2, 3, skin, h);
            break;
        default:
            m.egg(Vector.xyz(0, 1.602, -0.026), 0.134, 0.128, 0.134, 18, 10, skin, h);
            m.egg(Vector.xyz(0, 1.540, -0.052), 0.112, 0.120, 0.100, 14, 8, skin, h);
            locks(m, 36, 0.120, 0.70, 0.046, 0.25, 7, skin, h);
            nape(m, 7, skin, h);
            let t = pack(sTrim, 12, 0, 0);
            m.loft([
                ring(0, 1.672, -0.006, 0.112, 0.116, skin, t), ring(0, 1.668, -0.006, 0.140, 0.146, skin, t),
                ring(0, 1.640, -0.006, 0.144, 0.150, skin, t), ring(0, 1.634, -0.006, 0.120, 0.124, skin, t),
            ], 20, false, false);
            break;
    }
}

// Points spread over the upper part of a ball.
function scalp(i: i32, n: i32): Vector {
    let y: f32 = 0.97 - 1.32 * (<f32>i + 0.5) / <f32>n;
    let r = Mathf.sqrt(Mathf.max(1 - y * y, 0));
    let a = <f32>i * 2.39996;
    return Vector.xyz(Mathf.cos(a) * r, y, Mathf.sin(a) * r);
}

// Pointed locks over the scalp. `fall` turns them down, `part` to a side.
function locks(m: Mesh, count: i32, length: f32, fall: f32, width: f32, part: f32, seed: i32, skin: u32, h: u32): void {
    for (let i = 0; i < count; i++) {
        let n = scalp(i, count);
        let wild = Mathf.sin(<f32>(i * seed) * 1.7);
        let front = n.z > 0.35;
        if (n.z > 0.62 && n.y < 0.34) {
            continue; // the face
        }
        let from = Vector.xyz(n.x * 0.118, 1.606 + n.y * 0.113, -0.020 + n.z * 0.118);
        let len = length * (0.85 + 0.35 * wild);
        // Over the brow the locks fall forward, elsewhere out and down.
        let way = Vector.xyz(n.x + part * 0.5 + wild * 0.18, n.y * 0.65 - fall * (1.05 - n.y) + (front ? <f32>0.05 : 0.22), n.z + (front ? <f32>0.55 : -0.25)).normalized();
        let tip = from + way * len + Vector.xyz(0, front ? -len * 0.45 : -len * 0.12, 0);
        let bend = from + n * (len * 0.55) + way * (len * 0.30);
        lock(m, from, bend, tip, width * (0.9 + 0.25 * wild), skin, h);
    }
}

// Short points down the neck.
function nape(m: Mesh, count: i32, skin: u32, h: u32): void {
    for (let i = 0; i < count; i++) {
        let a = (<f32>i / <f32>(count - 1) - 0.5) * 2.5;
        let from = Vector.xyz(Mathf.sin(a) * 0.092, 1.490, -0.045 - Mathf.cos(a) * 0.075);
        let tip = Vector.xyz(Mathf.sin(a) * 0.082, 1.405 + 0.016 * <f32>(i % 2), -0.040 - Mathf.cos(a) * 0.052);
        lock(m, from, Vector.lerp(from, tip, 0.5) + Vector.xyz(Mathf.sin(a) * 0.014, 0, -Mathf.cos(a) * 0.016), tip, 0.034, skin, h);
    }
}

// One lock, from its root by way of `bend` to a point.
function lock(m: Mesh, from: Vector, bend: Vector, tip: Vector, width: f32, skin: u32, h: u32): void {
    let rings: Array<Ring> = [];
    let steps = 5;
    for (let i = 0; i <= steps; i++) {
        let t = <f32>i / <f32>steps;
        let p = from * ((1 - t) * (1 - t)) + bend * (2 * t * (1 - t)) + tip * (t * t);
        let d = ((bend - from) * (2 * (1 - t)) + (tip - bend) * (2 * t)).normalized();
        let side = Mathf.abs(d.y) > 0.9 ? Vector.xyz(1, 0, 0) : Vector.xyz(0, 1, 0);
        let u = Vector.cross3(side, d).normalized();
        let v = Vector.cross3(d, u);
        let w = width * (1 - t * t * 0.96);
        rings.push(new Ring(p, u * w, v * (w * 0.55), skin, h));
    }
    m.loft(rings, 6, false, true);
}
