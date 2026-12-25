// The ground of a whole match: two goals, boards, stands on three sides and
// the people in them, in blocks so that only those in view are drawn. The grass
// and its lines are drawn in shaders/scene.wgsl, pitch().
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { kLong, kWide } from "./match";
import { Mesh, Ring, pack, rgb } from "./mesh";
import { kFanStride, buildGoal } from "./stadium";

const kRows: i32 = 11;
const kDeep: f32 = 0.82;      // of a row
const kHigh: f32 = 0.50;
const kFirst: f32 = 0.95;     // height of the first row
const kSideX: f32 = 28.2;     // where the side stands begin
const kEndZ: f32 = -6.6;      // and the one behind the goal you attack
const kLast: f32 = kLong + 5; // how far the side stands go
const kBlock: f32 = 6.5;      // metres of stand in a block

export class Block {
    first: i32 = 0;
    count: i32 = 0;
    at: Vector = Vector.xyz(0, 0, 0);
}

function rowY(r: i32): f32 {
    return kFirst + <f32>r * kHigh;
}

// Returns how many indices to draw into the shadow map: the goals.
export function buildArena(m: Mesh): u32 {
    buildGoal(m, false);
    buildGoal(m, true);
    let goals = <u32>m.index.length;
    let step = rgb(0xC9BFA8);
    let rise = rgb(0x8F8A8E);
    let plain = pack(1, 4, 0, 0);
    for (let r = 0; r < kRows; r++) {
        let y = rowY(r);
        let low = r == 0 ? <f32>0 : rowY(r - 1);
        let out = <f32>r * kDeep;
        let x = kSideX + out;
        let z = kEndZ - out;
        let color = r % 2 == 0 ? rise : rgb(0x7D7A84);
        // Behind the goal, then both sides; the corners are cut slantwise.
        m.quad(Vector.xyz(-x, low, z), Vector.xyz(x, low, z), Vector.xyz(x, y, z), Vector.xyz(-x, y, z), r == 0 ? rgb(0x2C3560) : color, plain);
        m.quad(Vector.xyz(-x, y, z), Vector.xyz(x, y, z), Vector.xyz(x + kDeep, y, z - kDeep), Vector.xyz(-x - kDeep, y, z - kDeep), step, plain);
        for (let s: f32 = -1; s < 2; s += 2) {
            m.quad(Vector.xyz(s * x, low, s > 0 ? z : kLast), Vector.xyz(s * x, low, s > 0 ? kLast : z), Vector.xyz(s * x, y, s > 0 ? kLast : z), Vector.xyz(s * x, y, s > 0 ? z : kLast), r == 0 ? rgb(0x2C3560) : color, plain);
            let a = Vector.xyz(s * x, y, z);
            let b = Vector.xyz(s * x, y, kLast);
            let c = Vector.xyz(s * (x + kDeep), y, kLast);
            let d = Vector.xyz(s * (x + kDeep), y, z - kDeep);
            if (s > 0) {
                m.quad(a, b, c, d, step, plain);
            } else {
                m.quad(d, c, b, a, step, plain);
            }
        }
    }
    // The wall at the back, with a bright rim, and masts for the lights.
    let x = kSideX + <f32>kRows * kDeep;
    let z = kEndZ - <f32>kRows * kDeep;
    let top = rowY(kRows - 1) + 2.4;
    let wall = rgb(0x32406F);
    let bright = rgb(0xFFC93C);
    m.quad(Vector.xyz(-x, 0, z), Vector.xyz(x, 0, z), Vector.xyz(x, top, z), Vector.xyz(-x, top, z), wall, pack(3, 5, 0, 0));
    m.quad(Vector.xyz(x, 0, z), Vector.xyz(x, 0, kLast), Vector.xyz(x, top, kLast), Vector.xyz(x, top, z), wall, pack(3, 5, 0, 0));
    m.quad(Vector.xyz(-x, 0, kLast), Vector.xyz(-x, 0, z), Vector.xyz(-x, top, z), Vector.xyz(-x, top, kLast), wall, pack(3, 5, 0, 0));
    m.bar(Vector.xyz(-x, top, z), Vector.xyz(x, top, z), 0.14, 6, bright, plain);
    m.bar(Vector.xyz(-x, top, z), Vector.xyz(-x, top, kLast), 0.14, 6, bright, plain);
    m.bar(Vector.xyz(x, top, z), Vector.xyz(x, top, kLast), 0.14, 6, bright, plain);
    let steel = rgb(0xE8E4DA);
    for (let i = 0; i < 4; i++) {
        let px = (i < 2 ? <f32>-1 : 1) * (x + 0.8);
        let pz: f32 = i % 2 == 0 ? z - 0.6 : kLong * 0.5;
        m.bar(Vector.xyz(px, 0, pz), Vector.xyz(px, 17, pz), 0.24, 7, steel, plain);
        let turn: f32 = px > 0 ? -1 : 1;
        for (let r = 0; r < 3; r++) {
            let y = 16.2 + <f32>r * 1.0;
            m.quad(Vector.xyz(px + turn * 0.3, y, pz - 2.2), Vector.xyz(px + turn * 0.3, y, pz + 2.2), Vector.xyz(px + turn * 0.1, y + 0.8, pz + 2.2), Vector.xyz(px + turn * 0.1, y + 0.8, pz - 2.2), rgb(0xFFF6D8), plain);
        }
    }
    boards(m);
    // Flags in the corners.
    for (let i = 0; i < 4; i++) {
        let fx: f32 = i < 2 ? -kWide : kWide;
        let fz: f32 = i % 2 == 0 ? 0 : kLong;
        m.bar(Vector.xyz(fx, 0, fz), Vector.xyz(fx, 1.5, fz), 0.028, 6, rgb(0xFFF6E0), pack(1, 6, 0, 0));
        m.quad(Vector.xyz(fx, 1.14, fz), Vector.xyz(fx + 0.46, 1.20, fz + 0.05), Vector.xyz(fx + 0.46, 1.44, fz + 0.05), Vector.xyz(fx, 1.5, fz), rgb(0xF0593A), pack(1, 6, 0, 0));
    }
    return goals;
}

