// The still parts of the scene: goal, pitch, boards, stand and the crowd's seats.
import { Vector } from "rive/vector";
import { Mesh, Ring, pack, rgb } from "./mesh";
import { kGoalHalf, kGoalHeight, kNetDepth, kNetTop, kPostRadius } from "./physics";

export const kFanStride: i32 = 28;
const kStandZ: f32 = -7.4;
const kRowDeep: f32 = 0.80;
const kRowRise: f32 = 0.56;
const kStandY: f32 = 0.55;
const kRowCount: i32 = 25;

// Returns how many indices the goal takes: they come first, so that the
// shadow pass can draw it alone.
export function buildSet(m: Mesh): u32 {
    let white = rgb(0xF4F6F2);
    let grey = rgb(0x8C95A6);
    let frame = pack(0, 3, 0, 0);
    let x = kGoalHalf + kPostRadius;
    let h = kGoalHeight + kPostRadius;
    m.bar(Vector.xyz(-x, 0, 0), Vector.xyz(-x, h, 0), kPostRadius, 8, white, frame);
    m.bar(Vector.xyz(x, 0, 0), Vector.xyz(x, h, 0), kPostRadius, 8, white, frame);
    m.bar(Vector.xyz(-x - kPostRadius, h, 0), Vector.xyz(x + kPostRadius, h, 0), kPostRadius, 8, white, frame);
    for (let s = -1; s <= 1; s += 2) {
        let sx = <f32>s * x;
        m.bar(Vector.xyz(sx, h, 0), Vector.xyz(sx, h, -kNetTop), 0.03, 5, grey, frame);
        m.bar(Vector.xyz(sx, h, -kNetTop), Vector.xyz(sx, 0, -kNetDepth), 0.03, 5, grey, frame);
        m.bar(Vector.xyz(sx, 0.03, 0), Vector.xyz(sx, 0.03, -kNetDepth), 0.03, 5, grey, frame);
    }
    m.bar(Vector.xyz(-x, 0.03, -kNetDepth), Vector.xyz(x, 0.03, -kNetDepth), 0.03, 5, grey, frame);
    let goal = <u32>m.index.length;

    // Pitch.
    let grass = pack(1, 1, 0, 0);
    m.quad(Vector.xyz(-45, 0, 60), Vector.xyz(45, 0, 60), Vector.xyz(45, 0, -8), Vector.xyz(-45, 0, -8), white, grass);
    // Boards.
    let colours: Array<u32> = [0x1F7A8C, 0xE4572E, 0x2E294E, 0xD9A441];
    for (let i = 0; i < 12; i++) {
        let left = -26.4 + <f32>i * 4.4;
        let c = rgb(colours[i % 4]);
        m.quad(Vector.xyz(left, 0, -5), Vector.xyz(left + 4.32, 0, -5), Vector.xyz(left + 4.32, 0.9, -5.1),
            Vector.xyz(left, 0.9, -5.1), c, pack(2, 4 + (i & 1), 0, 0));
    }
    // Stand: a dark step under each row, a wall in front and a roof's edge.
    let wall = rgb(0x232A44);
    m.quad(Vector.xyz(-45, 0, kStandZ + 0.5), Vector.xyz(45, 0, kStandZ + 0.5), Vector.xyz(45, kStandY + 0.25, kStandZ + 0.5),
        Vector.xyz(-45, kStandY + 0.25, kStandZ + 0.5), wall, pack(3, 6, 0, 0));
    for (let r = 0; r <= kRowCount; r++) {
        let z = kStandZ - <f32>r * kRowDeep;
        let y = kStandY + <f32>r * kRowRise;
        let c = rgb(0x191D33);
        m.quad(Vector.xyz(-45, y - kRowRise, z + 0.4), Vector.xyz(45, y - kRowRise, z + 0.4),
            Vector.xyz(45, y, z + 0.4), Vector.xyz(-45, y, z + 0.4), c, pack(3, 7, 0, 0));
        m.quad(Vector.xyz(-45, y, z + 0.4), Vector.xyz(45, y, z + 0.4),
            Vector.xyz(45, y, z - 0.4), Vector.xyz(-45, y, z - 0.4), c, pack(3, 7, 0, 0));
    }
    return goal;
}

