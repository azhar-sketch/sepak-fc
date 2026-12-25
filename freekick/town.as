// Where he goes when there is no match: the town with its shops, the mamak,
// the boot shop, the car showroom, the hall with the cups, and the training
// ground.
import { Vector } from "rive/vector";
import { Block, Counts, Ink, Stuff, box, bytesOf, face, fan, houses, random, write } from "./grounds";
import { kKits } from "./kit";
import { kLong } from "./match";
import { Mesh, Ring, pack, rgb } from "./mesh";
import { Place, shaded } from "./sets";
import { Sign, kSignRatio, kSignSpan } from "./signs";
import { buildGoal } from "./stadium";

const kStreetWear: Array<u32> = [0xF6E9CC, 0x33507E, 0x5C5F6E, 0xB9506A, 0x2E8C7E, 0xE9A23B, 0xF4F1E8, 0x7A4B7A, 0x3E6FB0, 0xD8674A];

function plain(id: i32): u32 { return pack(Stuff.plain, id, 0, 0); }
function glow(id: i32): u32 { return pack(Stuff.lamp, id, 2, 2); }
function v3(x: f32, y: f32, z: f32): Vector { return Vector.xyz(x, y, z); }

// A line of letters around `mid`, that somebody at +z reads.
function words(m: Mesh, mid: Vector, tall: f32, sign: Sign, ink: Ink): void {
    let half = tall * kSignRatio * kSignSpan[sign] * 0.5;
    write(m, mid - v3(half, 0, 0), mid + v3(half, 0, 0), tall, sign, ink);
}

function tree(m: Mesh, at: Vector, tall: f32, k: i32): void {
    let greens: Array<u32> = [0x3E8F4A, 0x56A95A, 0x2F7A46];
    m.bar(at, at + v3(0, tall * 0.55, 0), 0.05 * tall * 0.5, 6, rgb(0x7A5638), plain(6));
    for (let i = 0; i < 4; i++) {
        let a = <f32>(i * 2 + k) * 1.3;
        let r = tall * (i == 3 ? <f32>0.27 : 0.24);
        m.egg(at + v3(Mathf.cos(a) * tall * (i == 3 ? <f32>0 : 0.15), tall * (i == 3 ? <f32>0.86 : 0.62), Mathf.sin(a) * tall * (i == 3 ? <f32>0 : 0.15)), r, r * 0.80, r, 9, 6, rgb(greens[(i + k) % 3]), plain(7 + i % 2));
    }
}

function palm(m: Mesh, at: Vector, tall: f32): void {
    let top = at + v3(0.12 * tall * 0.4, tall, 0);
    m.bar(at, top, 0.10, 7, rgb(0x9A7A58), plain(6));
    for (let i = 0; i < 8; i++) {
        let a = <f32>i * 0.785 + 0.3;
        let out = v3(Mathf.cos(a), 0, Mathf.sin(a));
        let side = v3(-out.z, 0, out.x) * 0.26;
        let mid = top + out * 0.95 + v3(0, 0.36, 0);
        let end = top + out * 1.9 + v3(0, -0.45, 0);
        let c = rgb(i % 2 == 0 ? 0x3E8F4A : 0x56A95A);
        m.quad(top - side * 0.4, top + side * 0.4, mid + side, mid - side, c, plain(8));
        m.quad(mid - side, mid + side, end + side * 0.1, end - side * 0.1, c, plain(8));
    }
}

function lampPost(m: Mesh, at: Vector, to: f32): void {
    m.bar(at, at + v3(0, 6.0, 0), 0.07, 6, rgb(0x4A5068), plain(9));
    m.bar(at + v3(0, 6.0, 0), at + v3(to * 1.5, 6.3, 0), 0.05, 6, rgb(0x4A5068), plain(9));
    box(m, at + v3(to * 1.5 - 0.32, 6.18, -0.12), at + v3(to * 1.5 + 0.32, 6.32, 0.12), 0xFFF2C8, glow(9));
}

// ---- The town. He stands on the crossing, the shops run away behind him ----

const kFront: f32 = 8.4;    // from the middle of the road to the shops
export const kCrossZ: f32 = -17; // the road that cuts through

const kShopSigns: Array<Sign> = [Sign.kopi, Sign.boots, Sign.gunting, Sign.mamak, Sign.klinik, Sign.runcit, Sign.pasar, Sign.autos, Sign.roti];

