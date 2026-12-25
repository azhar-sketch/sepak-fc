// What stands on the field besides the players: the goal, the townspeople who
// came to watch, and the blades of grass that move.
import { Vector } from "rive/vector";
import { Mesh, Ring, pack, rgb } from "./mesh";
import { kGoalHalf, kGoalHeight, kNetDepth, kNetTop, kPostRadius } from "./physics";

export const kFanStride: i32 = 28;
export const kTuftStride: i32 = 16;
const kFanRows: i32 = 4;
const kFansAcross: i32 = 58;
const kTufts: i32 = 7000;

// One goal, on the line z = 0 or turned round at the far end of a full pitch.
export function buildGoal(m: Mesh, other: bool, long: f32 = 72): void {
    let first = m.verts.length;
    let white = rgb(0xFBFAF2);
    let grey = rgb(0xB9C2CF);
    let frame = pack(0, 3, 0, 0);
    let x = kGoalHalf + kPostRadius;
    let h = kGoalHeight + kPostRadius;
    m.bar(Vector.xyz(-x, 0, 0), Vector.xyz(-x, h, 0), kPostRadius, 12, white, frame);
    m.bar(Vector.xyz(x, 0, 0), Vector.xyz(x, h, 0), kPostRadius, 12, white, frame);
    m.bar(Vector.xyz(-x - kPostRadius, h, 0), Vector.xyz(x + kPostRadius, h, 0), kPostRadius, 12, white, frame);
    for (let s = -1; s <= 1; s += 2) {
        let sx = <f32>s * x;
        m.bar(Vector.xyz(sx, h, 0), Vector.xyz(sx, h, -kNetTop), 0.028, 7, grey, frame);
        m.bar(Vector.xyz(sx, h, -kNetTop), Vector.xyz(sx, 0, -kNetDepth), 0.028, 7, grey, frame);
        m.bar(Vector.xyz(sx, 0.03, 0), Vector.xyz(sx, 0.03, -kNetDepth), 0.028, 7, grey, frame);
    }
    m.bar(Vector.xyz(-x, 0.03, -kNetDepth), Vector.xyz(x, 0.03, -kNetDepth), 0.028, 7, grey, frame);
    if (other) {
        for (let i = first; i < m.verts.length; i += 8) {
            m.verts[i] = reinterpret<u32>(-reinterpret<f32>(m.verts[i]));
            m.verts[i + 2] = reinterpret<u32>(long - reinterpret<f32>(m.verts[i + 2]));
            m.verts[i + 3] = reinterpret<u32>(-reinterpret<f32>(m.verts[i + 3]));
            m.verts[i + 5] = reinterpret<u32>(-reinterpret<f32>(m.verts[i + 5]));
        }
    }
}

// Returns how many indices to draw into the shadow map.
export function buildSet(m: Mesh): u32 {
    buildGoal(m, false);
    let goal = <u32>m.index.length;
    // The benches the back rows stand on.
    for (let r = 1; r < kFanRows; r++) {
        let z = rowZ(r) + 0.36;
        let y = rowY(r);
        m.quad(Vector.xyz(-17, y - 0.10, z), Vector.xyz(20, y - 0.10, z), Vector.xyz(20, y, z), Vector.xyz(-17, y, z), rgb(0xB97B4B), pack(1, 4, 0, 0));
        m.quad(Vector.xyz(-17, 0, z - 0.02), Vector.xyz(20, 0, z - 0.02), Vector.xyz(20, y - 0.10, z - 0.02), Vector.xyz(-17, y - 0.10, z - 0.02), rgb(0x3B3A44), pack(1, 4, 0, 0));
    }
    return goal;
}

function rowZ(r: i32): f32 {
    return -5.7 - <f32>r * 0.85;
}

function rowY(r: i32): f32 {
    return <f32>r * 0.40;
}

