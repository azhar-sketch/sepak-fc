// Haircuts, built on a head whose skull is an egg around (0, 1.565, 0).
import { Vector } from "rive/vector";
import { Mesh, Ring, pack } from "./mesh";

export enum Hair {
    crop = 0, fade = 1, curly = 2, mullet = 3, braids = 4, curtains = 5, knot = 6, line = 7, locs = 8, hawk = 9,
    afro = 10, tail = 11,
    // Seen on the players of roster.as.
    buzz = 12, twists = 13, slick = 14, side = 15, bun = 16, fringe = 17, waves = 18,
}
export const kHairNames: Array<string> = [
    "Messy crop", "Textured fade", "Curly taper", "Mullet", "Braids", "Curtains", "Top knot", "Blond buzz", "Locs", "Faux hawk",
];
// Each cut's own colour, and that of its light ends.
export const kHairColors: StaticArray<u32> = [
    0x3A2320, 0x2A1D22, 0x4B2D20, 0x5E3B24, 0x211A20, 0x2D2536, 0x6E3D24, 0xEAD7A0, 0x2C1C1E, 0x232536, 0x1E1820, 0x2A2030,
];
export const kHairLights: StaticArray<u32> = [
    0x3A2320, 0x4A3432, 0xA9703E, 0xC4924F, 0xF0B63C, 0x4A3D58, 0x8F5533, 0xEAD7A0, 0xD8983C, 0x2FA6A6, 0x1E1820, 0x2A2030,
];

const sTrim: i32 = 2;
const sHair: i32 = 6;
const sLight: i32 = 10; // the light ends
const sFade: i32 = 14;  // shaved: skin at the ears, hair higher up
const sLine: i32 = 15;  // a buzz cut with a line shaved in

