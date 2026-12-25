// The places of the films: the street to the ground, an airport, a room for
// the press, a locker room, and the board that a team stands on.
import { Vector } from "rive/vector";
import { Block, Ground, Ink, Stuff, box, bytesOf, face, fan, kGrounds, random, write } from "./grounds";
import { kKits } from "./kit";
import { Mesh, pack, rgb } from "./mesh";
import { Sign } from "./signs";

// What Gfx.stage() takes: things that stand still, and the people there.
export class Place {
    mesh: Mesh = new Mesh();
    people: Array<u32> = [];
    blocks: Array<Block> = [];
    shadows: i32 = 0;       // the first this many indices throw shadows
    private from: i32 = 0;

    get bytes(): ArrayBuffer { return bytesOf(this.people); }

    // Everybody since the last call, who are seen or not together. `legs`
    // for those who are seen down to their feet.
    crowd(at: Vector, wide: f32, legs: bool = false): void {
        let b = new Block();
        b.first = this.from;
        b.count = this.people.length / 7 - this.from;
        b.at = at;
        b.wide = wide;
        b.legs = legs;
        this.from += b.count;
        this.blocks.push(b);
    }
}

const kPlainShirts: Array<u32> = [0xF6E9CC, 0x33507E, 0x5C5F6E, 0x7A4B7A, 0x8C8274, 0x3E4A44];
const kVest: u32 = 0xC8F02A;
const kSteel: u32 = 0xB9C2CC;

function shirtOf(g: Ground, own: f32): u32 {
    return random() < own ? g.shirts[<i32>(random() * random() * <f32>g.shirts.length)] : kPlainShirts[<i32>(random() * 6) % 6];
}

function plain(id: i32): u32 { return pack(Stuff.plain, id, 0, 0); }

function v3(x: f32, y: f32, z: f32): Vector { return Vector.xyz(x, y, z); }

// A cloth on a stick that somebody holds up.
function banner(m: Mesh, p: Vector, tall: f32, wide: f32, color: u32, second: u32, turn: f32): void {
    let across = v3(Mathf.cos(turn), 0, -Mathf.sin(turn));
    m.bar(p, p + v3(0, tall, 0), 0.022, 5, rgb(0xE8D9B8), plain(12));
    let y = tall - wide * 0.62;
    let n = 4;
    for (let i = 0; i < n; i++) {
        let a = across * (wide * <f32>i / <f32>n);
        let b = across * (wide * <f32>(i + 1) / <f32>n);
        let k = m.vertexCount;
        m.quad(p + a + v3(0, y, 0), p + b + v3(0, y, 0), p + b + v3(0, tall, 0), p + a + v3(0, tall, 0), rgb(i % 2 == 0 ? color : second), 0);
        for (let c: u32 = 0; c < 4; c++) { // looser the further out
            m.verts[<i32>(k + c) * 8 + 7] = pack(Stuff.flag, 13, 0, 60 * (i + (c == 1 || c == 2 ? 1 : 0)));
        }
    }
}

// ---- The street from the near end of the ground, along x = 0 ----

export const kStreetFrom: f32 = 124;
export const kStreetTo: f32 = 214;