function shophouse(m: Mesh, s: f32, z: f32, w: f32, k: i32): void {
    let walls: Array<u32> = [0xF3C9A8, 0x9CCFC4, 0xF2DC9A, 0xE8A79C, 0xB7C7E4, 0xF4EBDA, 0xA9CF9A, 0xE4B7CE];
    let accents: Array<u32> = [0xD8402C, 0x1E9A95, 0x2F6FB5, 0xF2B632, 0x8E1F4B, 0x2E8C4E];
    let c = walls[k % walls.length];
    let accent = accents[(k * 5 + 1) % accents.length];
    let x = s * kFront;
    let deep = s * (kFront + 1.9);
    let back = s * (kFront + 11);
    let tall: f32 = 7.0 + <f32>((k * 3) % 4) * 0.55;
    // The floor above, over the walk; windows with shutters.
    m.quad(v3(x, 3.1, z), v3(x, 3.1, z + w), v3(x, tall, z + w), v3(x, tall, z), rgb(c), plain(13));
    for (let i = 0; i < 2; i++) {
        let mid = z + w * (0.28 + 0.44 * <f32>i);
        let q = x - s * 0.03;
        m.quad(v3(q, 4.35, mid - 0.55), v3(q, 4.35, mid + 0.55), v3(q, 6.15, mid + 0.55), v3(q, 6.15, mid - 0.55), rgb(0x3E5270), plain(11));
        for (let e: f32 = -1; e < 2; e += 2) {
            box(m, v3(Mathf.min(q, q - s * 0.05), 4.30, mid + e * 0.78 - 0.24), v3(Mathf.max(q, q - s * 0.05), 6.20, mid + e * 0.78 + 0.24), accent, plain(10));
        }
        box(m, v3(Mathf.min(q, q - s * 0.12), 4.14, mid - 1.05), v3(Mathf.max(q, q - s * 0.12), 4.28, mid + 1.05), 0xFFF7E6, plain(12));
    }
    // A brow with a crest in its middle, and red tiles behind it.
    let near = Mathf.min(x + s * 0.15, x - s * 0.22);
    let far = Mathf.max(x + s * 0.15, x - s * 0.22);
    box(m, v3(near, tall - 0.12, z), v3(far, tall + 0.42, z + w), 0xFFF7E6, plain(12));
    if (k % 2 == 0) {
        box(m, v3(near, tall + 0.42, z + w * 0.32), v3(far, tall + 1.05, z + w * 0.68), c, plain(13));
        box(m, v3(near, tall + 1.05, z + w * 0.40), v3(far, tall + 1.25, z + w * 0.60), 0xFFF7E6, plain(12));
    }
    m.quad(v3(x, tall + 0.3, z), v3(x, tall + 0.3, z + w), v3(back, tall + 2.4, z + w), v3(back, tall + 2.4, z), rgb(0xB5523C), plain(14));
    for (let e = 0; e < 2; e++) {
        let ze = z + <f32>e * w;
        m.quad(v3(deep, 0, ze), v3(back, 0, ze), v3(back, tall + 1, ze), v3(deep, tall + 0.6, ze), rgb(shaded(c, 0.9)), plain(13));
        m.quad(v3(x, 3.1, ze), v3(deep, 3.1, ze), v3(deep, tall + 0.6, ze), v3(x, tall, ze), rgb(shaded(c, 0.9)), plain(13));
        box(m, v3(Mathf.min(x, x + s * 0.42), 0, ze - 0.21), v3(Mathf.max(x, x + s * 0.42), 3.1, ze + 0.21), 0xFFF7E6, plain(12));
    }
    // The shop, open to the walk and lit inside.
    m.quad(v3(x, 3.1, z), v3(x, 3.1, z + w), v3(deep, 3.1, z + w), v3(deep, 3.1, z), rgb(0xC9BDA8), plain(13));
    m.quad(v3(deep, 0, z), v3(deep, 0, z + w), v3(deep, 3.1, z + w), v3(deep, 3.1, z), rgb(0xFFDFA0), glow(9));
    for (let i = 0; i < 4; i++) { // shelves and what is on them
        let y = 0.45 + <f32>i * 0.55;
        let q = deep - s * 0.05;
        box(m, v3(Mathf.min(q, q - s * 0.3), y, z + 0.4), v3(Mathf.max(q, q - s * 0.3), y + 0.05, z + w - 0.4), 0x8A5A34, plain(6));
        for (let j = 0; j < 9; j++) {
            let zj = z + 0.55 + <f32>j * (w - 1.1) / 9;
            box(m, v3(Mathf.min(q, q - s * 0.22), y + 0.05, zj), v3(Mathf.max(q, q - s * 0.22), y + 0.22 + 0.05 * <f32>((j * 7 + i) % 4), zj + 0.34), accents[(j + i * 2 + k) % accents.length], plain(7 + j % 3));
        }
    }
    // A blind, the name over it, and one more that hangs across the walk.
    m.quad(v3(x, 3.05, z + 0.3), v3(x, 3.05, z + w - 0.3), v3(x - s * 1.25, 2.55, z + w - 0.3), v3(x - s * 1.25, 2.55, z + 0.3), rgb(accent), plain(15));
    let sign = kShopSigns[k % kShopSigns.length];
    box(m, v3(Mathf.min(x, x - s * 0.10), 3.12, z + 0.35), v3(Mathf.max(x, x - s * 0.10), 3.86, z + w - 0.35), accent, plain(14));
    let half = Mathf.min(w * 0.42, 0.42 * kSignRatio * kSignSpan[sign] * 0.5);
    let ys: f32 = 3.28;
    let mid = z + w * 0.5;
    write(m, v3(x - s * 0.12, ys, mid - s * half), v3(x - s * 0.12, ys, mid + s * half), half * 2 / (kSignRatio * kSignSpan[sign]), sign, Ink.white);
    let bx = x - s * 1.15;
    let wide: f32 = 1.05;
    box(m, v3(bx - wide, 4.35, z + 0.10), v3(bx + wide, 5.05, z + 0.24), accent, plain(14));
    let small = Mathf.min(wide * 1.8 / (kSignRatio * kSignSpan[sign]), 0.44);
    words(m, v3(bx, 4.70 - small * 0.5, z + 0.26), small, sign, Ink.white);
    // Things on the walk.
    if (k % 3 == 0) {
        for (let i = 0; i < 3; i++) {
            box(m, v3(Mathf.min(x + s * 0.5, x + s * 1.2), 0.1, z + 1.0 + <f32>i * 0.85), v3(Mathf.max(x + s * 0.5, x + s * 1.2), 0.62, z + 1.75 + <f32>i * 0.85), 0xB98458, plain(6));
            m.egg(v3(x + s * 0.85, 0.66, z + 1.37 + <f32>i * 0.85), 0.30, 0.16, 0.32, 9, 5, rgb(i == 0 ? 0xF2A53B : i == 1 ? 0x7DB84A : 0xD8402C), plain(7));
        }
    } else {
        m.bar(v3(x - s * 0.5, 0.1, z + 0.6), v3(x - s * 0.5, 0.5, z + 0.6), 0.22, 9, rgb(0xB5623C), plain(9));
        m.egg(v3(x - s * 0.5, 0.95, z + 0.6), 0.36, 0.48, 0.36, 9, 6, rgb(0x3E8F4A), plain(8));
    }
}

// A tower of glass; paler the further off.
function tower(m: Mesh, x: f32, z: f32, w: f32, tall: f32, color: u32, glass: bool): void {
    let d = w * 0.8;
    let front = glass ? pack(Stuff.glass, 13, 0, 0) : pack(Stuff.houses, 13, 0, 0);
    let side = glass ? pack(Stuff.glass, 13, 1, 0) : pack(Stuff.houses, 13, 1, 0);
    m.quad(v3(x - w * 0.5, 0, z), v3(x + w * 0.5, 0, z), v3(x + w * 0.5, tall, z), v3(x - w * 0.5, tall, z), rgb(color), front);
    m.quad(v3(x - w * 0.5, 0, z - d), v3(x - w * 0.5, 0, z), v3(x - w * 0.5, tall, z), v3(x - w * 0.5, tall, z - d), rgb(color), side);
    m.quad(v3(x + w * 0.5, 0, z), v3(x + w * 0.5, 0, z - d), v3(x + w * 0.5, tall, z - d), v3(x + w * 0.5, tall, z), rgb(color), side);
    box(m, v3(x - w * 0.5, tall, z - d), v3(x + w * 0.5, tall + 0.6, z), shaded(color, 0.85), plain(14));
}