// One of the crowd, 1.65 m tall. skin.x is how far a vertex rises with the
// arms; the slot picks skin 0, shirt 1, hair 2 or trousers 3.
export function buildFan(m: Mesh): void {
    let shirt = pack(1, 0, 0, 0);
    let skin = pack(0, 0, 0, 0);
    let legs = pack(3, 0, 0, 0);
    for (let s = -1; s <= 1; s += 2) {
        let x = <f32>s * 0.085;
        m.loft([
            tube(x, 0.86, 0, 0.095, 0.10, 0, legs), tube(x, 0.45, 0, 0.070, 0.075, 0, legs), tube(x, 0.02, 0.01, 0.058, 0.09, 0, legs),
        ], 7, true, true);
    }
    m.loft([
        tube(0, 1.315, 0, 0.060, 0.055, 0, skin), tube(0, 1.285, 0, 0.13, 0.08, 0, shirt), tube(0, 1.245, 0, 0.180, 0.10, 0, shirt),
        tube(0, 1.05, 0, 0.176, 0.112, 0, shirt), tube(0, 0.86, 0, 0.180, 0.118, 0, shirt), tube(0, 0.74, 0, 0.196, 0.130, 0, shirt),
    ], 12, true, true);
    m.egg(Vector.xyz(0, 1.455, 0.012), 0.108, 0.142, 0.115, 12, 9, 0, skin);
    let hair = pack(2, 0, 0, 0);
    m.egg(Vector.xyz(0, 1.515, -0.022), 0.122, 0.112, 0.118, 12, 7, 0, hair);
    m.egg(Vector.xyz(0.03, 1.575, 0.045), 0.092, 0.045, 0.070, 8, 5, 0, hair);
    m.egg(Vector.xyz(-0.05, 1.560, 0.040), 0.070, 0.045, 0.065, 8, 5, 0, hair);
    for (let s = -1; s <= 1; s += 2) {
        let x = <f32>s * 0.205;
        m.loft([
            tube(x * 0.86, 1.265, 0, 0.040, 0.050, 0, shirt), tube(x * 0.97, 1.21, 0, 0.060, 0.066, pack(6, 0, 0, 0), shirt),
            tube(x * 1.10, 1.06, 0.01, 0.064, 0.068, pack(70, 0, 0, 0), shirt),
        ], 8, true, true);
        m.loft([
            tube(x * 1.08, 1.09, 0.01, 0.034, 0.036, pack(56, 0, 0, 0), skin), tube(x * 1.13, 0.98, 0.02, 0.034, 0.036, pack(118, 0, 0, 0), skin),
            tube(x * 1.12, 0.80, 0.06, 0.028, 0.030, pack(224, 0, 0, 0), skin), tube(x * 1.12, 0.75, 0.07, 0.036, 0.040, pack(242, 0, 0, 0), skin),
            tube(x * 1.12, 0.70, 0.08, 0.026, 0.032, pack(255, 0, 0, 0), skin),
        ], 7, false, true);
    }
}

function tube(x: f32, y: f32, z: f32, rx: f32, rz: f32, skin: u32, data: u32): Ring {
    return new Ring(Vector.xyz(x, y, z), Vector.xyz(rx, 0, 0), Vector.xyz(0, 0, rz), skin, data);
}

let seed: u32 = 77;

function random(): f32 {
    seed = seed * 1664525 + 1013904223;
    return <f32>((seed >> 8) & 0xFFFF) / 65536;
}

function pick(from: Array<u32>): u32 {
    return from[<i32>(random() * <f32>from.length) % from.length];
}

export function buildCrowd(): ArrayBuffer {
    let shirts: Array<u32> = [
        0x1F8F8C, 0x2BA79B, 0xF1583B, 0xF7B733, 0xF6E9CC, 0x33507E, 0xE98A55, 0xC8443F, 0x7FB7A4, 0xFFF6E0, 0x7A4B7A, 0xF2C968];
    let skins: Array<u32> = [0xF2BF94, 0xDB9C6A, 0xBD7C4E, 0x8F5A3A, 0xE7AE80, 0x6E4631];
    let hairs: Array<u32> = [0x241A1E, 0x3A2622, 0x5A3626, 0x1D1820, 0x8A5A34, 0x2C2430, 0xE9DFC8, 0x2F7F86];
    seed = 77;
    let bytes = new ArrayBuffer(kFanRows * kFansAcross * kFanStride);
    let at = changetype<usize>(bytes);
    for (let r = 0; r < kFanRows; r++) {
        for (let c = 0; c < kFansAcross; c++) {
            let x = 1.2 + (<f32>c - <f32>kFansAcross * 0.5 + (r % 2 == 0 ? <f32>0.5 : 0)) * 0.50 + (random() - 0.5) * 0.16;
            store<f32>(at, x);
            store<f32>(at, rowY(r), 4);
            store<f32>(at, rowZ(r) + (random() - 0.5) * 0.22, 8);
            store<f32>(at, random(), 12);
            store<u32>(at, rgb(pick(shirts)), 16);
            store<u32>(at, rgb(pick(skins)), 20);
            store<u32>(at, rgb(pick(hairs)), 24);
            at += kFanStride;
        }
    }
    return bytes;
}

// Blades spread evenly over the picture rather than over the field: x, z,
// height and a seed.
export function buildTufts(): ArrayBuffer {
    seed = 4177;
    let bytes = new ArrayBuffer(kTufts * kTuftStride);
    let at = changetype<usize>(bytes);
    let eyeX: f32 = -4.018;
    let eyeZ: f32 = 33.761;
    for (let i = 0; i < kTufts; i++) {
        let near: f32 = 1.0 / 5.0;
        let away: f32 = 1.0 / 42.0;
        let d = 1 / (away + (near - away) * Mathf.pow(random(), 1.35));
        let z = eyeZ - d;
        let x = eyeX + 0.118 * d + (random() * 2 - 1) * d * 0.345;
        // Tufts, not a carpet.
        let clump = Mathf.sin(x * 2.3 + Mathf.sin(z * 1.7) * 2) * Mathf.sin(z * 2.9 + Mathf.sin(x * 1.3) * 2);
        // The ball's spot is worn, and the painted lines stay readable.
        let dx = x + 2.6;
        let dz = z - 21.85;
        let worn = dx * dx + dz * dz < 0.10;
        let height: f32 = worn ? 0.03 : (0.055 + 0.085 * random()) * (0.75 + 0.5 * clump);
        store<f32>(at, x);
        store<f32>(at, z, 4);
        store<f32>(at, height, 8);
        store<f32>(at, random(), 12);
        at += kTuftStride;
    }
    return bytes;
}