export function street(club: i32): Place {
    let p = new Place();
    let m = p.mesh;
    let g = kGrounds[club];
    let kit = kKits[club];
    let light: u32 = club == 5 || club == 3 ? 0xFFF6E4 : kit.trim;
    let walls: Array<u32> = [0xC58B68, 0xE2D6BE, 0xA9694E, 0xD8B48C, 0xB9A9A0, 0xCFC3B4, 0x9C5F4A];
    let edge: f32 = 3.95;
    let tall: f32 = 1.06;
    for (let s: f32 = -1; s < 2; s += 2) {
        // Paving, kerbs, and barriers hung with cloth in the club's colours.
        m.quad(v3(s * edge, 0.03, kStreetFrom - 8), v3(s * 11, 0.03, kStreetFrom - 8), v3(s * 11, 0.03, kStreetTo + 14), v3(s * edge, 0.03, kStreetTo + 14), rgb(0xB9AFA6), pack(Stuff.floor, 1, 0, 0));
        let long: f32 = 2.5;
        for (let z = kStreetFrom; z < kStreetTo; z += long) {
            let i = <i32>((z - kStreetFrom) / long);
            let x = s * edge;
            let color = i % 6 == 2 ? light : kit.shirt;
            m.quad(v3(x, 0.12, z + 0.05), v3(x, 0.12, z + long - 0.05), v3(x, tall, z + long - 0.05), v3(x, tall, z + 0.05), rgb(color), plain(7 + i % 2));
            m.bar(v3(x, tall, z), v3(x, tall, z + long), 0.028, 5, rgb(kSteel), plain(9));
            m.bar(v3(x, 0, z + 0.05), v3(x, tall, z + 0.05), 0.024, 5, rgb(kSteel), plain(9));
            if (i % 6 == 2) {
                let q = v3(x - s * 0.02, 0.16, 0);
                face(m, q + v3(0, 0, z + long * 0.5 + s * 0.40), q + v3(0, 0, z + long * 0.5 - s * 0.40), 0.80, 255, pack(Stuff.badge, 6, club, 0));
            }
        }
        // Houses shoulder to shoulder, with shops below.
        let k = s > 0 ? 3 : 0;
        let z = kStreetFrom - 6;
        while (z < kStreetTo + 12) {
            let w = 8 + random() * 5;
            let h = 10.5 + random() * 6.5;
            let c = rgb(walls[k % walls.length]);
            let x = s * 11;
            let back = s * 20;
            let sides = pack(Stuff.houses, 13, 1, 0);
            m.quad(v3(x, 3.4, z), v3(x, 3.4, z + w), v3(x, h, z + w), v3(x, h, z), c, sides);
            m.quad(v3(x, 0, z), v3(x, 0, z + w), v3(x, 3.4, z + w), v3(x, 3.4, z), rgb(0x3A4A60), pack(Stuff.glass, 13, 1, 1));
            for (let e = 0; e < 2; e++) {
                let ze = z + <f32>e * w;
                m.quad(v3(x, 0, ze), v3(back, 0, ze), v3(back, h, ze), v3(x, h, ze), c, plain(13));
            }
            box(m, v3(Mathf.min(x - s * 0.35, back), h - 0.1, z), v3(Mathf.max(x - s * 0.35, back), h + 0.45, z + w), 0xE9E1D2, plain(14));
            // An awning, and a flag from the first floor of every other one.
            let awn = k % 2 == 0 ? kit.shirt : light;
            m.quad(v3(x, 3.5, z + 0.5), v3(x, 3.5, z + w - 0.5), v3(x - s * 1.1, 2.9, z + w - 0.5), v3(x - s * 1.1, 2.9, z + 0.5), rgb(awn), plain(15));
            if (k % 2 == 1) {
                let q = v3(x - s * 0.05, 5.2, z + w * 0.5);
                let out = q + v3(-s * 1.7, 1.1, 0);
                m.bar(q, out, 0.04, 5, rgb(0xE8D9B8), plain(12));
                for (let j = 0; j < 3; j++) {
                    let a = Vector.lerp(q, out, 0.25 + <f32>j * 0.25);
                    let b = Vector.lerp(q, out, 0.50 + <f32>j * 0.25);
                    let at = m.vertexCount;
                    m.quad(a - v3(0, 1.7, 0), b - v3(0, 1.7, 0), b, a, rgb(j % 2 == 0 ? kit.shirt : light), 0);
                    for (let n: u32 = 0; n < 4; n++) {
                        m.verts[<i32>(at + n) * 8 + 7] = pack(Stuff.flag, 13, 0, n < 2 ? 160 : 0);
                    }
                }
            }
            z += w;
            k++;
        }
        // The people, close together, a little higher the further back.
        for (let a = kStreetFrom; a < kStreetTo; a += 7.5) {
            for (let r = 0; r < 9; r++) {
                for (let u: f32 = 0.2; u < 7.3; u += 0.60) {
                    if (random() < 0.07 + <f32>r * 0.02) {
                        continue;
                    }
                    let x = edge + 0.42 + <f32>r * 0.66 + random() * 0.18;
                    let y = 0.03 + <f32>r * 0.055;
                    let q = v3(s * x, y, a + u + random() * 0.2);
                    // They look at who is coming down the street.
                    fan(p.people, q, -s * (0.95 + random() * 0.5), shirtOf(g, 0.80), false, 0.45 + 0.55 * random());
                    if (r > 0 && random() < 0.055) {
                        banner(m, q + v3(0.2, 1.15, 0), 1.7 + random() * 1.1, 0.9 + random() * 0.8, kit.shirt, random() < 0.5 ? light : kit.shorts, random() * 1.2 - 0.6);
                    }
                }
            }
            p.crowd(v3(s * 7, 1, a + 3.75), 5.5);
            // Stewards on the road, their backs to it.
            fan(p.people, v3(s * (edge - 0.5), 0, a + 1.2), s * 1.4, kVest, false, 1);
            fan(p.people, v3(s * (edge - 0.5), 0, a + 5.0), s * 1.7, kVest, false, 1);
            p.crowd(v3(s * edge, 1, a + 3.75), 4.5, true);
        }
    }
    // Over the street hangs a cheer.
    for (let i = 0; i < 2; i++) {
        let z = 146 + <f32>i * 34;
        let y: f32 = 8.2;
        box(m, v3(-10.9, y + 1.75, z - 0.04), v3(10.9, y + 1.83, z + 0.04), kSteel, plain(12));
        m.quad(v3(-7.2, y, z), v3(7.2, y, z), v3(7.2, y + 1.7, z), v3(-7.2, y + 1.7, z), rgb(kit.shirt), plain(15));
        write(m, v3(-6.6, y + 0.45, z + 0.05), v3(6.6, y + 0.45, z + 0.05), 0.80, g.chants[g.chants.length - 1], light == 0x1D2C5E ? Ink.navy : Ink.white);
    }
    return p;
}