// One of the two that everybody knows: rounds of steel, each a little
// slimmer than the one below, and a needle.
function twin(m: Mesh, x: f32, z: f32, tall: f32, r: f32): void {
    let from: f32 = 0;
    let parts: Array<f32> = [0.62, 1, 0.76, 0.86, 0.86, 0.68, 0.93, 0.48, 0.98, 0.26];
    for (let i = 0; i < parts.length; i += 2) {
        let to = parts[i] * tall;
        let wide = r * parts[i + 1];
        m.bar(v3(x, from, z), v3(x, to, z), wide, 14, rgb(0xA9BCD0), pack(Stuff.glass, 13, 2, 0));
        m.bar(v3(x, to - 0.35, z), v3(x, to, z), wide * 1.06, 14, rgb(0xE6EEF4), plain(12));
        from = to;
    }
    m.bar(v3(x, from, z), v3(x, tall * 1.2, z), r * 0.06, 6, rgb(0xE6EEF4), plain(12));
}

export function cityStreet(): Place {
    let p = new Place();
    let m = p.mesh;
    let road = rgb(0x5A5E70);
    m.quad(v3(-230, -0.02, -260), v3(230, -0.02, -260), v3(230, -0.02, 14), v3(-230, -0.02, 14), rgb(0xB9AFA6), pack(Stuff.floor, 1, 0, 0));
    m.quad(v3(-5.2, 0.01, -210), v3(5.2, 0.01, -210), v3(5.2, 0.01, 14), v3(-5.2, 0.01, 14), road, pack(Stuff.floor, 2, 2, 0));
    m.quad(v3(-120, 0.02, kCrossZ - 4.6), v3(120, 0.02, kCrossZ - 4.6), v3(120, 0.02, kCrossZ + 4.6), v3(-120, 0.02, kCrossZ + 4.6), road, pack(Stuff.floor, 2, 2, 0));
    let line = rgb(0xF4EFE0);
    let flat = pack(Stuff.floor, 3, 2, 0);
    for (let z: f32 = -26; z > -110; z -= 5) {
        m.quad(v3(-0.09, 0.04, z - 2.4), v3(0.09, 0.04, z - 2.4), v3(0.09, 0.04, z), v3(-0.09, 0.04, z), line, flat);
    }
    for (let i = 0; i < 9; i++) { // the crossing he stands on
        let x = -4.6 + <f32>i * 1.12;
        m.quad(v3(x, 0.03, -1.7), v3(x + 0.56, 0.03, -1.7), v3(x + 0.56, 0.03, 1.7), v3(x, 0.03, 1.7), line, flat);
    }
    let k = 0;
    for (let s: f32 = -1; s < 2; s += 2) {
        for (let b = 0; b < 2; b++) { // two rows with the other road between them
            let z: f32 = b == 0 ? -11.6 : -58;
            let n = b == 0 ? 3 : 6;
            for (let i = 0; i < n; i++) {
                shophouse(m, s, z + <f32>i * 5.9, 5.9, k++);
            }
            let x0 = Mathf.min(s * 5.2, s * 10.3);
            let x1 = Mathf.max(s * 5.2, s * 10.3);
            box(m, v3(x0, 0, z), v3(x1, 0.12, z + <f32>n * 5.9), 0xCFC5BA, pack(Stuff.floor, 4, 0, 0));
        }
        lampPost(m, v3(s * 5.8, 0, -10.6), -s);
        lampPost(m, v3(s * 5.8, 0, -32), -s);
        lampPost(m, v3(s * 5.8, 0, -50), -s);
        palm(m, v3(s * 6.3, 0, -4.6), 4.6);
        palm(m, v3(s * 6.3, 0, -26.5), 5.2);
        palm(m, v3(s * 6.4, 0, -41), 4.8);
        tree(m, v3(s * 9, 0, -63), 5.5, 1);
        // Who is out this afternoon.
        for (let i = 0; i < 12; i++) {
            let z = -2.5 - <f32>i * 3.1 + random();
            if (z > kCrossZ - 5.2 && z < kCrossZ + 5.2) {
                continue;
            }
            let q = v3(s * (5.9 + random() * 3.2), 0.12, z);
            fan(p.people, q, random() * Mathf.PI * 2, kStreetWear[<i32>(random() * 10) % 10], false, 0.85 + 0.15 * random());
        }
        p.crowd(v3(s * 7, 1, -20), 26, true);
        // Lights at the corner.
        let at = v3(s * 5.6, 0, kCrossZ + 5.3);
        m.bar(at, at + v3(0, 3.1, 0), 0.05, 6, rgb(0x2B2E3E), plain(9));
        box(m, at + v3(-0.16, 2.5, -0.12), at + v3(0.16, 3.4, 0.12), 0x22242E, plain(10));
        for (let i = 0; i < 3; i++) {
            m.egg(at + v3(0, 3.22 - <f32>i * 0.28, 0.13), 0.09, 0.09, 0.04, 8, 5, rgb(i == 0 ? 0xE8452C : i == 1 ? 0x6A5A2C : 0x2C5A3C), glow(9));
        }
    }
    // The rails over the street, on pillars.
    box(m, v3(-90, 7.6, -70.6), v3(90, 8.6, -67.4), 0xD8D2C8, plain(13));
    for (let i = -4; i < 5; i++) {
        if (i != 0) {
            m.bar(v3(<f32>i * 13, 0, -69), v3(<f32>i * 13, 7.6, -69), 0.7, 8, rgb(0xC4BDB2), plain(12));
        }
    }
    // Offices, flats, and the towers behind them in the haze.
    let looks: Array<u32> = [0xD8C9B4, 0x8FA6BE, 0xE6DCCB, 0x9CB4C8, 0xC9B7A2, 0xA8BCCB];
    for (let i = 0; i < 26; i++) {
        let row = i / 13;
        let x = (<f32>(i % 13) - 6) * 15 + (random() - 0.5) * 5 + <f32>row * 6;
        if (Mathf.abs(x) < 9 + <f32>row * 3) {
            continue;
        }
        tower(m, x, -92 - <f32>row * 34, 8.5 + random() * 3, 11 + random() * 9 + <f32>row * 5, looks[i % 6], i % 2 == 1);
    }
    twin(m, -17.5, -168, 31, 3.0);
    twin(m, -9.0, -168, 31, 3.0);
    box(m, v3(-15, 13.4, -168.6), v3(-11.5, 14.4, -167.4), 0xE6EEF4, plain(12));
    // And the one with the round head.
    m.bar(v3(19, 0, -172), v3(19, 25, -172), 1.1, 10, rgb(0xE2DCD0), plain(12));
    m.egg(v3(19, 26.6, -172), 3.1, 2.0, 3.1, 14, 8, rgb(0x7E93B0), plain(13));
    m.bar(v3(19, 27, -172), v3(19, 35, -172), 0.28, 6, rgb(0xE2DCD0), plain(12));
    for (let i = 0; i < 9; i++) { // hills
        m.egg(v3((<f32>i - 4) * 46, -4, -235), 44, 13 + <f32>((i * 5) % 4) * 2.4, 14, 12, 7, rgb(i % 2 == 0 ? 0x8FB9A6 : 0x9FC4B0), plain(14));
    }
    return p;
}