// `volume` is for some of the cuts: how far the hair stands off the head.
export function buildHair(m: Mesh, cut: Hair, skin: u32, volume: f32 = 1): void {
    let h = pack(sHair, 11, 0, 0);
    let l = pack(sLight, 11, 0, 0);
    let fade = pack(sFade, 11, 0, 0);
    if (cut != Hair.crop && cut != Hair.waves && cut != Hair.bun && cut != Hair.tail && cut != Hair.line && cut != Hair.afro) {
        m.egg(Vector.xyz(0, 1.588, -0.014), 0.126, 0.136, 0.133, 18, 10, skin, fade);
    }
    switch (cut) {
        case Hair.crop:
            cap(m, skin, h);
            locks(m, 34, 0.105 * volume, 0.42, 0.046, 0.40, 5, skin, h);
            nape(m, 7, 1.405, skin, h);
            break;
        case Hair.fade:
            m.egg(Vector.xyz(0, 1.652, -0.010), 0.115, 0.090, 0.122, 18, 9, skin, h);
            for (let i = 0; i < 46; i++) {
                let n = scalp(i, 92);
                let wild = Mathf.sin(<f32>i * 8.7);
                let from = on(n, -0.004);
                let way = Vector.xyz(n.x * 0.55 + wild * 0.45, 0.62 + 0.2 * wild, n.z * 0.35 + 0.55).normalized();
                let tip = from + way * (0.070 + 0.018 * wild);
                lock(m, from, from + Vector.xyz(n.x * 0.02, 0.050, 0), tip, 0.036, skin, i % 4 == 0 ? l : h);
            }
            break;
        case Hair.curly:
            m.egg(Vector.xyz(0, 1.660, -0.012), 0.116, 0.092, 0.122, 16, 9, skin, h);
            for (let i = 0; i < 52; i++) {
                let n = scalp(i, 92);
                let r = (0.029 + 0.007 * Mathf.sin(<f32>i * 5.1)) * (0.4 + 0.6 * volume);
                let p = on(n, 0.012 * volume) + Vector.xyz(0, 0.026 * Mathf.max(n.y, 0) * (volume * 2 - 1), 0);
                m.egg(p, r, r * 0.92, r, 8, 6, skin, i % 5 == 2 ? l : h);
            }
            break;
        case Hair.mullet:
            m.egg(Vector.xyz(0, 1.648, -0.014), 0.118, 0.090, 0.124, 18, 9, skin, h);
            for (let i = 0; i < 40; i++) {
                let n = scalp(i, 88);
                let wild = Mathf.sin(<f32>i * 6.3);
                let from = on(n, -0.004);
                let front: f32 = n.z > 0.2 ? 0.5 : -0.4;
                let tip = from + Vector.xyz(n.x * 0.7 + wild * 0.4, 0.40 + 0.3 * wild, front).normalized() * 0.085;
                lock(m, from, from + Vector.xyz(n.x * 0.03, 0.050, front * 0.04), tip, 0.040, skin, i % 5 == 0 ? l : h);
            }
            // Long at the back in layers, each flicked out at the ends.
            for (let row = 0; row < 4; row++) {
                let many = 8 - row % 2;
                for (let i = 0; i < many; i++) {
                    let a = (<f32>i / <f32>(many - 1) - 0.5) * (2.2 - <f32>row * 0.12);
                    let wild = Mathf.sin(<f32>(row * 8 + i) * 2.9);
                    let x = Mathf.sin(a);
                    let z = -Mathf.cos(a);
                    let top = 1.545 + <f32>row * 0.042;
                    let low = 1.372 + <f32>row * 0.048 + 0.022 * wild + 0.020 * x * x;
                    lock(m, Vector.xyz(x * 0.104, top, -0.010 + z * 0.108), Vector.xyz(x * 0.112, low + 0.030, -0.014 + z * 0.112),
                        Vector.xyz(x * 0.150 + wild * 0.022, low, -0.020 + z * (0.158 + 0.012 * wild)), 0.046, skin, (i * 3 + row) % 7 == 1 ? l : h);
                }
            }
            break;
        case Hair.braids:
            m.egg(Vector.xyz(0, 1.594, -0.016), 0.126, 0.134, 0.131, 18, 10, skin, h);
            for (let i = 0; i < 7; i++) {
                // Tight to the skull from the brow to the nape, then loose.
                let side = (<f32>i - 3) / 3;
                let way: Array<Vector> = [];
                for (let k = 0; k <= 9; k++) {
                    let a = 1.05 - <f32>k / 9 * 2.95;
                    let w = Mathf.sqrt(1 - side * side * 0.62);
                    way.push(Vector.xyz(side * (0.104 - 0.030 * smooth(<f32>k / 9)), 1.592 + Mathf.cos(a) * 0.140 * w, -0.016 + Mathf.sin(a) * 0.134 * w));
                }
                let last = way[9];
                for (let k = 1; k <= 5; k++) {
                    way.push(last + Vector.xyz(side * 0.006 * <f32>k, -0.040 * <f32>k, -0.004 * <f32>k));
                }
                rope(m, way, 0.021, 26, skin, h, l, 0.93);
            }
            break;
        case Hair.curtains:
            m.egg(Vector.xyz(0, 1.632, -0.020), 0.127, 0.104, 0.128, 18, 10, skin, h);
            for (let s = -1; s <= 1; s += 2) {
                let x = <f32>s;
                // From a middle parting, up and over to the ears.
                for (let i = 0; i < 10; i++) {
                    let t = <f32>i / 9;
                    let z = 0.098 - t * 0.205;
                    let up = 1.722 - Mathf.abs(t - 0.45) * 0.055;
                    let low = 1.572 - t * 0.030 + 0.010 * <f32>(i % 2);
                    lock(m, Vector.xyz(x * 0.004, up, z), Vector.xyz(x * 0.125, up + 0.050, z + 0.020 * (1 - t)),
                        Vector.xyz(x * (0.112 + 0.034 * Mathf.sin(t * 2.6 + 0.35)), low, z * 1.02 + 0.016 * (1 - t)), 0.044, skin, i % 4 == 1 ? l : h);
                }
            }
            for (let i = 0; i < 11; i++) {
                let a = (<f32>i / 10 - 0.5) * 2.5;
                let x = Mathf.sin(a);
                let z = -Mathf.cos(a);
                lock(m, Vector.xyz(x * 0.030, 1.715, -0.050), Vector.xyz(x * 0.140, 1.690, -0.020 + z * 0.150),
                    Vector.xyz(x * 0.126, 1.535 + 0.010 * <f32>(i % 2), -0.018 + z * 0.134), 0.046, skin, i % 4 == 2 ? l : h);
            }
            break;
        case Hair.knot:
            m.egg(Vector.xyz(0, 1.636, -0.018), 0.118, 0.096, 0.124, 18, 10, skin, h);
            let knot = Vector.xyz(0, 1.728, -0.088);
            for (let i = 0; i < 15; i++) {
                // Combed back into the knot from all round.
                let a = <f32>i / 15 * Mathf.PI * 2;
                let from = Vector.xyz(Mathf.sin(a) * 0.112, 1.640, -0.014 + Mathf.cos(a) * 0.118);
                let mid = Vector.xyz(Mathf.sin(a) * 0.092, 1.735, -0.040 + Mathf.cos(a) * 0.082);
                lock(m, from, mid, knot, 0.038, skin, i % 4 == 1 ? l : h);
            }
            m.egg(knot + Vector.xyz(0, 0.038, -0.018), 0.052, 0.046, 0.050, 12, 8, skin, h);
            m.egg(knot + Vector.xyz(0.012, 0.066, -0.006), 0.034, 0.026, 0.034, 10, 6, skin, l);
            m.egg(knot + Vector.xyz(0, 0.006, -0.008), 0.038, 0.013, 0.038, 12, 5, skin, pack(sTrim, 12, 0, 0));
            break;
        case Hair.line:
            m.egg(Vector.xyz(0, 1.590, -0.014), 0.126, 0.137, 0.133, 22, 12, skin, pack(sLine, 11, 0, 0));
            break;
        case Hair.locs:
            m.egg(Vector.xyz(0, 1.636, -0.016), 0.120, 0.098, 0.126, 16, 9, skin, h);
            for (let i = 0; i < 38; i++) {
                let n = scalp(i, 74);
                let wild = Mathf.sin(<f32>i * 4.9);
                let from = on(n, -0.006);
                let flat = Mathf.sqrt(n.x * n.x + n.z * n.z) + 0.01;
                let ox = n.x / flat;
                let oz = n.z / flat;
                let drop: f32 = oz > 0.5 ? 0.060 : 0.150 + 0.030 * wild;
                let bend = from + Vector.xyz(ox * 0.070, 0.062 + 0.012 * wild, oz * 0.066);
                let tip = Vector.xyz(ox * (0.158 + 0.012 * wild), Mathf.min(from.y, 1.690) - drop, -0.016 + oz * (0.164 + 0.012 * wild));
                let way: Array<Vector> = [];
                for (let k = 0; k <= 6; k++) {
                    let t = <f32>k / 6;
                    way.push(from * ((1 - t) * (1 - t)) + bend * (2 * t * (1 - t)) + tip * (t * t));
                }
                rope(m, way, 0.018, 10, skin, h, l, i % 3 == 0 ? <f32>0.70 : 0.86);
            }
            break;
        case Hair.hawk:
            for (let k = 0; k < 13; k++) {
                let a = 1.02 - <f32>k / 12 * 2.75; // brow to nape
                let tall = 0.118 - 0.066 * smooth((<f32>k - 3) / 9);
                for (let j = -1; j <= 1; j++) {
                    let x = <f32>j * 0.036;
                    let wild = Mathf.sin(<f32>(k * 3 + j) * 3.7);
                    let c = Mathf.cos(a);
                    let s = Mathf.sin(a);
                    let from = Vector.xyz(x, 1.588 + c * 0.126, -0.014 + s * 0.122);
                    let out = Vector.xyz(x * 2.2 + wild * 0.12, c + 0.15, s + (k < 4 ? <f32>0.10 : -0.22)).normalized();
                    let tip = from + out * (tall * (j == 0 ? <f32>1.15 : 0.92) + 0.012 * wild);
                    lock(m, from, from + Vector.xyz(x * 0.4, c * 0.050, s * 0.050), tip, 0.034, skin, (j == 0 && k % 3 != 1) ? l : h);
                }
            }
            m.egg(Vector.xyz(0, 1.622, -0.018), 0.070, 0.116, 0.126, 14, 10, skin, h);
            break;
        case Hair.afro:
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
            m.egg(Vector.xyz(0, 1.606, -0.014), 0.1235, 0.122, 0.1305, 20, 11, skin, fade);
            break;
        case Hair.twists:
            m.egg(Vector.xyz(0, 1.650, -0.012), 0.116, 0.088, 0.122, 16, 9, skin, h);
            for (let i = 0; i < 46; i++) {
                let n = scalp(i, 84);
                let wild = Mathf.sin(<f32>i * 5.3);
                let from = on(n, -0.006);
                let out = Vector.xyz(n.x * 0.9 + wild * 0.35, 0.55 + 0.25 * wild, n.z * 0.8 + 0.20 * Mathf.cos(<f32>i * 3.1)).normalized();
                let long = (0.060 + 0.012 * wild) * volume;
                let way: Array<Vector> = [];
                for (let k = 0; k <= 4; k++) {
                    let t = <f32>k / 4;
                    way.push(from + out * (long * t) + n * (0.018 * t) - Vector.xyz(0, 0.030 * volume * t * t, 0));
                }
                rope(m, way, 0.0165, 6, skin, h, l, 0.62);
            }
            break;
        case Hair.slick:
            // Combed up from the brow and back over the top.
            m.egg(Vector.xyz(0, 1.646, -0.016), 0.115, 0.088, 0.123, 18, 9, skin, h);
            for (let row = 0; row < 5; row++) {
                for (let i = 0; i < 9; i++) {
                    let x = (<f32>i - 4) / 4;
                    let wild = Mathf.sin(<f32>(row * 9 + i) * 4.1);
                    let z = 0.088 - <f32>row * 0.045 - x * x * 0.030;
                    let top = 1.704 - x * x * 0.036 - <f32>row * 0.004;
                    let rise = (row == 0 ? <f32>0.062 : 0.036) * volume * (1 - x * x * 0.4);
                    let from = Vector.xyz(x * 0.082, top - (row == 0 ? <f32>0.030 : 0.010), z + (row == 0 ? <f32>0.004 : 0));
                    lock(m, from, Vector.xyz(x * 0.092 + 0.008, top + rise, z - 0.006),
                        Vector.xyz(x * 0.094 + 0.014 + wild * 0.008, top + rise * 0.30, z - 0.096 - 0.012 * wild), 0.034, skin, (row * 2 + i) % 4 == 1 ? l : h);
                }
            }
            break;
        case Hair.side:
            // Parted on his left, swept over to the right.
            m.egg(Vector.xyz(0, 1.644, -0.017), 0.117, 0.091, 0.124, 18, 10, skin, h);
            for (let row = 0; row < 6; row++) {
                let z = 0.090 - <f32>row * 0.038;
                let back = <f32>row * 0.004;
                let front: f32 = row == 0 ? 1 : 0;
                for (let i = 0; i < 7; i++) {
                    let t = <f32>i / 6;
                    let wild = Mathf.sin(<f32>(row * 7 + i) * 3.3);
                    let x0 = 0.066 - t * 0.120;
                    let x1 = Mathf.max(x0 - 0.092, -0.110 - 0.004 * wild);
                    let y0 = 1.706 - x0 * x0 * 5 - back - 0.016 * front;
                    let y1 = 1.708 - x1 * x1 * 5 - back + 0.006 * wild;
                    let zz = z - front * x0 * x0 * 5;
                    lock(m, Vector.xyz(x0, y0, zz),
                        Vector.xyz(x0 * 0.62 + x1 * 0.38, (y0 + y1) * 0.5 + (0.034 + 0.018 * front) * volume, zz + 0.006 * front),
                        Vector.xyz(x1, y1, zz - 0.022 - front * x1 * x1 * 2), 0.036, skin, (row + i * 2) % 5 == 1 ? l : h);
                }
                // The short side.
                lock(m, Vector.xyz(0.062, 1.700 - back, z - 0.012), Vector.xyz(0.100, 1.694 - back, z - 0.018), Vector.xyz(0.112, 1.640, z - 0.030), 0.032, skin, h);
            }
            break;
        case Hair.bun:
            // Long, combed straight back and tied behind.
            m.egg(Vector.xyz(0, 1.606, -0.022), 0.1285, 0.126, 0.131, 20, 11, skin, h);
            let tie = Vector.xyz(0, 1.612, -0.166);
            for (let i = 0; i < 21; i++) {
                let a = (<f32>i / 20 - 0.5) * 4.3;
                let s = Mathf.sin(a);
                let c = Mathf.cos(a);
                let from = Vector.xyz(s * 0.116, 1.640 + 0.052 * Mathf.max(c, 0) - 0.030 * Mathf.max(-c, 0), -0.014 + c * 0.106);
                let mid = Vector.xyz(s * 0.128, 1.700 + 0.044 * Mathf.max(c, 0) - 0.050 * (1 - Mathf.max(c, 0)), -0.060 + c * 0.040);
                lock(m, from, mid, tie, 0.036, skin, i % 3 == 1 ? l : h);
            }
            m.egg(tie + Vector.xyz(0, 0.004, -0.030), 0.044, 0.042, 0.036, 12, 8, skin, h);
            m.egg(tie + Vector.xyz(0.010, 0.018, -0.044), 0.026, 0.024, 0.024, 10, 6, skin, l);
            m.egg(tie + Vector.xyz(0, 0, -0.004), 0.033, 0.033, 0.012, 12, 5, skin, pack(sTrim, 12, 0, 0));
            break;
        case Hair.fringe:
            // Short on top and brushed forward.
            m.egg(Vector.xyz(0, 1.646, -0.014), 0.117, 0.088, 0.124, 18, 9, skin, h);
            for (let i = 0; i < 54; i++) {
                let n = scalp(i, 96);
                let wild = Mathf.sin(<f32>i * 7.9);
                let from = on(n, -0.006);
                let front: f32 = n.z > 0.45 ? 1 : 0;
                let way = Vector.xyz(n.x * 0.45 + wild * 0.40, 0.42 + 0.16 * wild - front * 0.42, 0.80).normalized();
                let tip = from + way * ((0.058 + 0.014 * wild) * volume) + Vector.xyz(0, 0.012 * (1 - front), 0);
                lock(m, from, from + Vector.xyz(n.x * 0.012, 0.036 * volume, 0.014), tip, 0.034, skin, i % 4 == 0 ? l : h);
            }
            break;
        case Hair.waves:
            // Off the face and behind the ears, down to the neck.
            m.egg(Vector.xyz(0, 1.606, -0.022), 0.1285, 0.126, 0.131, 20, 11, skin, h);
            for (let row = 0; row < 2; row++) {
                for (let i = 0; i < 17; i++) {
                    let a = (<f32>i / 16 - 0.5) * (row == 0 ? <f32>3.5 : 3.0);
                    let s = Mathf.sin(a);
                    let c = Mathf.max(Mathf.cos(a), 0);
                    let wild = Mathf.sin(<f32>(row * 17 + i) * 3.7);
                    let from = Vector.xyz(s * 0.108, 1.650 + 0.046 * c + <f32>row * 0.020, -0.014 + c * (0.104 - <f32>row * 0.060));
                    let mid = Vector.xyz(s * 0.128 + wild * 0.006, 1.690 + (0.030 + 0.044 * c) * volume, -0.040 + c * 0.050 - <f32>row * 0.040);
                    let end = Vector.xyz(s * 0.134 + wild * 0.010, 1.585 + 0.060 * c + 0.014 * wild, -0.104 - c * 0.050);
                    lock(m, from, mid, end, 0.040, skin, (i + row) % 4 == 1 ? l : h);
                }
            }
            for (let row = 0; row < 3; row++) {
                for (let i = 0; i < 9; i++) {
                    let a = (<f32>i / 8 - 0.5) * 2.5;
                    let x = Mathf.sin(a);
                    let z = -Mathf.cos(a);
                    let wild = Mathf.sin(<f32>(row * 9 + i) * 3.1);
                    let low = 1.462 + <f32>row * 0.050 + 0.010 * wild;
                    lock(m, Vector.xyz(x * 0.108, 1.570 + <f32>row * 0.040, -0.020 + z * 0.112), Vector.xyz(x * 0.136, low + 0.050, -0.020 + z * 0.140),
                        Vector.xyz(x * 0.118 + wild * 0.010, low, -0.020 + z * 0.140), 0.040, skin, (i + row) % 4 == 1 ? l : h);
                }
            }
            break;
        default:
            cap(m, skin, h);
            locks(m, 30, 0.090, 0.55, 0.044, 0.25, 7, skin, h);
            let t = pack(sTrim, 12, 0, 0);
            m.loft([
                band(1.672, 0.112, 0.116, skin, t), band(1.668, 0.140, 0.146, skin, t),
                band(1.640, 0.144, 0.150, skin, t), band(1.634, 0.120, 0.124, skin, t),
            ], 20, false, false);
            for (let i = 0; i < 5; i++) {
                let x = (<f32>i - 2) * 0.016;
                lock(m, Vector.xyz(x * 0.6, 1.650, -0.125), Vector.xyz(x, 1.660, -0.235), Vector.xyz(x * 2.2, 1.440 + 0.02 * <f32>(i % 2), -0.215), 0.038, skin, h);
            }
            break;
    }
}