// ---- The arrivals hall. He walks out of it towards +z ----

export function airport(club: i32): Place {
    let p = new Place();
    let m = p.mesh;
    let g = kGrounds[club];
    let kit = kKits[club];
    let far: f32 = -9;
    let near: f32 = 16;
    let half: f32 = 5.6;
    let top: f32 = 5.4;
    m.quad(v3(-half, 0, far), v3(half, 0, far), v3(half, 0, near), v3(-half, 0, near), rgb(0xCFC8BE), pack(Stuff.floor, 1, 0, 0));
    // The far wall round a wide door, and what lies behind it.
    let wall = rgb(0xE9E4D8);
    for (let s: f32 = -1; s < 2; s += 2) {
        m.quad(v3(s * 2.1, 0, far), v3(s * half, 0, far), v3(s * half, top, far), v3(s * 2.1, top, far), wall, plain(14));
        // Tall windows to either side, with the light of the runway.
        for (let z = far; z < near; z += 2.5) {
            m.quad(v3(s * half, 0.5, z + 0.12), v3(s * half, 0.5, z + 2.38), v3(s * half, 4.6, z + 2.38), v3(s * half, 4.6, z + 0.12), rgb(0xBFE3F2), pack(Stuff.lamp, 13, 2, 0));
            box(m, v3(s * half - 0.12, 0, z - 0.12), v3(s * half + 0.12, top, z + 0.12), 0xF4F1E8, plain(14));
            box(m, v3(s * half - 0.05, 2.5, z), v3(s * half + 0.05, 2.62, z + 2.5), 0xF4F1E8, plain(14));
        }
        m.quad(v3(s * half, 0, far), v3(s * half, 0, near), v3(s * half, 0.5, near), v3(s * half, 0.5, far), wall, plain(14));
        m.quad(v3(s * half, 4.6, far), v3(s * half, 4.6, near), v3(s * half, top, near), v3(s * half, top, far), wall, plain(14));
        // A door that slid open.
        box(m, v3(s * 2.1 - 0.1, 0, far + 0.05), v3(s * 2.1 + 0.1, 3.1, far + 0.2), 0x8E99AE, plain(12));
        // Barriers, and who waits behind them.
        let x = s * 1.5;
        for (let z: f32 = -7; z < 13; z += 2) {
            m.quad(v3(x, 0.10, z + 0.04), v3(x, 0.10, z + 1.96), v3(x, 0.96, z + 1.96), v3(x, 0.96, z + 0.04), rgb(<i32>z % 4 == 1 ? kit.shirt : 0x2C3560), plain(7));
            m.bar(v3(x, 1.0, z), v3(x, 1.0, z + 2), 0.026, 5, rgb(kSteel), plain(9));
            m.bar(v3(x, 0, z), v3(x, 1.0, z), 0.024, 5, rgb(kSteel), plain(9));
        }
        for (let b = 0; b < 3; b++) {
            let from = -7 + <f32>b * 6.6;
            for (let r = 0; r < 5; r++) {
                for (let u: f32 = 0.15; u < 6.4; u += 0.56) {
                    if (random() < 0.05 + 0.03 * <f32>r) {
                        continue;
                    }
                    let q = v3(s * (1.90 + <f32>r * 0.60 + random() * 0.14), <f32>r * 0.07, from + u + random() * 0.18);
                    fan(p.people, q, -s * (Mathf.PI * 0.5 + 0.5 * random()), shirtOf(g, 0.72), false, 0.6 + 0.4 * random());
                }
            }
            p.crowd(v3(s * 3.2, 1, from + 3), 4.2, true);
        }
        // Boards held up to greet him.
        for (let i = 0; i < 3; i++) {
            let q = v3(s * (2.55 + <f32>(i % 2) * 0.5), 0, -3.4 + <f32>i * 4.6 + (s > 0 ? <f32>1.6 : 0));
            let y: f32 = 1.95 + <f32>(i % 2) * 0.2;
            m.bar(q + v3(0, 1.2, 0), q + v3(0, y, 0), 0.02, 5, rgb(0xE8D9B8), plain(12));
            m.quad(q + v3(-0.42, y, 0.02), q + v3(0.42, y, 0.02), q + v3(0.42, y + 0.40, 0.02), q + v3(-0.42, y + 0.40, 0.02), rgb(i == 1 ? kit.shirt : 0xFFF8EA), plain(10));
            if (i == 1) {
                face(m, q + v3(-0.17, y + 0.03, 0.04), q + v3(0.17, y + 0.03, 0.04), 0.34, 255, pack(Stuff.badge, 10, club, 0));
            } else {
                write(m, q + v3(-0.36, y + 0.14, 0.04), q + v3(0.36, y + 0.14, 0.04), 0.125, Sign.welcome, Ink.red);
            }
        }
    }
    m.quad(v3(-2.1, 3.1, far), v3(2.1, 3.1, far), v3(2.1, top, far), v3(-2.1, top, far), wall, plain(14));
    m.quad(v3(-half, 0, far - 5), v3(half, 0, far - 5), v3(half, 0, far), v3(-half, 0, far), rgb(0xB9B2A8), pack(Stuff.floor, 1, 0, 0));
    m.quad(v3(-half, 0, far - 5), v3(half, 0, far - 5), v3(half, top, far - 5), v3(-half, top, far - 5), rgb(0xD3CCBE), plain(13));
    // Suitcases go round behind the door.
    box(m, v3(-4, 0.3, far - 3.4), v3(4, 0.62, far - 2.4), 0x3B4048, plain(12));
    let cases: Array<u32> = [0xC8443F, 0x2F6FB5, 0xF2B632, 0x3E4A44, 0x7A4B7A, 0x1F8F8C];
    for (let i = 0; i < 6; i++) {
        let x = -1.9 + <f32>i * 0.74;
        box(m, v3(x, 0.62, far - 3.2), v3(x + 0.56, 1.0 + 0.14 * <f32>(i % 3), far - 2.7), cases[i], plain(9 + i % 2));
    }
    // The sign over it all, and a board of flights to either side.
    box(m, v3(-2.5, 3.35, far + 0.5), v3(2.5, 4.35, far + 0.62), 0x1B1D26, plain(10));
    write(m, v3(-1.05, 3.66, far + 0.65), v3(1.55, 3.66, far + 0.65), 0.47, Sign.arrivals, Ink.gold);
    let gold = rgb(0xFFC93C);
    m.quad(v3(-2.2, 3.80, far + 0.65), v3(-1.75, 3.80, far + 0.65), v3(-1.75, 3.92, far + 0.65), v3(-2.2, 3.92, far + 0.65), gold, pack(Stuff.lamp, 11, 0, 0));
    m.quad(v3(-1.82, 3.64, far + 0.65), v3(-1.52, 3.86, far + 0.65), v3(-1.52, 3.86, far + 0.65), v3(-1.82, 4.08, far + 0.65), gold, pack(Stuff.lamp, 11, 0, 0));
    for (let s: f32 = -1; s < 2; s += 2) {
        box(m, v3(s * 4.0 - 1.0, 2.7, far + 0.3), v3(s * 4.0 + 1.0, 4.4, far + 0.42), 0x1B1D26, plain(10));
        for (let i = 0; i < 6; i++) {
            let y = 4.14 - <f32>i * 0.24;
            let w = 0.5 + 0.5 * random();
            m.quad(v3(s * 4.0 - 0.85, y, far + 0.44), v3(s * 4.0 - 0.85 + w, y, far + 0.44), v3(s * 4.0 - 0.85 + w, y + 0.10, far + 0.44), v3(s * 4.0 - 0.85, y + 0.10, far + 0.44), gold, pack(Stuff.lamp, 11, 2, 0));
            m.quad(v3(s * 4.0 + 0.5, y, far + 0.44), v3(s * 4.0 + 0.85, y, far + 0.44), v3(s * 4.0 + 0.85, y + 0.10, far + 0.44), v3(s * 4.0 + 0.5, y + 0.10, far + 0.44), rgb(0xBFE9C8), pack(Stuff.lamp, 11, 2, 0));
        }
    }
    // A ceiling with strips of light.
    m.quad(v3(-half, top, far - 5), v3(half, top, far - 5), v3(half, top, near), v3(-half, top, near), rgb(0xDAD5CA), plain(13));
    for (let z = far; z < near; z += 3) {
        m.quad(v3(-3.6, top - 0.03, z), v3(3.6, top - 0.03, z), v3(3.6, top - 0.03, z + 0.35), v3(-3.6, top - 0.03, z + 0.35), rgb(0xFFFDF2), pack(Stuff.lamp, 13, 2, 0));
    }
    return p;
}