// ---- The mamak: a roof of zinc, white light, steel tables, at night ----

export function mamak(): Place {
    let p = new Place();
    let m = p.mesh;
    m.quad(v3(-9, 0, -7), v3(9, 0, -7), v3(9, 0, 7), v3(-9, 0, 7), rgb(0xB9AFA0), pack(Stuff.floor, 1, 0, 0));
    // The night outside, and windows that are still lit.
    m.quad(v3(-14, 0, -9), v3(14, 0, -9), v3(14, 9, -9), v3(-14, 9, -9), rgb(0x1C2650), glow(13));
    for (let i = 0; i < 12; i++) {
        let x = -9.5 + <f32>i * 1.7;
        let h = 3.6 + <f32>((i * 7) % 5) * 0.55;
        box(m, v3(x, 0, -8.9), v3(x + 1.45, h, -8.8), 0x141B3C, glow(14));
        for (let j = 0; j < 9; j++) {
            if ((i * 3 + j * 5) % 4 != 0) {
                let y = h - 0.5 - <f32><i32>(j / 3) * 0.5;
                let q = x + 0.18 + <f32>(j % 3) * 0.42;
                m.quad(v3(q, y, -8.78), v3(q + 0.24, y, -8.78), v3(q + 0.24, y + 0.28, -8.78), v3(q, y + 0.28, -8.78), rgb(0xFFD98A), glow(9));
            }
        }
    }
    for (let s: f32 = -1; s < 2; s += 2) {
        m.quad(v3(s * 9, 0, -9), v3(s * 9, 0, 7), v3(s * 9, 9, 7), v3(s * 9, 9, -9), rgb(0x1C2650), glow(13));
    }
    m.quad(v3(-9, 0.005, -9), v3(9, 0.005, -9), v3(9, 0.005, -7), v3(-9, 0.005, -7), rgb(0x8E8678), pack(Stuff.floor, 1, 0, 0));
    // The stall: a counter with glass on it, pots, a griddle.
    box(m, v3(-3.4, 0, -3.1), v3(1.7, 0.92, -2.3), 0xD8402C, plain(7));
    box(m, v3(-3.5, 0.92, -3.2), v3(1.8, 1.0, -2.2), 0xC9D2DA, plain(9));
    for (let i = 0; i < 4; i++) {
        m.quad(v3(-3.2 + <f32>i * 0.02, 0.2, -2.28), v3(-3.0, 0.2, -2.28), v3(-3.0, 0.75, -2.28), v3(-3.2, 0.75, -2.28), rgb(0xFFF7E6), plain(12));
    }
    box(m, v3(-3.3, 1.0, -3.1), v3(-1.5, 1.62, -2.5), 0xEAF2F4, plain(11));
    for (let i = 0; i < 5; i++) {
        box(m, v3(-3.2 + <f32>i * 0.34, 1.08, -2.49), v3(-2.92 + <f32>i * 0.34, 1.24, -2.46), i % 2 == 0 ? 0xE9A23B : 0xB5523C, plain(6));
        box(m, v3(-3.2 + <f32>i * 0.34, 1.36, -2.49), v3(-2.92 + <f32>i * 0.34, 1.50, -2.46), i % 2 == 0 ? 0x7A4A2C : 0xF2C968, plain(7));
    }
    m.bar(v3(1.1, 1.0, -2.7), v3(1.1, 1.05, -2.7), 0.42, 14, rgb(0x2B2E3E), plain(8));
    m.egg(v3(1.1, 1.07, -2.7), 0.20, 0.03, 0.20, 12, 5, rgb(0xF2C968), plain(12));
    for (let i = 0; i < 2; i++) {
        m.bar(v3(-1.0 + <f32>i * 0.6, 1.0, -2.8), v3(-1.0 + <f32>i * 0.6, 1.34, -2.8), 0.21, 12, rgb(0xB9C2CC), plain(9));
        m.egg(v3(-1.0 + <f32>i * 0.6, 1.36, -2.8), 0.21, 0.05, 0.21, 12, 5, rgb(0xDDE4EA), plain(10));
    }
    // Its back wall, with a menu and a match on the screen.
    m.quad(v3(-3.8, 0, -4.1), v3(4.2, 0, -4.1), v3(4.2, 3.3, -4.1), v3(-3.8, 3.3, -4.1), rgb(0xE8E0C8), plain(13));
    for (let i = 0; i < 3; i++) {
        box(m, v3(-3.5 + <f32>i * 0.95, 1.95, -4.08), v3(-2.7 + <f32>i * 0.95, 2.65, -4.04), i == 1 ? 0xF2B632 : 0x2E8C7E, plain(12));
        for (let j = 0; j < 4; j++) {
            box(m, v3(-3.42 + <f32>i * 0.95, 2.06 + <f32>j * 0.14, -4.03), v3(-2.95 + <f32>i * 0.95 + 0.05 * <f32>j, 2.11 + <f32>j * 0.14, -4.02), 0xFFFDF4, plain(11));
        }
    }
    box(m, v3(1.05, 1.60, -4.08), v3(2.75, 2.58, -3.96), 0x14141E, plain(11));
    m.quad(v3(1.11, 1.66, -3.95), v3(2.69, 1.66, -3.95), v3(2.69, 2.52, -3.95), v3(1.11, 2.52, -3.95), rgb(0x4DB848), glow(9));
    m.quad(v3(1.88, 1.66, -3.94), v3(1.92, 1.66, -3.94), v3(1.92, 2.52, -3.94), v3(1.88, 2.52, -3.94), rgb(0xE8FFE0), glow(9));
    for (let i = 0; i < 7; i++) {
        let x = 1.25 + <f32>((i * 5) % 7) * 0.21;
        let y = 1.78 + <f32>((i * 3) % 5) * 0.14;
        m.quad(v3(x, y, -3.93), v3(x + 0.05, y, -3.93), v3(x + 0.05, y + 0.09, -3.93), v3(x, y + 0.09, -3.93), rgb(i % 2 == 0 ? 0xE8452C : 0xFFFFFF), glow(9));
    }
    // The roof, its name, tubes of light.
    m.quad(v3(-6, 3.55, -4.2), v3(6, 3.55, -4.2), v3(6, 3.05, 2.6), v3(-6, 3.05, 2.6), rgb(0x9AA6B4), pack(Stuff.roof, 8, 0, 0));
    box(m, v3(-3.1, 2.72, -2.24), v3(2.3, 3.34, -2.14), 0xD8402C, glow(9));
    words(m, v3(-0.4, 2.82, -2.12), 0.42, Sign.mamak, Ink.white);
    for (let s: f32 = -1; s < 2; s += 2) {
        m.bar(v3(s * 4.0, 0, -2.2), v3(s * 4.0, 3.4, -2.2), 0.06, 7, rgb(0xB9C2CC), plain(9));
        box(m, v3(s * 2.3 - 0.7, 3.08, -0.9), v3(s * 2.3 + 0.7, 3.14, -0.8), 0xFFFFF0, glow(9));
    }
    // Tables, stools, tea.
    let spots: Array<f32> = [-1.75, -0.9, 1.75, -1.25, 3.4, -0.4, -3.4, -0.3];
    for (let i = 0; i < 8; i += 2) {
        let at = v3(spots[i], 0, spots[i + 1]);
        m.bar(at, at + v3(0, 0.74, 0), 0.05, 7, rgb(0x8A94A4), plain(9));
        m.bar(at + v3(0, 0.74, 0), at + v3(0, 0.78, 0), 0.52, 18, rgb(0xDDE4EA), plain(10));
        for (let j = 0; j < 3; j++) {
            let a = <f32>j * 2.1 + <f32>i;
            let q = at + v3(Mathf.cos(a) * 0.82, 0, Mathf.sin(a) * 0.82);
            m.bar(q, q + v3(0, 0.45, 0), 0.17, 9, rgb(j % 2 == 0 ? 0xD8402C : 0x2F6FB5), plain(7));
        }
        for (let j = 0; j < 2; j++) {
            let q = at + v3(-0.16 + 0.30 * <f32>j, 0.78, 0.10 - 0.18 * <f32>j);
            m.bar(q, q + v3(0, 0.17, 0), 0.05, 9, rgb(0xD69A5E), plain(8));
            m.bar(q + v3(0, 0.17, 0), q + v3(0, 0.20, 0), 0.052, 9, rgb(0xFBE9C8), plain(12));
        }
        m.bar(at + v3(0.12, 0.78, 0.22), at + v3(0.12, 0.795, 0.22), 0.16, 12, rgb(0xF4F1E8), plain(12));
        m.egg(at + v3(0.12, 0.81, 0.22), 0.12, 0.025, 0.11, 10, 5, rgb(0xE9B65C), plain(6));
    }
    return p;
}