// Boards round the grass in flat colours; the shader paints shapes on them.
function boards(m: Mesh): void {
    let colors: Array<u32> = [0x1E9A95, 0xFFF7E2, 0xF0593A, 0x1E2A52, 0xFFC93C, 0x2F6FB5];
    let long: f32 = 5.6;
    let high: f32 = 0.92;
    for (let side = 0; side < 4; side++) {
        let ends = side < 2;
        let from: f32 = ends ? -kSideX + 2.2 : -3.6;
        let to: f32 = ends ? kSideX - 2.2 : kLong + 3.6;
        let at: f32 = side == 0 ? -3.6 : side == 1 ? kLong + 3.6 : side == 2 ? -kSideX + 2.2 : kSideX - 2.2;
        let n = <i32>Mathf.round((to - from) / long);
        let w = (to - from) / <f32>n;
        for (let i = 0; i < n; i++) {
            let a = from + <f32>i * w;
            let b = a + w - 0.05;
            let color = rgb(colors[(i * 5 + side * 2) % 6]);
            let kind = pack(2, 7 + i % 2, (i * 7 + side * 3) % 5, 0);
            // They lean back a little.
            let lean: f32 = 0.14;
            if (ends) {
                let s: f32 = side == 0 ? -1 : 1;
                m.quad(Vector.xyz(a, 0, at), Vector.xyz(b, 0, at), Vector.xyz(b, high, at + s * lean), Vector.xyz(a, high, at + s * lean), color, kind);
            } else {
                let s: f32 = side == 2 ? -1 : 1;
                m.quad(Vector.xyz(at, 0, a), Vector.xyz(at, 0, b), Vector.xyz(at + s * lean, high, b), Vector.xyz(at + s * lean, high, a), color, kind);
            }
        }
    }
}

let seed: u32 = 5;

function random(): f32 {
    seed = seed * 1664525 + 1013904223;
    return <f32>((seed >> 8) & 0xFFFF) / 65536;
}

function pick(from: Array<u32>): u32 {
    return from[<i32>(random() * <f32>from.length) % from.length];
}