// ---- The room for the press: a desk before a wall with the badge ----

export function pressRoom(club: i32): Place {
    let p = new Place();
    let m = p.mesh;
    let g = kGrounds[club];
    let kit = kKits[club];
    m.quad(v3(-6, 0, -2.4), v3(6, 0, -2.4), v3(6, 0, 7), v3(-6, 0, 7), rgb(0x4A4E62), pack(Stuff.floor, 1, 1, 0));
    m.quad(v3(-6, 0, -2.4), v3(6, 0, -2.4), v3(6, 6, -2.4), v3(-6, 6, -2.4), rgb(kit.shirt), plain(13));
    for (let s: f32 = -1; s < 2; s += 2) {
        m.quad(v3(s * 1.55, 0, -2.36), v3(s * 1.75, 0, -2.36), v3(s * 1.75, 6, -2.36), v3(s * 1.55, 6, -2.36), rgb(kit.trim), plain(13));
    }
    face(m, v3(-0.75, 2.35, -2.32), v3(0.75, 2.35, -2.32), 1.5, 255, pack(Stuff.badge, 6, club, 0));
    write(m, v3(-1.25, 2.02, -2.32), v3(1.25, 2.02, -2.32), 0.26, g.chants[0], kit.shirt == 0x7CC6F2 ? Ink.navy : Ink.white);
    box(m, v3(-2.2, 0, 0.30), v3(2.2, 0.80, 1.05), 0x6B4630, pack(Stuff.plain, 8, 0, 0));
    box(m, v3(-2.3, 0.80, 0.22), v3(2.3, 0.87, 1.14), 0x8A5E40, plain(9));
    m.quad(v3(-0.9, 0.12, 1.07), v3(0.9, 0.12, 1.07), v3(0.9, 0.70, 1.07), v3(-0.9, 0.70, 1.07), rgb(0xFFF8EA), plain(10));
    write(m, v3(-0.76, 0.32, 1.09), v3(0.76, 0.32, 1.09), 0.24, Sign.welcome, Ink.navy);
    // The contract, microphones and water.
    m.quad(v3(-0.20, 0.885, 0.98), v3(0.20, 0.885, 0.98), v3(0.20, 0.885, 0.62), v3(-0.20, 0.885, 0.62), rgb(0xFFFDF4), plain(11));
    for (let i = 0; i < 3; i++) {
        let x = (<f32>i - 1) * 0.92 + 0.30;
        m.bar(v3(x, 0.87, 0.88), v3(x - 0.06, 1.10, 0.74), 0.012, 5, rgb(0x22242E), plain(12));
        m.egg(v3(x - 0.06, 1.13, 0.72), 0.034, 0.045, 0.034, 8, 6, rgb(0x22242E), plain(12));
        m.bar(v3(x - 0.62, 0.87, 0.72), v3(x - 0.62, 1.06, 0.72), 0.034, 8, rgb(0xAEE0F2), plain(11));
        m.bar(v3(x - 0.62, 1.06, 0.72), v3(x - 0.62, 1.09, 0.72), 0.018, 6, rgb(0xF6F3EA), plain(12));
    }
    return p;
}