// One supporter, about 1.2 m from the seat up. skin.x is how far a vertex
// rises with the arms; the slot picks skin, shirt or hair.
export function buildFan(m: Mesh): void {
    let shirt = pack(1, 0, 0, 0);
    let body: Array<Ring> = [];
    let ys: Array<f32> = [0.80, 0.70, 0.30, -0.10];
    let rx: Array<f32> = [0.09, 0.225, 0.235, 0.21];
    let rz: Array<f32> = [0.07, 0.12, 0.15, 0.14];
    for (let i = 0; i < ys.length; i++) {
        body.push(new Ring(Vector.xyz(0, ys[i], 0), Vector.xyz(rx[i], 0, 0), Vector.xyz(0, 0, rz[i]), 0, shirt));
    }
    m.loft(body, 7, true, false);
    m.egg(Vector.xyz(0, 0.99, 0.02), 0.155, 0.185, 0.16, 7, 5, 0, pack(0, 0, 0, 0));
    m.egg(Vector.xyz(0, 1.06, -0.03), 0.170, 0.155, 0.165, 7, 4, 0, pack(2, 0, 0, 0));
    for (let s = -1; s <= 1; s += 2) {
        let x = <f32>s * 0.27;
        let arm: Array<Ring> = [
            new Ring(Vector.xyz(x * 0.86, 0.70, 0), Vector.xyz(0.055, 0, 0), Vector.xyz(0, 0, 0.06), pack(0, 0, 0, 0), shirt),
            new Ring(Vector.xyz(x, 0.45, 0.06), Vector.xyz(0.05, 0, 0), Vector.xyz(0, 0, 0.05), pack(190, 0, 0, 0), pack(0, 0, 0, 0)),
            new Ring(Vector.xyz(x, 0.32, 0.10), Vector.xyz(0.05, 0, 0), Vector.xyz(0, 0, 0.05), pack(255, 0, 0, 0), pack(0, 0, 0, 0)),
        ];
        m.loft(arm, 5, false, true);
    }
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
    // Mostly the home side's teal and cream, with a scatter of plain clothes.
    let home: Array<u32> = [0x1BA39C, 0x17857F, 0x23C0B5, 0xF3EAD0, 0xFF7A59, 0x1BA39C];
    let plain: Array<u32> = [0x3C4A74, 0x9AA3B8, 0xC23B4E, 0xE0B04A, 0x6A4C93, 0xE8E4DC, 0x2F3446];
    let skins: Array<u32> = [0xF0C39A, 0xD99E6B, 0xB97B4B, 0x8A5633, 0xE8B184, 0x65402A];
    let hairs: Array<u32> = [0x1B1512, 0x33231A, 0x5A3A22, 0x14121A, 0xB98A4A, 0x1BA39C, 0xF3EAD0];
    seed = 77;
    let across = 58;
    let bytes = new ArrayBuffer(kRowCount * across * kFanStride);
    let at = changetype<usize>(bytes);
    for (let r = 0; r < kRowCount; r++) {
        for (let c = 0; c < across; c++) {
            let x = (<f32>c - <f32>across * 0.5 + (r % 2 == 0 ? <f32>0.5 : 0)) * 0.50 + (random() - 0.5) * 0.14;
            store<f32>(at, x);
            store<f32>(at, kStandY + <f32>r * kRowRise + random() * 0.10, 4);
            store<f32>(at, kStandZ - <f32>r * kRowDeep + (random() - 0.5) * 0.16, 8);
            store<f32>(at, random(), 12);
            store<u32>(at, rgb(random() < 0.68 ? pick(home) : pick(plain)), 16);
            store<u32>(at, rgb(pick(skins)), 20);
            store<u32>(at, rgb(pick(hairs)), 24);
            at += kFanStride;
        }
    }
    return bytes;
}