// ---- The boot shop ----

function boot(m: Mesh, at: Vector, s: f32, color: u32, toe: f32): void { // it points to toe * x
    let sole = shaded(color, 0.45);
    m.egg(at + v3(toe * 0.04 * s, 0.035 * s, 0), 0.165 * s, 0.022 * s, 0.056 * s, 12, 5, rgb(sole), plain(5));
    m.egg(at + v3(toe * 0.095 * s, 0.070 * s, 0), 0.100 * s, 0.040 * s, 0.050 * s, 11, 6, rgb(color), plain(9));
    m.egg(at + v3(toe * 0.020 * s, 0.092 * s, 0), 0.090 * s, 0.050 * s, 0.047 * s, 11, 6, rgb(color), plain(9));
    m.egg(at + v3(-toe * 0.060 * s, 0.100 * s, 0), 0.060 * s, 0.070 * s, 0.045 * s, 10, 6, rgb(color), plain(9));
    m.egg(at + v3(-toe * 0.050 * s, 0.158 * s, 0), 0.042 * s, 0.014 * s, 0.032 * s, 9, 4, rgb(shaded(color, 0.35)), plain(5));
    for (let i = 0; i < 2; i++) { // two bars down its side, and the studs
        let x = toe * (0.045 - 0.045 * <f32>i) * s;
        m.quad(at + v3(x - 0.010 * s, 0.050 * s, 0.050 * s), at + v3(x + 0.010 * s, 0.050 * s, 0.050 * s), at + v3(x - toe * 0.018 * s + 0.010 * s, 0.112 * s, 0.045 * s), at + v3(x - toe * 0.018 * s - 0.010 * s, 0.112 * s, 0.045 * s), rgb(color == 0xF4F1E8 ? 0xD8402C : 0xFFF7E6), plain(12));
        m.egg(at + v3(toe * (0.12 - 0.20 * <f32>i) * s, 0.010 * s, 0.02 * s), 0.012 * s, 0.016 * s, 0.012 * s, 6, 4, rgb(sole), plain(5));
    }
}