// ---- The place he leaves: his peg in an empty locker room ----

export function lockerRoom(club: i32): Place {
    let p = new Place();
    let m = p.mesh;
    let kit = kKits[club];
    let wood = 0x9A6440;
    m.quad(v3(-5, 0, -1.2), v3(5, 0, -1.2), v3(5, 0, 5), v3(-5, 0, 5), rgb(0x6A7086), pack(Stuff.floor, 1, 1, 0));
    m.quad(v3(-5, 0, -1.2), v3(5, 0, -1.2), v3(5, 4.2, -1.2), v3(-5, 4.2, -1.2), rgb(0x3E4458), plain(13));
    for (let i = -3; i <= 3; i++) {
        let x = <f32>i * 1.32;
        box(m, v3(x - 0.05, 0, -1.2), v3(x + 0.05, 2.75, -0.42), wood, plain(6));
        if (i < 3) {
            box(m, v3(x + 0.05, 2.32, -1.2), v3(x + 1.27, 2.38, -0.46), 0xB07850, plain(7));
            box(m, v3(x + 0.05, 2.75, -1.2), v3(x + 1.27, 3.05, -0.44), kit.shirt, plain(8));
            face(m, v3(x + 0.50, 2.78, -0.42), v3(x + 0.74, 2.78, -0.42), 0.24, 255, pack(Stuff.badge, 9, club, 0));
            m.bar(v3(x + 0.05, 2.16, -0.80), v3(x + 1.27, 2.16, -0.80), 0.018, 6, rgb(kSteel), plain(9));
            m.quad(v3(x + 0.2, 2.31, -0.50), v3(x + 1.1, 2.31, -0.50), v3(x + 1.1, 2.31, -0.58), v3(x + 0.2, 2.31, -0.58), rgb(0xFFF6D8), pack(Stuff.lamp, 9, 2, 0));
        }
    }
    box(m, v3(-5, 0.44, -1.0), v3(5, 0.52, 0.02), 0xB98458, plain(10));
    box(m, v3(-5, 0.10, -0.9), v3(5, 0.44, -0.72), 0x70462C, plain(6));
    // His things, packed: a box with its lid on, another one, and three balls.
    box(m, v3(0.16, 0.52, -0.72), v3(0.62, 0.80, -0.28), 0xD9B98A, plain(12));
    box(m, v3(0.13, 0.80, -0.75), v3(0.65, 0.87, -0.25), 0xC49C68, plain(11));
    box(m, v3(0.28, 0.87, -0.66), v3(0.50, 0.98, -0.40), 0x2C3560, plain(12));
    for (let i = 0; i < 3; i++) {
        m.egg(v3(-0.72 + <f32>i * 0.27, 0.64, -0.30 + <f32>(i % 2) * 0.05), 0.12, 0.12, 0.12, 14, 9, rgb(i == 1 ? kit.shirt : 0xF6F3EA), plain(11 + i));
    }
    face(m, v3(-0.98, 1.30, -1.14), v3(-0.34, 1.30, -1.14), 0.64, 255, pack(Stuff.badge, 6, club, 0));
    // A bag on the floor.
    m.bar(v3(-0.75, 0.20, 0.62), v3(0.10, 0.20, 0.62), 0.20, 12, rgb(kit.shorts == kit.shirt ? 0x23202B : kit.shorts), plain(12));
    m.bar(v3(-0.50, 0.41, 0.62), v3(-0.16, 0.41, 0.62), 0.03, 6, rgb(0xF6F3EA), plain(13));
    return p;
}

