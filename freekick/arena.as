// What lies between the grass and the stands of a ground: boards and corner
// flags. And the people far away, and what of all that is in the picture.
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Ink, write } from "./grounds";
import { kLong, kWide } from "./match";
import { Mesh, Ring, pack, rgb } from "./mesh";
import { Sign, kSignRatio, kSignSpan } from "./signs";

const kEdge: f32 = 28.2;      // where the side stands begin

export function buildFlags(m: Mesh, color: u32): void {
    for (let i = 0; i < 4; i++) {
        let fx: f32 = i < 2 ? -kWide : kWide;
        let fz: f32 = i % 2 == 0 ? 0 : kLong;
        m.bar(Vector.xyz(fx, 0, fz), Vector.xyz(fx, 1.5, fz), 0.028, 6, rgb(0xFFF6E0), pack(1, 6, 0, 0));
        m.quad(Vector.xyz(fx, 1.14, fz), Vector.xyz(fx + 0.46, 1.20, fz + 0.05), Vector.xyz(fx + 0.46, 1.44, fz + 0.05), Vector.xyz(fx, 1.5, fz), rgb(color), pack(1, 6, 0, 0));
    }
}

const kDoor: f32 = 2.1;

// Boards round the grass in flat colours; the shader paints shapes on them.
// They leave a way open in front of the tunnel: on side `way`, round `door`.
export function boards(m: Mesh, colors: Array<u32>, chants: Array<Sign>, way: i32 = -1, door: f32 = 0): void {
    let long: f32 = 5.6;
    let high: f32 = 0.92;
    for (let side = 0; side < 4; side++) {
        let ends = side < 2;
        let from: f32 = ends ? -kEdge + 2.2 : -3.6;
        let to: f32 = ends ? kEdge - 2.2 : kLong + 3.6;
        let at: f32 = side == 0 ? -3.6 : side == 1 ? kLong + 3.6 : side == 2 ? -kEdge + 2.2 : kEdge - 2.2;
        let n = <i32>Mathf.round((to - from) / long);
        let w = (to - from) / <f32>n;
        for (let i = 0; i < n; i++) {
            let a = from + <f32>i * w;
            let b = a + w - 0.05;
            let color = rgb(colors[(i * 5 + side * 2) % colors.length]);
            if (side == way && b > door - kDoor && a < door + kDoor) {
                let bit = pack(1, 7 + i % 2, 0, 0);
                let lean = (side == 2 ? <f32>-0.14 : 0.14);
                for (let e = 0; e < 2; e++) {
                    let p = e == 0 ? a : door + kDoor;
                    let q = e == 0 ? door - kDoor : b;
                    if (q - p > 0.4) {
                        m.quad(Vector.xyz(at, 0, p), Vector.xyz(at, 0, q), Vector.xyz(at + lean, high, q), Vector.xyz(at + lean, high, p), color, bit);
                    }
                }
                continue;
            }
            let kind = pack(2, 7 + i % 2, (i * 7 + side * 3) % 5, 0);
            // They lean back a little.
            let lean: f32 = 0.14;
            // Every third has a word on it.
            let s: f32 = side == 0 || side == 2 ? -1 : 1;
            if (i % 3 == 1) {
                let sign = chants[(i / 3) % chants.length];
                let tall: f32 = 0.60;
                let half = tall * kSignRatio * kSignSpan[sign] * 0.5;
                if (half > w * 0.46) {
                    tall *= w * 0.46 / half;
                    half = w * 0.46;
                }
                let mid = (a + b) * 0.5;
                let y = (high - tall) * 0.5;
                let up = at + s * lean * 0.5 - s * 0.03;
                // Read from the grass: to the right of who looks at it.
                let p = ends ? Vector.xyz(mid + s * half, y, up) : Vector.xyz(up, y, mid - s * half);
                let q = ends ? Vector.xyz(mid - s * half, y, up) : Vector.xyz(up, y, mid + s * half);
                let c = colors[(i * 5 + side * 2) % colors.length];
                let bright = (c >> 16 & 255) * 3 + (c >> 8 & 255) * 6 + (c & 255) > 1500;
                write(m, p, q, tall, sign, bright ? Ink.navy : Ink.white);
                kind = pack(1, 7 + i % 2, 0, 0);
            }
            if (ends) {
                m.quad(Vector.xyz(a, 0, at), Vector.xyz(b, 0, at), Vector.xyz(b, high, at + s * lean), Vector.xyz(a, high, at + s * lean), color, kind);
            } else {
                m.quad(Vector.xyz(at, 0, a), Vector.xyz(at, 0, b), Vector.xyz(at + s * lean, high, b), Vector.xyz(at + s * lean, high, a), color, kind);
            }
        }
    }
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

// And someone further still: a chest, a face and hair, cut out of card.
export function buildCard(m: Mesh): void {
    let shirt = pack(1, 0, 0, 0);
    let skin = pack(0, 0, 0, 0);
    let hair = pack(2, 0, 0, 0);
    // Outlines go round against the clock, as x and y in turn.
    cut(m, [-0.20, 0.62, 0.20, 0.62, 0.17, 1.02, 0.20, 1.18, 0.15, 1.26, 0.06, 1.31, -0.06, 1.31, -0.15, 1.26, -0.20, 1.18, -0.17, 1.02], 0.04, 0, shirt);
    cut(m, [0, 1.31, 0.07, 1.345, 0.108, 1.43, 0.112, 1.50, 0.08, 1.575, -0.08, 1.575, -0.112, 1.50, -0.108, 1.43, -0.07, 1.345], 0.06, 0, skin);
    cut(m, [0.125, 1.49, 0.128, 1.565, 0.07, 1.635, -0.07, 1.635, -0.128, 1.565, -0.125, 1.49, -0.085, 1.545, 0.085, 1.555], 0.07, 0, hair);
    for (let s: f32 = -1; s < 2; s += 2) { // his arms, which go up
        let a: Array<f32> = [s * 0.15, 1.25, s * 0.215, 1.23, s * 0.275, 1.06, s * 0.205, 1.04];
        let b: Array<f32> = [s * 0.215, 1.05, s * 0.262, 1.06, s * 0.262, 0.80, s * 0.205, 0.78];
        cut(m, a, 0.045, 70, shirt);
        cut(m, b, 0.045, 235, skin);
    }
}

function cut(m: Mesh, xy: Array<f32>, z: f32, up: u32, data: u32): void {
    let first = m.vertexCount;
    let n = xy.length / 2;
    for (let i = 0; i < n; i++) {
        let x = xy[i * 2];
        // It turns away at the sides, so that light finds one of them.
        let low = xy[i * 2 + 1] < 1.10 && up > 0 ? up : up / 4;
        m.vertex(Vector.xyz(x, xy[i * 2 + 1], z), Vector.xyz(x * 5.5, 0.3, 0.8).normalized(), low, data);
    }
    for (let i = 2; i < n; i++) {
        m.tri(first, first + <u32>i - 1, first + <u32>i);
    }
}

function tube(x: f32, y: f32, z: f32, rx: f32, rz: f32, skin: u32, data: u32): Ring {
    return new Ring(Vector.xyz(x, y, z), Vector.xyz(rx, 0, 0), Vector.xyz(0, 0, rz), skin, data);
}