export function bootShop(): Place {
    let p = new Place();
    let m = p.mesh;
    let colors: Array<u32> = [0xFF6A3D, 0x2FC9C0, 0xF7C23C, 0x22242E, 0x3E6FB0, 0xF4F1E8, 0xD8402C, 0x8E4FA8, 0x7DB84A];
    m.quad(v3(-5, 0, -2.6), v3(5, 0, -2.6), v3(5, 0, 6), v3(-5, 0, 6), rgb(0xC09A6C), pack(Stuff.floor, 1, 0, 0));
    m.quad(v3(-5, 0, -2.6), v3(5, 0, -2.6), v3(5, 4.4, -2.6), v3(-5, 4.4, -2.6), rgb(0x24405E), plain(13));
    for (let s: f32 = -1; s < 2; s += 2) {
        m.quad(v3(s * 5, 0, -2.6), v3(s * 5, 0, 6), v3(s * 5, 4.4, 6), v3(s * 5, 4.4, -2.6), rgb(0x1E3650), plain(12));
    }
    m.quad(v3(-5, 4.4, -2.6), v3(5, 4.4, -2.6), v3(5, 4.4, 6), v3(-5, 4.4, 6), rgb(0x2E4C6C), plain(13));
    box(m, v3(-2.2, 2.62, -2.58), v3(2.2, 3.30, -2.48), 0xF0593A, glow(9));
    words(m, v3(0, 2.75, -2.46), 0.42, Sign.boots, Ink.white);
    for (let r = 0; r < 4; r++) { // boots on every wall
        let y = 0.55 + <f32>r * 0.50;
        box(m, v3(-4.4, y - 0.05, -2.58), v3(4.4, y, -2.20), 0xF4EFE0, plain(12));
        box(m, v3(-4.4, y - 0.07, -2.24), v3(4.4, y - 0.05, -2.19), 0xFFE8A8, glow(9));
        for (let i = 0; i < 15; i++) {
            boot(m, v3(-4.15 + <f32>i * 0.59, y, -2.38), 1.35, colors[(i * 4 + r * 7) % 9], (i + r) % 2 == 0 ? 1 : -1);
        }
    }
    // The pair of the season, on a stand of its own; a bench; boxes.
    for (let s: f32 = -1; s < 2; s += 2) {
        let at = v3(s * 1.45, 0, -0.95);
        m.bar(at, at + v3(0, 0.95, 0), 0.30, 16, rgb(0xF4EFE0), plain(12));
        m.bar(at + v3(0, 0.95, 0), at + v3(0, 0.99, 0), 0.33, 16, rgb(0xFFE8A8), glow(9));
        boot(m, at + v3(0, 1.0, 0), 2.6, s < 0 ? 0xF7C23C : 0x2FC9C0, -s);
    }
    for (let i = 0; i < 6; i++) {
        box(m, v3(2.6 + <f32>(i % 2) * 0.48, <f32><i32>(i / 2) * 0.20, -1.5), v3(3.04 + <f32>(i % 2) * 0.48, <f32><i32>(i / 2) * 0.20 + 0.19, -1.15), colors[(i * 2) % 9], plain(6 + i % 3));
    }
    box(m, v3(-3.6, 0.32, -1.3), v3(-2.3, 0.44, -0.8), 0x8A5A34, plain(6));
    for (let i = 0; i < 4; i++) { // lamps
        box(m, v3(-3.4 + <f32>i * 2.1, 3.7, -1.6), v3(-2.9 + <f32>i * 2.1, 3.76, -1.4), 0xFFFFF0, glow(9));
    }
    return p;
}

// ---- The showroom: a pale floor that shines, and the town behind glass ----

export function showroom(): Place {
    let p = new Place();
    let m = p.mesh;
    m.quad(v3(-12, 0, -8), v3(12, 0, -8), v3(12, 0, 9), v3(-12, 0, 9), rgb(0xE4E2E0), pack(Stuff.floor, 1, 0, 0));
    m.quad(v3(-14, 0, -10), v3(14, 0, -10), v3(14, 8, -10), v3(-14, 8, -10), rgb(0xA8D8F4), glow(13));
    let looks: Array<u32> = [0x8FA9C8, 0xA9BFD6, 0x7E9CC0, 0xB9CBDC];
    for (let i = 0; i < 15; i++) {
        let x = -12.5 + <f32>i * 1.7;
        let h = 2.4 + <f32>((i * 7) % 6) * 0.62;
        box(m, v3(x, 0, -9.95), v3(x + 1.5, h, -9.85), looks[i % 4], glow(14));
        for (let j = 0; j < 4; j++) {
            box(m, v3(x + 0.18, h - 0.45 - <f32>j * 0.45, -9.84), v3(x + 1.32, h - 0.30 - <f32>j * 0.45, -9.83), 0xD6E6F2, glow(14));
        }
    }
    for (let i = 0; i < 7; i++) {
        m.egg(v3(-10 + <f32>i * 3.4, 0.4, -9.6), 1.5, 0.9, 0.2, 9, 6, rgb(i % 2 == 0 ? 0x56A95A : 0x3E8F4A), glow(13));
    }
    for (let i = -4; i <= 4; i++) {
        box(m, v3(<f32>i * 2.8 - 0.07, 0, -8.05), v3(<f32>i * 2.8 + 0.07, 5.2, -7.9), 0x2B3350, plain(9));
    }
    box(m, v3(-12, 3.6, -8.1), v3(12, 5.4, -7.8), 0x22305A, plain(10));
    words(m, v3(0, 3.92, -7.76), 0.95, Sign.autos, Ink.white);
    box(m, v3(-12, 0, -8.05), v3(12, 0.22, -7.9), 0x2B3350, plain(9));
    for (let s: f32 = -1; s < 2; s += 2) {
        m.quad(v3(s * 12, 0, -8), v3(s * 12, 0, 9), v3(s * 12, 5.4, 9), v3(s * 12, 5.4, -8), rgb(0xF4F1EC), plain(12));
        m.quad(v3(s * 12, 0, -10), v3(s * 12, 0, -8), v3(s * 12, 5.4, -8), v3(s * 12, 5.4, -10), rgb(0xF4F1EC), plain(12));
        // A round floor for each car, with a ring of light.
        let at = v3(s * 2.35, 0, -2.5);
        m.bar(at, at + v3(0, 0.10, 0), 2.75, 36, rgb(0xFFE8A8), glow(9));
        m.bar(at + v3(0, 0.10, 0), at + v3(0, 0.13, 0), 2.70, 36, rgb(0x3A4260), plain(10));
    }
    m.quad(v3(-12, 5.4, -8), v3(12, 5.4, -8), v3(12, 5.4, 9), v3(-12, 5.4, 9), rgb(0xDCE0EA), plain(13));
    for (let i = 0; i < 5; i++) {
        box(m, v3(-7 + <f32>i * 3.2, 4.9, -5.5), v3(-5.8 + <f32>i * 3.2, 4.96, -5.2), 0xFFFFF0, glow(9));
    }
    return p;
}