// ---- Where he lives: from a rented room to a villa ----

export function homeRoom(level: i32, cups: i32): Place {
    let p = new Place();
    let m = p.mesh;
    let walls: Array<u32> = [0xB8A88A, 0xD8CDB8, 0x2A3044, 0xE8DCC8, 0xF0E4D0, 0xF6F0E4];
    let floors: Array<u32> = [0x7A6048, 0x9A7A5A, 0x3E4152, 0xC09A6C, 0xD8CDB8, 0xE4DACA];
    let skies: Array<u32> = [0x9AD0FF, 0x9AD0FF, 0x16224A, 0xAEDCFF, 0x8FD0F0, 0xFFB98A];
    let sofas: Array<u32> = [0x3A5A8A, 0x5A6A8A, 0xD8D2C4, 0x8A3A3A, 0x2F6B5E, 0xF4EFE0];
    let wall = walls[level];
    let wide: f32 = 3.0 + <f32>level * 0.5;
    let tall: f32 = 2.8 + <f32>level * 0.22;
    let back: f32 = -2.2;
    m.quad(v3(-wide, 0, back), v3(wide, 0, back), v3(wide, 0, 6), v3(-wide, 0, 6), rgb(floors[level]), pack(Stuff.floor, 1, 1, 0));
    m.quad(v3(-wide, 0, back), v3(wide, 0, back), v3(wide, tall, back), v3(-wide, tall, back), rgb(wall), plain(13));
    for (let s: f32 = -1; s < 2; s += 2) {
        m.quad(v3(s * wide, 0, back), v3(s * wide, 0, 6), v3(s * wide, tall, 6), v3(s * wide, tall, back), rgb(shaded(wall, 0.86)), plain(12));
    }
    box(m, v3(-wide, 0, back), v3(wide, 0.12, back + 0.04), shaded(wall, 0.7), plain(11));
    // A ceiling with two flat lamps.
    m.quad(v3(-wide, tall, back), v3(wide, tall, back), v3(wide, tall, 6), v3(-wide, tall, 6), rgb(shaded(wall, 1.06)), plain(13));
    for (let s: f32 = -1; s < 2; s += 2) {
        box(m, v3(s * wide * 0.5 - 0.35, tall - 0.06, -0.7), v3(s * wide * 0.5 + 0.35, tall - 0.01, -0.3), 0xFFF2C8, pack(Stuff.lamp, 9, 2, 2));
    }
    // The window grows with the rent, and so does what is seen from it.
    let w: f32 = level == 0 ? 0.55 : level == 1 ? 0.85 : wide * 0.80;
    let low: f32 = level < 2 ? 1.25 : 0.35;
    let high: f32 = level < 2 ? 2.25 : tall - 0.3;
    let mid: f32 = level < 2 ? -0.95 : 0;
    m.quad(v3(mid - w, low, back + 0.02), v3(mid + w, low, back + 0.02), v3(mid + w, high, back + 0.02), v3(mid - w, high, back + 0.02), rgb(skies[level]), pack(Stuff.lamp, 9, 2, 2));
    let z = back + 0.03;
    if (level == 1 || level == 2) { // towers
        for (let i = 0; i < 9; i++) {
            let x = mid - w + (<f32>i + 0.15) * w * 2 / 9;
            let h = low + (high - low) * (0.25 + 0.55 * <f32>((i * 37) % 10) / 10);
            box(m, v3(x, low, z), v3(x + w * 2 / 11, h, z + 0.01), level == 2 ? 0x2C3A66 : 0x7E9CC0, plain(14));
            if (level == 2) {
                for (let j = 0; j < 6; j++) {
                    let y = low + 0.15 + <f32>j * 0.22;
                    if (y < h - 0.1 && (i * 5 + j * 3) % 4 != 0) {
                        box(m, v3(x + 0.08, y, z + 0.012), v3(x + w * 0.1, y + 0.08, z + 0.016), 0xFFE8A0, pack(Stuff.lamp, 9, 2, 2));
                    }
                }
            }
        }
    } else if (level >= 3) { // grass, a pool, or the sea
        let sea = level == 5;
        box(m, v3(-w, low, z), v3(w, low + (sea ? <f32>0.95 : 0.55), z + 0.01), sea ? 0x2E7FA8 : 0x5FA84E, plain(14));
        if (level == 4) {
            box(m, v3(-w * 0.6, low + 0.10, z + 0.01), v3(w * 0.7, low + 0.38, z + 0.02), 0x46B8E0, plain(14));
        }
        if (sea) {
            m.egg(v3(w * 0.35, low + 1.05, z), 0.34, 0.34, 0.01, 18, 10, rgb(0xFFF0B8), pack(Stuff.lamp, 9, 2, 2));
            box(m, v3(-w, low + 0.55, z + 0.012), v3(w, low + 0.60, z + 0.018), 0x8FD0E0, plain(14));
        }
    }
    for (let i = 0; i <= (level < 2 ? 2 : 4); i++) {
        let x = mid - w + <f32>i * w * 2 / <f32>(level < 2 ? 2 : 4);
        box(m, v3(x - 0.03, low, back + 0.02), v3(x + 0.03, high, back + 0.09), level == 2 ? 0x3A4058 : 0xF6F0E4, plain(10));
    }
    box(m, v3(mid - w - 0.05, high, back + 0.02), v3(mid + w + 0.05, high + 0.07, back + 0.10), level == 2 ? 0x3A4058 : 0xF6F0E4, plain(10));
    // A bed at first, a sofa later.
    let c = sofas[level];
    if (level == 0) {
        box(m, v3(0.35, 0.10, -2.0), v3(2.5, 0.40, -1.0), 0x8A5A34, plain(6));
        box(m, v3(0.38, 0.40, -1.98), v3(2.48, 0.58, -1.02), 0xF4F0E4, plain(7));
        box(m, v3(1.0, 0.42, -2.0), v3(2.5, 0.62, -0.98), c, plain(8));
    } else {
        let to = Mathf.min(wide - 0.2, 2.7);
        box(m, v3(0.45, 0.16, -1.9), v3(to, 0.48, -0.95), c, plain(7));
        box(m, v3(0.45, 0.48, -2.0), v3(to, 0.98, -1.68), shaded(c, 0.88), plain(8));
        box(m, v3(0.32, 0.12, -1.95), v3(0.52, 0.68, -0.95), shaded(c, 0.78), plain(9));
        box(m, v3(to, 0.12, -1.95), v3(to + 0.2, 0.68, -0.95), shaded(c, 0.78), plain(9));
    }
    // What he has won, on a shelf to the left.
    box(m, v3(-wide + 0.05, 0.95, -1.5), v3(-wide + 0.42, 1.0, 1.0), 0x8A5A34, plain(6));
    for (let i = 0; i < Mathf.min(<f32>cups, 6); i++) {
        let at = v3(-wide + 0.24, 1.0, -1.3 + <f32>i * 0.40);
        m.egg(at + v3(0, 0.22, 0), 0.10, 0.12, 0.10, 12, 8, rgb(0xF7C23C), plain(12));
        m.bar(at, at + v3(0, 0.14, 0), 0.03, 8, rgb(0xC9922A), plain(11));
        m.bar(at, at + v3(0, 0.03, 0), 0.08, 10, rgb(0x23202B), plain(10));
    }
    // A plant, and a ball that is never far.
    m.bar(v3(-1.95, 0, -1.6), v3(-1.95, 0.30, -1.6), 0.16, 10, rgb(0xB5623C), plain(9));
    for (let i = 0; i < 6; i++) {
        let a = <f32>i * 1.05;
        m.egg(v3(-1.95 + Mathf.cos(a) * 0.17, 0.62 + 0.16 * <f32>(i % 3), -1.6 + Mathf.sin(a) * 0.17), 0.09, 0.26, 0.09, 8, 6, rgb(i % 2 == 0 ? 0x3E8F4A : 0x56A95A), plain(8));
    }
    m.egg(v3(-0.75, 0.12, -0.75), 0.12, 0.12, 0.12, 14, 9, rgb(0xF6F3EA), plain(12));
    return p;
}