function smooth(v: f32): f32 {
    let t = Mathf.max(0, Mathf.min(1, v));
    return t * t * (3 - 2 * t);
}

function band(y: f32, rx: f32, rz: f32, skin: u32, data: u32): Ring {
    return new Ring(Vector.xyz(0, y, -0.006), Vector.xyz(rx, 0, 0), Vector.xyz(0, 0, rz), skin, data);
}

function cap(m: Mesh, skin: u32, h: u32): void {
    m.egg(Vector.xyz(0, 1.604, -0.024), 0.132, 0.126, 0.132, 18, 10, skin, h);
    m.egg(Vector.xyz(0, 1.545, -0.052), 0.110, 0.115, 0.098, 16, 9, skin, h);
}

// Points spread over the upper part of a ball, from the top down.
function scalp(i: i32, n: i32): Vector {
    let y: f32 = 0.97 - 1.32 * (<f32>i + 0.5) / <f32>n;
    let r = Mathf.sqrt(Mathf.max(1 - y * y, 0));
    let a = <f32>i * 2.39996;
    return Vector.xyz(Mathf.cos(a) * r, y, Mathf.sin(a) * r);
}

// The place on the skull in direction `n`, `out` metres off it.
function on(n: Vector, out: f32): Vector {
    return Vector.xyz(n.x * (0.122 + out), 1.596 + n.y * (0.134 + out), -0.014 + n.z * (0.128 + out));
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
function nape(m: Mesh, count: i32, low: f32, skin: u32, h: u32): void {
    for (let i = 0; i < count; i++) {
        let a = (<f32>i / <f32>(count - 1) - 0.5) * 2.5;
        let from = Vector.xyz(Mathf.sin(a) * 0.092, 1.490, -0.045 - Mathf.cos(a) * 0.075);
        let tip = Vector.xyz(Mathf.sin(a) * 0.082, low + 0.016 * <f32>(i % 2), -0.040 - Mathf.cos(a) * 0.052);
        lock(m, from, Vector.lerp(from, tip, 0.5) + Vector.xyz(Mathf.sin(a) * 0.014, 0, -Mathf.cos(a) * 0.016), tip, 0.034, skin, h);
    }
}

// The same bones, but it trails like loose cloth: 1 as much as a hem.
function hung(skin: u32, loose: f32): u32 {
    return (skin & 0xFFFFFF) | (<u32>(loose * 255) << 24);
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
        rings.push(new Ring(p, u * w, v * (w * 0.55), hung(skin, t * t * 0.40), h));
    }
    m.loft(rings, 6, false, true);
}

// A braid or a loc: a knotted cord along `way`, light from `ends` onwards.
function rope(m: Mesh, way: Array<Vector>, width: f32, knots: i32, skin: u32, h: u32, light: u32, ends: f32): void {
    let rings: Array<Ring> = [];
    let last = way.length - 1;
    let u = Vector.xyz(1, 0, 0);
    for (let i = 0; i <= knots; i++) {
        let t = <f32>i / <f32>knots;
        let at = t * <f32>last;
        let k = <i32>Mathf.min(at, <f32>last - 1);
        let p = Vector.lerp(way[k], way[k + 1], at - <f32>k);
        let d = (way[<i32>Mathf.min(<f32>k + 2, <f32>last)] - way[<i32>Mathf.max(<f32>k - 1, 0)]).normalized();
        // Carried along the cord, so that it does not twist.
        u = (u - d * u.dot(d)).normalized();
        let w = width * (i % 2 == 0 ? <f32>1.12 : 0.80) * (i == knots ? <f32>0.45 : 1);
        rings.push(new Ring(p, u * w, Vector.cross3(d, u) * w, hung(skin, t * 0.55), t >= ends ? light : h));
    }
    m.loft(rings, 6, false, true);
}