// ---- The hall with the cups: panels, a carpet, lamps on the badge ----

export function cupRoom(club: i32): Place {
    let p = new Place();
    let m = p.mesh;
    let kit = kKits[club];
    let wood: u32 = 0x5E3E2C;
    m.quad(v3(-9, 0, -4), v3(9, 0, -4), v3(9, 0, 9), v3(-9, 0, 9), rgb(0x6E4A34), pack(Stuff.floor, 1, 0, 0));
    m.quad(v3(-1.7, 0.012, -4), v3(1.7, 0.012, -4), v3(1.7, 0.012, 9), v3(-1.7, 0.012, 9), rgb(kit.shirt), pack(Stuff.floor, 2, 1, 0));
    m.quad(v3(-9, 0, -4), v3(9, 0, -4), v3(9, 6, -4), v3(-9, 6, -4), rgb(0x2C2A3E), plain(13));
    for (let i = -4; i <= 4; i++) {
        let x = <f32>i * 1.9;
        box(m, v3(x - 0.10, 0, -4), v3(x + 0.10, 4.6, -3.88), wood, plain(6));
        box(m, v3(x - 0.22, 3.30, -3.86), v3(x + 0.22, 3.36, -3.60), 0xFFE8A8, glow(9));
    }
    box(m, v3(-9, 0, -4), v3(9, 0.95, -3.90), wood, plain(7));
    box(m, v3(-9, 0.95, -4), v3(9, 1.02, -3.84), 0x8A5E40, plain(8));
    m.quad(v3(-9, 6, -4), v3(9, 6, -4), v3(9, 6, 9), v3(-9, 6, 9), rgb(0x1E1C2E), plain(13));
    // Glass cases left and right, full of small silver.
    for (let s: f32 = -1; s < 2; s += 2) {
        for (let i = 0; i < 2; i++) {
            let x = s * (2.85 + <f32>i * 1.9);
            box(m, v3(x - 0.72, 1.15, -3.99), v3(x + 0.72, 3.05, -3.93), 0x3E4668, glow(12));
            for (let r = 0; r < 3; r++) {
                let y = 1.22 + <f32>r * 0.60;
                box(m, v3(x - 0.72, y - 0.05, -3.94), v3(x + 0.72, y, -3.62), 0xB9C2CC, plain(9));
                for (let j = 0; j < 4; j++) {
                    let at = v3(x - 0.51 + <f32>j * 0.34, y, -3.76);
                    let gold = (j + r + i) % 3 != 0;
                    m.bar(at, at + v3(0, 0.05, 0), 0.07, 8, rgb(0x23202B), plain(10));
                    m.bar(at + v3(0, 0.05, 0), at + v3(0, 0.18, 0), 0.022, 6, rgb(gold ? 0xC9922A : 0xA9B4C0), plain(11));
                    m.egg(at + v3(0, 0.27, 0), 0.075, 0.11, 0.075, 9, 6, rgb(gold ? 0xF7C23C : 0xE2E8EE), plain(12));
                }
            }
        }
        m.quad(v3(s * 9, 0, -4), v3(s * 9, 0, 9), v3(s * 9, 6, 9), v3(s * 9, 6, -4), rgb(0x242236), plain(12));
    }
    box(m, v3(-1.25, 1.55, -3.96), v3(1.25, 4.05, -3.90), kit.shirt, plain(13));
    face(m, v3(-1.0, 1.80, -3.87), v3(1.0, 1.80, -3.87), 2.0, 255, pack(Stuff.badge, 6, club, 0));
    return p;
}

// ---- The training ground: a pitch between trees, and nobody in the way ----