// ---- The board: half a pitch, twelve metres wide, in a club's colour ----

export const kBoardX: f32 = 6.4;
export const kBoardZ: f32 = 11.6;

export function board(club: i32, middle: Vector): Place {
    let p = new Place();
    let m = p.mesh;
    let kit = kKits[club];
    let y: f32 = 0.05;
    let flat = pack(Stuff.plain, 1, 0, 0);
    let tile = (x0: f32, z0: f32, x1: f32, z1: f32, h: f32, color: u32, mid: Vector, mesh: Mesh, data: u32): void => {
        mesh.quad(mid + v3(x0, h, z1), mid + v3(x1, h, z1), mid + v3(x1, h, z0), mid + v3(x0, h, z0), rgb(color), data);
    };
    let deep = club == 2 ? 0x2C5E92 : kit.shirt;
    tile(-kBoardX - 0.35, -kBoardZ - 0.35, kBoardX + 0.35, kBoardZ + 0.35, y, 0xFFF7E2, middle, m, flat);
    let dark = shaded(deep, 0.62);
    for (let i = 0; i < 8; i++) {
        let a = -kBoardZ + <f32>i * kBoardZ * 0.25;
        tile(-kBoardX, a, kBoardX, a + kBoardZ * 0.25, y + 0.02, i % 2 == 0 ? dark : shaded(deep, 0.70), middle, m, pack(Stuff.floor, 1, 2, 0));
    }
    let w: f32 = 0.09;
    let chalk = shaded(deep, 1.5);
    let line = (x0: f32, z0: f32, x1: f32, z1: f32, mid: Vector, mesh: Mesh, color: u32, data: u32): void => {
        mesh.quad(mid + v3(x0, 0.09, z1), mid + v3(x1, 0.09, z1), mid + v3(x1, 0.09, z0), mid + v3(x0, 0.09, z0), rgb(color), data);
    };
    line(-kBoardX, -kBoardZ, kBoardX, -kBoardZ + w, middle, m, chalk, flat);
    for (let s: f32 = -1; s < 2; s += 2) {
        line(s * 3.6 - w * 0.5, kBoardZ - 3.4, s * 3.6 + w * 0.5, kBoardZ, middle, m, chalk, flat);
        line(s * 1.7 - w * 0.5, kBoardZ - 1.2, s * 1.7 + w * 0.5, kBoardZ, middle, m, chalk, flat);
    }
    line(-3.6, kBoardZ - 3.4, 3.6, kBoardZ - 3.4 + w, middle, m, chalk, flat);
    line(-1.7, kBoardZ - 1.2, 1.7, kBoardZ - 1.2 + w, middle, m, chalk, flat);
    for (let i = 0; i < 20; i++) {
        let a = <f32>i / 20 * Mathf.PI;
        let b = <f32>(i + 1) / 20 * Mathf.PI;
        let q = middle + v3(0, 0.09, -kBoardZ);
        m.quad(q + v3(Mathf.cos(a) * 2.2, 0, Mathf.sin(a) * 2.2), q + v3(Mathf.cos(b) * 2.2, 0, Mathf.sin(b) * 2.2),
            q + v3(Mathf.cos(b) * 2.3, 0, Mathf.sin(b) * 2.3), q + v3(Mathf.cos(a) * 2.3, 0, Mathf.sin(a) * 2.3), rgb(chalk), flat);
    }
    return p;
}

export function shaded(c: u32, k: f32): u32 {
    let r = <u32>Mathf.min(<f32>(c >> 16 & 255) * k + (k > 1 ? <f32>40 : 0), 255);
    let g = <u32>Mathf.min(<f32>(c >> 8 & 255) * k + (k > 1 ? <f32>40 : 0), 255);
    let b = <u32>Mathf.min(<f32>(c & 255) * k + (k > 1 ? <f32>40 : 0), 255);
    return r << 16 | g << 8 | b;
}