// Everybody in the stands, a block after the other.
export function buildStands(blocks: Array<Block>): ArrayBuffer {
    let shirts: Array<u32> = [
        0x1F8F8C, 0x2BA79B, 0xF1583B, 0xF7B733, 0xF6E9CC, 0x33507E, 0xE98A55, 0xC8443F, 0x7FB7A4, 0xFFF6E0, 0x7A4B7A, 0xF2C968, 0x2F6FB5, 0xFFF6E0];
    let skins: Array<u32> = [0xF2BF94, 0xDB9C6A, 0xBD7C4E, 0x8F5A3A, 0xE7AE80, 0x6E4631];
    let hairs: Array<u32> = [0x241A1E, 0x3A2622, 0x5A3626, 0x1D1820, 0x8A5A34, 0x2C2430, 0xE9DFC8, 0x2F7F86];
    seed = 5;
    let all: Array<u32> = [];
    for (let side = 0; side < 3; side++) { // behind the goal, left, right
        let from: f32 = side == 0 ? -kSideX - 6 : kEndZ - 4;
        let to: f32 = side == 0 ? kSideX + 6 : kLast;
        let n = <i32>Mathf.ceil((to - from) / kBlock);
        for (let b = 0; b < n; b++) {
            let block = new Block();
            block.first = all.length / 7;
            let mid = from + (<f32>b + 0.5) * kBlock;
            for (let r = 0; r < kRows; r++) {
                let out = (<f32>r + 0.55) * kDeep;
                for (let k: f32 = 0; k < 11; k += 1) {
                    if (random() < 0.07) {
                        continue; // nobody came
                    }
                    let along = mid + (k - 5 + (r % 2 == 0 ? <f32>0.5 : 0)) * kBlock / 11 + (random() - 0.5) * 0.18;
                    // Not past the slanted corners.
                    if (side == 0 ? Mathf.abs(along) > kSideX + out - 0.3 : along < kEndZ - out + 0.3 || along > kLast - 0.3) {
                        continue;
                    }
                    let x = side == 0 ? along : side == 1 ? -kSideX - out : kSideX + out;
                    let z = side == 0 ? kEndZ - out : along;
                    let turn: u32 = side == 0 ? 255 : side == 1 ? 64 : 191;
                    all.push(reinterpret<u32>(x));
                    all.push(reinterpret<u32>(rowY(r)));
                    all.push(reinterpret<u32>(z));
                    all.push(reinterpret<u32>(random()));
                    all.push((rgb(pick(shirts)) & 0xFFFFFF) | (turn << 24));
                    all.push(rgb(pick(skins)));
                    all.push(rgb(pick(hairs)));
                }
            }
            block.count = all.length / 7 - block.first;
            let deep = <f32>kRows * kDeep * 0.5;
            block.at = side == 0 ? Vector.xyz(mid, 4, kEndZ - deep) : Vector.xyz(side == 1 ? -kSideX - deep : kSideX + deep, 4, mid);
            blocks.push(block);
        }
    }
    let bytes = new ArrayBuffer(all.length * 4);
    let at = changetype<usize>(bytes);
    for (let i = 0; i < all.length; i++) {
        store<u32>(at + <usize>i * 4, all[i]);
    }
    assert(kFanStride == 28);
    return bytes;
}

// True when a ball of `radius` round `p` may be in the picture.
export function inView(c: Camera, p: Vector, radius: f32): bool {
    let d = p - c.eye;
    let z = d.dot(c.forward);
    if (z < -radius) {
        return false;
    }
    let half = 1 / c.lens;
    let wide = half * c.width / c.height;
    let x = Mathf.abs(d.dot(c.right));
    let y = Mathf.abs(d.dot(c.up));
    return x < z * wide + radius * Mathf.sqrt(1 + wide * wide) && y < z * half + radius * Mathf.sqrt(1 + half * half);
}

// Someone far away: no legs, for the row in front hides them.
export function buildFarFan(m: Mesh): void {
    let shirt = pack(1, 0, 0, 0);
    let skin = pack(0, 0, 0, 0);
    let hair = pack(2, 0, 0, 0);
    m.loft([
        tube(0, 1.32, 0, 0.065, 0.06, 0, skin), tube(0, 1.26, 0, 0.180, 0.10, 0, shirt),
        tube(0, 1.02, 0, 0.178, 0.115, 0, shirt), tube(0, 0.62, 0, 0.196, 0.130, 0, shirt),
    ], 6, true, false);
    m.egg(Vector.xyz(0, 1.455, 0.012), 0.112, 0.146, 0.118, 7, 5, 0, skin);
    m.egg(Vector.xyz(0, 1.525, -0.022), 0.128, 0.112, 0.122, 7, 4, 0, hair);
    for (let s = -1; s <= 1; s += 2) {
        let x = <f32>s * 0.205;
        m.loft([
            tube(x * 0.90, 1.265, 0, 0.050, 0.056, 0, shirt), tube(x * 1.10, 1.06, 0.01, 0.062, 0.066, pack(70, 0, 0, 0), shirt),
        ], 5, true, false);
        m.loft([
            tube(x * 1.09, 1.08, 0.01, 0.036, 0.038, pack(60, 0, 0, 0), skin), tube(x * 1.12, 0.76, 0.07, 0.038, 0.040, pack(245, 0, 0, 0), skin),
        ], 4, false, true);
    }
}

function tube(x: f32, y: f32, z: f32, rx: f32, rz: f32, skin: u32, data: u32): Ring {
    return new Ring(Vector.xyz(x, y, z), Vector.xyz(rx, 0, 0), Vector.xyz(0, 0, rz), skin, data);
}