export function buildYard(m: Mesh, club: i32): Counts {
    let c = new Counts();
    buildGoal(m, false);
    buildGoal(m, true);
    c.goals = <u32>m.index.length;
    let kit = kKits[club];
    let x: f32 = 29.5;
    let z0: f32 = -8.5;
    let z1 = kLong + 8.5;
    let dark = kit.shirt;
    let rail = rgb(0xE8ECEE);
    // The house of the club, behind the far goal.
    let hz: f32 = -25;
    m.quad(v3(-19, 0, hz), v3(11, 0, hz), v3(11, 4.2, hz), v3(-19, 4.2, hz), rgb(0xF4F1E8), plain(13));
    m.quad(v3(-18, 0.3, hz + 0.05), v3(10, 0.3, hz + 0.05), v3(10, 2.7, hz + 0.05), v3(-18, 2.7, hz + 0.05), rgb(0x7FA9C8), pack(Stuff.glass, 12, 0, 0));
    box(m, v3(-20, 4.2, hz - 9), v3(12, 5.5, hz + 1.4), dark, plain(14));
    words(m, v3(-3, 4.40, hz + 1.44), 0.92, Sign.training, kit.shirt == 0x7CC6F2 ? Ink.navy : Ink.white);
    m.quad(v3(11, 0, hz - 8), v3(11, 0, hz), v3(11, 4.2, hz), v3(11, 4.2, hz - 8), rgb(0xE0DACE), plain(13));
    face(m, v3(-18.4, 5.7, hz + 1), v3(-14.8, 5.7, hz + 1), 3.6, 255, pack(Stuff.badge, 6, club, 0));
    box(m, v3(-25, 0, hz - 3), v3(-19, 6.8, hz + 0.6), shaded(0xF4F1E8, 0.94), plain(13));
    // Fence at the far end and down both sides, trees behind it.
    for (let i = 0; i < 20; i++) {
        let a = -x + <f32>i * x * 2 / 20;
        yardFence(m, v3(a, 0, z0), v3(a + x * 0.1, 0, z0), dark, i, rail);
    }
    for (let i = 0; i < 24; i++) {
        let q = (z1 - z0) / 24;
        let a = z0 + <f32>i * q;
        yardFence(m, v3(-x, 0, a), v3(-x, 0, a + q), dark, i, rail);
        yardFence(m, v3(x, 0, a), v3(x, 0, a + q), dark, i, rail);
    }
    for (let i = 0; i < 15; i++) {
        let a = z0 - 4 + <f32>i * 6.2;
        tree(m, v3(-x - 4.5 - 2 * random(), 0, a + 2 * random()), 7 + 3.5 * random(), i);
        tree(m, v3(x + 4.5 + 2 * random(), 0, a + 2 * random()), 7 + 3.5 * random(), i + 1);
        tree(m, v3(-46 + <f32>i * 6.6, 0, hz - 16 - 4 * random()), 9 + 4 * random(), i + 2);
    }
    for (let i = 0; i < 4; i++) {
        tree(m, v3(17 + <f32>i * 5.2, 0, hz + 3 * random()), 7 + 2 * random(), i);
        tree(m, v3(-30 - <f32>i * 5, 0, hz + 4 * random()), 7 + 2 * random(), i);
    }
    // High netting behind the goal, lights, cones, a bag of balls and men of wire.
    for (let i = -3; i <= 3; i++) {
        m.bar(v3(<f32>i * 5, 0, z0 - 0.4), v3(<f32>i * 5, 5.2, z0 - 0.4), 0.06, 6, rgb(0x3A4260), plain(9));
    }
    m.bar(v3(-15, 5.2, z0 - 0.4), v3(15, 5.2, z0 - 0.4), 0.04, 5, rgb(0x3A4260), plain(9));
    for (let s: f32 = -1; s < 2; s += 2) {
        for (let e = 0; e < 2; e++) {
            let at = v3(s * (x + 1.6), 0, e == 0 ? z0 + 5 : z1 - 22);
            m.bar(at, at + v3(0, 13, 0), 0.16, 7, rgb(0xB9C2CC), plain(9));
            box(m, at + v3(-0.2 - s * 0.5, 12.2, -1.3), at + v3(0.2 - s * 0.5, 13.8, 1.3), 0xFFF8E0, glow(9));
        }
    }
    let cones: Array<u32> = [0xF2742B, 0xF7D23C, 0x2F6FB5];
    for (let i = 0; i < 9; i++) {
        let at = v3(-24.5 + 0.2 * <f32>(i % 2), 0, 3 + <f32>i * 2.4);
        let c0 = rgb(cones[i % 3]);
        m.loft([new Ring(at, v3(0, 0, 0.17), v3(0.17, 0, 0), c0, plain(7)), new Ring(at + v3(0, 0.36, 0), v3(0, 0, 0.03), v3(0.03, 0, 0), c0, plain(7))], 8, true, true);
    }
    for (let i = 0; i < 8; i++) {
        m.egg(v3(15.5 + 0.24 * <f32>(i % 4), 0.11 + 0.19 * <f32><i32>(i / 4), -3.6 + 0.12 * <f32>(i % 3)), 0.11, 0.11, 0.11, 10, 7, rgb(0xF6F3EA), plain(12));
    }
    for (let i = 0; i < 4; i++) {
        let at = v3(9.5 + <f32>i * 0.95, 0, -5);
        m.bar(at, at + v3(0, 0.6, 0), 0.03, 5, rgb(0xB9C2CC), plain(9));
        m.egg(at + v3(0, 1.10, 0), 0.24, 0.55, 0.10, 9, 7, rgb(0xF7D23C), plain(7));
        m.egg(at + v3(0, 1.78, 0), 0.12, 0.16, 0.09, 8, 6, rgb(0xF7D23C), plain(7));
    }
    c.play = <u32>m.index.length;
    for (let i = 0; i < 20; i++) {
        let a = -x + <f32>i * x * 2 / 20;
        yardFence(m, v3(a, 0, z1), v3(a + x * 0.1, 0, z1), dark, i, rail);
    }
    for (let i = 0; i < 12; i++) {
        tree(m, v3(-36 + <f32>i * 6.6, 0, z1 + 6 + 3 * random()), 8 + 3 * random(), i);
    }
    houses(m);
    return c;
}

function yardFence(m: Mesh, a: Vector, b: Vector, color: u32, i: i32, rail: u32): void {
    let up = v3(0, 0.95, 0);
    if (i % 4 != 3) {
        m.quad(a + v3(0, 0.12, 0), b + v3(0, 0.12, 0), b + up, a + up, rgb(i % 4 == 1 ? 0xF4F1E8 : color), plain(7 + i % 2));
    }
    m.bar(a + v3(0, 1.02, 0), b + v3(0, 1.02, 0), 0.04, 5, rail, plain(9));
    m.bar(a, a + v3(0, 1.02, 0), 0.04, 5, rail, plain(9));
}

// A few who came to look over the fence.
export function yardPeople(blocks: Array<Block>): ArrayBuffer {
    let all: Array<u32> = [];
    for (let i = 0; i < 16; i++) {
        let far = i < 8;
        let q = far ? v3(-13 + <f32>i * 3.4 + random(), 0, -10.3) : v3(i % 2 == 0 ? -30.6 : 30.6, 0, 2 + <f32>(i - 8) * 4.5 + random());
        fan(all, q, far ? 0 : i % 2 == 0 ? Mathf.PI * 0.5 : -Mathf.PI * 0.5, kStreetWear[(i * 3) % 10], false, 0.9);
    }
    let b = new Block();
    b.count = 16;
    b.at = v3(0, 1, 10);
    b.wide = 60;
    b.legs = true;
    blocks.push(b);
    return bytesOf(all);
}
