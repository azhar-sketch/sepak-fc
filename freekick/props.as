// The things a film needs besides people: the coach, police cars, trophies,
// luggage, a shirt held up, and the board a team is shown on. Each is one mesh
// that moves as a whole, with wheels on bones of their own.
import { Mat4 } from "rive/mat4";
import { Vector } from "rive/vector";
import { kActorBytes, kBones, kColors, kInfo, kSway, vec4 } from "./gfx";
import { Mesh, Ring, pack } from "./mesh";
import { Sign, kSignRatio, kSignSpan } from "./signs";

// How fsActor() in shaders/scene.wgsl paints a thing: 20 and up are the plain
// colours of its palette.
export enum Paint { plain = 20, metal = 34, glass = 35, glow = 36, coach = 37, police = 38, blink = 39, badge = 40, sign = 41, paper = 42 }

const kFixed: u32 = 0xFF0000; // hangs on the first bone alone

export class Prop {
    palette: StaticArray<u32> = new StaticArray<u32>(kColors);
    at: Vector = Vector.xyz(0, 0, 0);
    facing: f32 = 0;
    lean: f32 = 0;     // backwards, round its foot
    roll: f32 = 0;     // to one side
    size: f32 = 1;
    wheels: f32 = 0;   // how far they have turned
    axles: Array<Vector> = [];
    club: i32 = 0;     // whose badge
    row: i32 = 0;      // the number on a shirt

    constructor(public slot: i32) {}

    private get place(): Mat4 {
        return Mat4.fromTranslation(this.at.x, this.at.y, this.at.z) * Mat4.fromRotationY(this.facing)
            * Mat4.fromRotationX(-this.lean) * Mat4.fromRotationZ(this.roll) * Mat4.fromScale(this.size, this.size, this.size);
    }

    // Where a point of the thing is now.
    point(x: f32, y: f32, z: f32): Vector { return this.place.transformPoint(x, y, z); }

    write(to: ArrayBuffer): void {
        let base = this.place;
        let at = changetype<usize>(to) + <usize>(this.slot * kActorBytes);
        for (let i = 0; i < kBones; i++) {
            let t = base;
            if (i > 0 && i <= this.axles.length) {
                let a = this.axles[i - 1];
                t = base * Mat4.fromTranslation(a.x, a.y, a.z) * Mat4.fromRotationX(this.wheels) * Mat4.fromTranslation(-a.x, -a.y, -a.z);
            }
            for (let k = 0; k < 4; k++) {
                vec4(at + <usize>(i * 64 + k * 16), t.m[k * 4], t.m[k * 4 + 1], t.m[k * 4 + 2], t.m[k * 4 + 3]);
            }
        }
        for (let i = 0; i < kColors; i++) {
            let c = this.palette[i];
            vec4(at + 1024 + <usize>i * 16, <f32>((c >> 16) & 255) / 255, <f32>((c >> 8) & 255) / 255, <f32>(c & 255) / 255, 0);
        }
        vec4(at + kInfo, <f32>(40 + ((this.slot + 11) % 12 + 1) * 16), <f32>this.row, <f32>this.club, 0);
        vec4(at + kSway, 0, 0, 0, 0);
    }
}

// ---- Shapes ----

// A body with round edges along z. Each station is z, half its width, its
// lowest and highest height, the radius of its corners, and how far its skin
// looks forward.
function hull(m: Mesh, at: Array<StaticArray<f32>>, data: u32): void {
    let first = m.vertexCount;
    let n = 20;
    for (let s = 0; s < at.length; s++) {
        let a = at[s];
        for (let i = 0; i < n; i++) {
            let corner = i / 5;
            let step = i % 5;
            let t = (<f32>corner + <f32>step / 4) * Mathf.PI * 0.5;
            let cx = Mathf.cos(t);
            let cy = Mathf.sin(t);
            let sx: f32 = corner == 0 || corner == 3 ? 1 : -1;
            let sy: f32 = corner < 2 ? 1 : -1;
            let r = a[4];
            let mid = (a[2] + a[3]) * 0.5;
            let p = Vector.xyz(sx * (a[1] - r) + cx * r, mid + sy * ((a[3] - a[2]) * 0.5 - r) + cy * r, a[0]);
            m.vertex(p, Vector.xyz(cx, cy, a[5]).normalized(), kFixed, data);
        }
    }
    for (let s = 0; s + 1 < at.length; s++) {
        for (let i = 0; i < n; i++) {
            let k = (i + 1) % n;
            let a = first + <u32>(s * n + i);
            let b = first + <u32>(s * n + k);
            m.tri(a, b, a + <u32>n);
            m.tri(b, b + <u32>n, a + <u32>n);
        }
    }
    for (let e = 0; e < 2; e++) {
        let a = at[e == 0 ? 0 : at.length - 1];
        let base = m.vertexCount;
        for (let i = 0; i < n; i++) {
            m.vertex(m.position(first + <u32>((e == 0 ? 0 : at.length - 1) * n + i)), Vector.xyz(0, 0, e == 0 ? -1 : 1), kFixed, data);
        }
        for (let i = 2; i < n; i++) {
            m.tri(base, base + <u32>i - 1, base + <u32>i);
        }
        assert(a.length == 6);
    }
}

export function slab(m: Mesh, a: Vector, b: Vector, data: u32): void {
    let p: Array<Vector> = [];
    for (let i = 0; i < 8; i++) {
        p.push(Vector.xyz((i & 1) != 0 ? b.x : a.x, (i & 2) != 0 ? b.y : a.y, (i & 4) != 0 ? b.z : a.z));
    }
    m.quad(p[4], p[5], p[7], p[6], kFixed, data);
    m.quad(p[1], p[0], p[2], p[3], kFixed, data);
    m.quad(p[5], p[1], p[3], p[7], kFixed, data);
    m.quad(p[0], p[4], p[6], p[2], kFixed, data);
    m.quad(p[6], p[7], p[3], p[2], kFixed, data);
    m.quad(p[0], p[1], p[5], p[4], kFixed, data);
}

function paint(k: i32, id: i32 = 4): u32 { return pack(<i32>Paint.plain + k, id, 0, 0); }

// A picture on a thing: from its lower left corner `a` to its lower right one.
function picture(m: Mesh, a: Vector, b: Vector, tall: f32, wide: i32, what: Paint, row: i32 = 0): void {
    let up = Vector.xyz(0, tall, 0);
    let n = Vector.cross3(b - a, up).normalized();
    let id = what == Paint.sign ? row : 5;
    let i = m.vertex(a, n, kFixed, pack(what, id, 0, 255));
    m.vertex(b, n, kFixed, pack(what, id, wide, 255));
    m.vertex(b + up, n, kFixed, pack(what, id, wide, 0));
    m.vertex(a + up, n, kFixed, pack(what, id, 0, 0));
    m.tri(i, i + 1, i + 2);
    m.tri(i, i + 2, i + 3);
}

function lettering(m: Mesh, mid: Vector, along: Vector, tall: f32, sign: Sign): void {
    let half = along * (tall * kSignRatio * kSignSpan[sign] * 0.5);
    picture(m, mid - half, mid + half, tall, <i32>(kSignSpan[sign] * 255), Paint.sign, sign);
}

function wheel(m: Mesh, bone: i32, x: f32, y: f32, z: f32, r: f32, wide: f32): void {
    let s: f32 = x > 0 ? 1 : -1;
    let skin = pack(bone, bone, 255, 0);
    m.bar(Vector.xyz(x - s * wide, y, z), Vector.xyz(x, y, z), r, 16, skin, paint(3, 6));
    m.bar(Vector.xyz(x - s * wide, y, z), Vector.xyz(x + s * 0.02, y, z), r * 0.55, 10, skin, paint(4, 6));
    for (let i = 0; i < 5; i++) {
        let a = <f32>i * Mathf.PI * 0.4;
        let c = Vector.xyz(x + s * 0.03, y + Mathf.cos(a) * r * 0.36, z + Mathf.sin(a) * r * 0.36);
        m.bar(c - Vector.xyz(s * 0.03, 0, 0), c, r * 0.09, 6, skin, paint(3, 7));
    }
}

// ---- The coach: twelve metres long, its nose towards +z ----

export const kCoachAxles: Array<Vector> = [Vector.xyz(0, 0.50, 3.75), Vector.xyz(0, 0.50, -3.35)];

export function buildCoach(m: Mesh, name: Sign): void {
    let d = pack(Paint.coach, 1, 0, 0);
    hull(m, [
        [-6.02, 1.10, 0.62, 3.20, 0.22, -0.9], [-5.96, 1.22, 0.50, 3.32, 0.24, -0.5], [-5.70, 1.28, 0.42, 3.38, 0.24, 0],
        [5.10, 1.28, 0.42, 3.38, 0.24, 0], [5.55, 1.27, 0.42, 3.36, 0.26, 0.4], [5.84, 1.21, 0.46, 3.25, 0.30, 0.9], [6.00, 1.08, 0.58, 2.70, 0.30, 1.4],
    ], d);
    for (let s: f32 = -1; s < 2; s += 2) {
        wheel(m, 1, s * 1.27, 0.50, 3.75, 0.50, 0.30);
        wheel(m, 2, s * 1.27, 0.50, -3.35, 0.50, 0.30);
        // Mirrors like horns.
        m.bar(Vector.xyz(s * 1.10, 3.05, 5.75), Vector.xyz(s * 1.42, 2.98, 6.25), 0.045, 6, kFixed, paint(3, 8));
        m.egg(Vector.xyz(s * 1.44, 2.68, 6.27), 0.10, 0.27, 0.07, 8, 6, kFixed, paint(3, 8));
        // The name between the badges, below the windows.
        let along = Vector.xyz(0, 0, -s);
        lettering(m, Vector.xyz(s * 1.292, 1.02, -0.05), along, 0.40, name);
        let mid = Vector.xyz(s * 1.294, 0.74, 5.0 - (s > 0 ? <f32>0 : 0));
        picture(m, mid - along * 0.36, mid + along * 0.36, 0.72, 255, Paint.badge);
        // Doors to the luggage.
        slab(m, Vector.xyz(s * 1.285, 0.50, -2.4), Vector.xyz(s * 1.292, 0.86, 2.6), paint(5, 1));
    }
    picture(m, Vector.xyz(-0.33, 0.80, 6.03), Vector.xyz(0.33, 0.80, 6.03), 0.66, 255, Paint.badge);
    picture(m, Vector.xyz(0.42, 0.95, -6.04), Vector.xyz(-0.42, 0.95, -6.04), 0.84, 255, Paint.badge);
    // A box for the air on the roof.
    slab(m, Vector.xyz(-0.80, 3.36, -2.6), Vector.xyz(0.80, 3.56, 0.2), paint(6, 2));
}

// The inside of it, seen from the front of the aisle.
export function buildCabin(m: Mesh): void {
    let wall = paint(5, 1);
    let dark = paint(3, 2);
    let floor: f32 = 1.0;
    slab(m, Vector.xyz(-1.26, floor - 0.1, -6), Vector.xyz(1.26, floor, 6), paint(3, 1));
    slab(m, Vector.xyz(-0.24, floor, -6), Vector.xyz(0.24, floor + 0.01, 6), paint(0, 1));
    slab(m, Vector.xyz(-1.26, 3.12, -6), Vector.xyz(1.26, 3.22, 6), wall);
    slab(m, Vector.xyz(-1.26, floor, -6.1), Vector.xyz(1.26, 3.2, -5.9), wall);
    for (let s: f32 = -1; s < 2; s += 2) {
        slab(m, Vector.xyz(s * 1.22, floor, -6), Vector.xyz(s * 1.28, 1.72, 6), wall);
        slab(m, Vector.xyz(s * 1.20, 2.80, -6), Vector.xyz(s * 1.28, 3.2, 6), wall);
        for (let i = -4; i <= 4; i++) {
            let z = <f32>i * 1.45;
            slab(m, Vector.xyz(s * 1.20, 1.70, z - 0.07), Vector.xyz(s * 1.28, 2.85, z + 0.07), dark);
        }
        // The rack for bags, with a lit edge.
        slab(m, Vector.xyz(s * 0.72, 2.76, -6), Vector.xyz(s * 1.22, 2.84, 6), paint(6, 3));
        slab(m, Vector.xyz(s * 0.70, 2.78, -6), Vector.xyz(s * 0.73, 2.82, 6), pack(Paint.glow, 3, 0, 0));
        for (let i = 0; i < 6; i++) {
            let z = 2.6 - <f32>i * 0.98;
            // A cushion, a back with a head rest, and an arm.
            hull(m, [[z - 0.24, 0.42, 1.28, 1.44, 0.07, -1], [z - 0.20, 0.44, 1.26, 1.46, 0.07, 0], [z + 0.24, 0.44, 1.26, 1.46, 0.07, 0], [z + 0.28, 0.42, 1.28, 1.44, 0.07, 1]], paint(1, 5));
            for (let v = m.vertexCount - 120; v < m.vertexCount; v++) {
                m.move(v, m.position(v) + Vector.xyz(s * 0.76, 0, 0));
            }
            let from = m.vertexCount;
            hull(m, [[z - 0.44, 0.34, 1.30, 1.92, 0.10, -1], [z - 0.40, 0.38, 1.26, 1.98, 0.12, 0], [z - 0.30, 0.38, 1.26, 1.98, 0.12, 0], [z - 0.26, 0.34, 1.30, 1.92, 0.10, 1]], paint(1, 6));
            for (let v = from; v < m.vertexCount; v++) {
                let p = m.position(v);
                m.move(v, p + Vector.xyz(s * 0.76, 0, -(p.y - 1.3) * 0.16));
            }
            slab(m, Vector.xyz(s * 0.76 - 0.27, 1.78, z - 0.38), Vector.xyz(s * 0.76 + 0.27, 1.95, z - 0.345), paint(2, 7));
            slab(m, Vector.xyz(s * 0.30, 1.58, z - 0.32), Vector.xyz(s * 0.36, 1.64, z + 0.14), dark);
        }
    }
}

export const kCarAxles: Array<Vector> = [Vector.xyz(0, 0.33, 1.42), Vector.xyz(0, 0.33, -1.38)];

export function buildPolice(m: Mesh): void {
    let d = pack(Paint.police, 1, 0, 0);
    hull(m, [
        [-2.28, 0.72, 0.42, 0.90, 0.12, -1.2], [-2.20, 0.84, 0.32, 1.00, 0.14, -0.5], [-1.9, 0.89, 0.27, 1.04, 0.14, 0],
        [1.0, 0.89, 0.27, 0.98, 0.14, 0], [1.9, 0.86, 0.28, 0.84, 0.16, 0.3], [2.18, 0.78, 0.33, 0.74, 0.14, 0.9], [2.27, 0.66, 0.40, 0.66, 0.10, 1.4],
    ], d);
    hull(m, [
        [-2.00, 0.66, 0.90, 1.02, 0.05, -1.2], [-1.45, 0.70, 0.90, 1.44, 0.14, -0.7], [-0.9, 0.71, 0.90, 1.50, 0.14, 0],
        [0.25, 0.70, 0.90, 1.48, 0.14, 0.2], [1.15, 0.66, 0.90, 0.99, 0.04, 1.2],
    ], d);
    for (let s: f32 = -1; s < 2; s += 2) {
        wheel(m, 1, s * 0.90, 0.33, 1.42, 0.33, 0.22);
        wheel(m, 2, s * 0.90, 0.33, -1.38, 0.33, 0.22);
        slab(m, Vector.xyz(s * 0.06, 1.50, -0.62), Vector.xyz(s * 0.58, 1.64, -0.34), pack(Paint.blink, 6, s > 0 ? 255 : 0, 0));
    }
    slab(m, Vector.xyz(-0.60, 1.47, -0.66), Vector.xyz(0.60, 1.51, -0.30), paint(3, 7));
    lettering(m, Vector.xyz(0, 0.90, 1.62), Vector.xyz(1, 0, 0), 0.16, Sign.police);
}

// A car to buy: 2 a small one, 3 a tall one, 4 a coupe, 5 one for show; 1 is a scooter.
export function buildCar(m: Mesh, kind: i32): void {
    let d = pack(Paint.police, 1, 0, 0);
    if (kind == 1) {
        let v = (x: f32, y: f32, z: f32): Vector => Vector.xyz(x, y, z);
        wheel(m, 1, 0, 0.24, 0.62, 0.24, 0.10);
        wheel(m, 2, 0, 0.24, -0.58, 0.24, 0.10);
        slab(m, v(-0.16, 0.30, -0.80), v(0.16, 0.72, -0.18), paint(1, 5));
        slab(m, v(-0.17, 0.24, -0.20), v(0.17, 0.32, 0.42), paint(1, 6));
        slab(m, v(-0.17, 0.72, -0.84), v(0.17, 0.82, -0.16), paint(3, 7));
        slab(m, v(-0.18, 0.30, 0.38), v(0.18, 0.86, 0.48), paint(1, 8));
        m.bar(v(0, 0.24, 0.62), v(0, 1.02, 0.40), 0.035, 8, kFixed, paint(4, 9));
        m.bar(v(-0.32, 1.04, 0.36), v(0.32, 1.04, 0.36), 0.025, 8, kFixed, paint(3, 9));
        slab(m, v(-0.09, 0.86, 0.42), v(0.09, 0.98, 0.52), pack(Paint.glow, 6, 0, 0));
        return;
    }
    let long: f32 = kind == 2 ? <f32>0.86 : kind == 3 ? 1.02 : 1.04;
    let flat: f32 = kind == 4 ? <f32>0.92 : kind == 5 ? <f32>0.80 : kind == 3 ? <f32>1.10 : 1;
    let nose: f32 = kind == 3 ? <f32>1.04 : kind == 2 ? 0.94 : kind == 4 ? 0.80 : 0.66;
    let roof: f32 = kind == 3 ? <f32>1.74 : kind == 2 ? 1.52 : kind == 4 ? 1.36 : 1.20;
    let sill: f32 = 0.985 * flat;
    hull(m, [
        [-2.28 * long, 0.72, 0.42, 0.90 * flat, 0.12, -1.2], [-2.20 * long, 0.84, 0.32, 1.00 * flat, 0.14, -0.5], [-1.9 * long, 0.90, 0.24, 1.04 * flat, 0.14, 0],
        [1.0 * long, 0.90, 0.24, 0.98 * flat, 0.14, 0], [1.9 * long, 0.87, 0.24, nose, 0.16, 0.3], [2.18 * long, 0.80, 0.28, nose - 0.10, 0.14, 0.9], [2.27 * long, 0.68, 0.34, nose - 0.18, 0.10, 1.4],
    ], d);
    let back: f32 = kind == 2 || kind == 3 ? -1.95 : -1.75;
    hull(m, [
        [back * long, 0.68, 0.80, sill + 0.06, 0.05, -1.2], [(back + (kind < 4 ? <f32>0.20 : 0.95)) * long, 0.70, 0.80, roof - 0.06, 0.14, -0.7], [-0.6 * long, 0.71, 0.80, roof, 0.14, 0],
        [0.20 * long, 0.70, 0.80, roof - 0.02, 0.14, 0.2], [1.15 * long, 0.66, 0.80, sill, 0.04, 1.2],
    ], d);
    for (let s: f32 = -1; s < 2; s += 2) {
        wheel(m, 1, s * 0.90, 0.33, 1.42 * long, 0.33, 0.22);
        wheel(m, 2, s * 0.90, 0.33, -1.38 * long, 0.33, 0.22);
        slab(m, Vector.xyz(s * 1.02 - 0.09, sill, 0.72 * long), Vector.xyz(s * 1.02 + 0.09, sill + 0.13, 0.86 * long), paint(1, 7)); // mirrors
    }
    if (kind == 5) { // a wing
        slab(m, Vector.xyz(-0.80, 1.10, -2.26), Vector.xyz(0.80, 1.14, -1.96), paint(3, 7));
        slab(m, Vector.xyz(-0.60, 0.80, -2.14), Vector.xyz(-0.54, 1.10, -2.06), paint(3, 7));
        slab(m, Vector.xyz(0.54, 0.80, -2.14), Vector.xyz(0.60, 1.10, -2.06), paint(3, 7));
    }
}

// Three coaches of a train that runs over the street, along z.
export function buildTrain(m: Mesh): void {
    for (let i = -1; i < 2; i++) {
        let z = <f32>i * 13;
        slab(m, Vector.xyz(-1.35, 0.35, z - 6.2), Vector.xyz(1.35, 3.1, z + 6.2), paint(1, 5));
        slab(m, Vector.xyz(-1.37, 1.55, z - 5.8), Vector.xyz(1.37, 2.55, z + 5.8), paint(3, 6));
        slab(m, Vector.xyz(-1.38, 0.85, z - 6.21), Vector.xyz(1.38, 1.15, z + 6.21), paint(4, 7));
        for (let d = 0; d < 3; d++) {
            let at = z - 3.7 + <f32>d * 3.7;
            slab(m, Vector.xyz(-1.39, 0.5, at - 0.7), Vector.xyz(1.39, 2.7, at + 0.7), paint(4, 8));
            slab(m, Vector.xyz(-1.40, 1.5, at - 0.5), Vector.xyz(1.40, 2.5, at + 0.5), paint(3, 6));
        }
    }
}

// ---- Silver and gold ----

function lathe(m: Mesh, at: Vector, profile: Array<f32>, sides: i32, data: u32): void { // height and radius, from the top
    let rings: Array<Ring> = [];
    for (let i = 0; i < profile.length; i += 2) {
        let r = profile[i + 1];
        rings.push(new Ring(at + Vector.xyz(0, profile[i], 0), Vector.xyz(r, 0, 0), Vector.xyz(0, 0, r), kFixed, data));
    }
    m.loft(rings, sides, true, true);
}

function handle(m: Mesh, at: Vector, s: f32, low: f32, high: f32, near: f32, wide: f32, thick: f32, data: u32): void {
    let last = at + Vector.xyz(s * near, high, 0);
    for (let i = 1; i <= 7; i++) {
        let a = <f32>i / 7 * Mathf.PI;
        let next = at + Vector.xyz(s * (near + Mathf.sin(a) * wide), high + (low - high) * (0.5 - 0.5 * Mathf.cos(a)), 0);
        m.bar(last, next, thick, 6, kFixed, data);
        last = next;
    }
}

// Three kinds: 0 a cup with ears and a ball on it, 1 a tall one, 2 a bowl.
export function trophy(m: Mesh, at: Vector, kind: i32): void {
    let d = pack(Paint.metal, 5, 0, 0);
    lathe(m, at, [0.10, 0.10, 0.09, 0.13, 0.02, 0.15, 0, 0.15], 16, paint(3, 6));
    if (kind == 0) {
        lathe(m, at, [0.62, 0.075, 0.61, 0.155, 0.58, 0.165, 0.50, 0.155, 0.40, 0.125, 0.33, 0.075, 0.28, 0.035, 0.24, 0.045, 0.21, 0.030, 0.15, 0.040, 0.11, 0.095, 0.10, 0.105], 20, d);
        m.egg(at + Vector.xyz(0, 0.69, 0), 0.085, 0.085, 0.085, 14, 9, kFixed, d);
        for (let s: f32 = -1; s < 2; s += 2) {
            handle(m, at, s, 0.36, 0.58, 0.115, 0.115, 0.016, d);
        }
    } else if (kind == 1) {
        lathe(m, at, [0.80, 0.105, 0.79, 0.115, 0.70, 0.085, 0.55, 0.065, 0.42, 0.090, 0.30, 0.075, 0.20, 0.045, 0.14, 0.060, 0.10, 0.105], 18, d);
        for (let s: f32 = -1; s < 2; s += 2) {
            handle(m, at, s, 0.34, 0.70, 0.065, 0.080, 0.012, d);
        }
    } else {
        lathe(m, at, [0.46, 0.235, 0.45, 0.240, 0.38, 0.215, 0.30, 0.150, 0.25, 0.060, 0.21, 0.035, 0.16, 0.040, 0.12, 0.095, 0.10, 0.105], 20, d);
        for (let s: f32 = -1; s < 2; s += 2) {
            handle(m, at, s, 0.27, 0.42, 0.170, 0.150, 0.014, d);
        }
    }
}

// The dark stand it is on, wider at its foot.
export function plinth(m: Mesh, at: Vector, tall: f32, half: f32): void {
    let from = m.vertexCount;
    slab(m, at + Vector.xyz(-half, 0, -half), at + Vector.xyz(half, tall, half), paint(8, 2));
    for (let i = from; i < m.vertexCount; i++) {
        let p = m.position(i);
        if (p.y < at.y + 0.01) {
            m.move(i, Vector.xyz(at.x + (p.x - at.x) * 1.35, p.y, at.z + (p.z - at.z) * 1.35));
        }
    }
    slab(m, at + Vector.xyz(-half - 0.03, tall, -half - 0.03), at + Vector.xyz(half + 0.03, tall + 0.04, half + 0.03), paint(9, 3));
}

export function buildCupStand(m: Mesh): void {
    plinth(m, Vector.xyz(0, 0, 0), 0.92, 0.19);
    trophy(m, Vector.xyz(0, 0.96, 0), 0);
    picture(m, Vector.xyz(-0.15, 0.50, 0.225), Vector.xyz(0.15, 0.50, 0.225), 0.30, 255, Paint.badge);
}

// Five of them in a bow behind whoever stands at its middle.
export function buildCabinet(m: Mesh): void {
    let kinds: StaticArray<i32> = [2, 1, 0, 1, 2];
    for (let i = 0; i < 5; i++) {
        let a = (<f32>i - 2) * 0.46;
        let p = Vector.xyz(Mathf.sin(a) * 2.7, 0, -Mathf.cos(a) * 2.7 + 0.6);
        let tall: f32 = 0.75 + (i == 2 ? <f32>0.25 : i % 2 == 1 ? <f32>0.12 : 0);
        plinth(m, p, tall, 0.21);
        trophy(m, p + Vector.xyz(0, tall + 0.04, 0), kinds[i]);
    }
}

// ---- Luggage ----

export function buildTrolley(m: Mesh): void { // pushed towards +z
    let steel = paint(4, 3);
    slab(m, Vector.xyz(-0.30, 0.16, -0.42), Vector.xyz(0.30, 0.20, 0.48), steel);
    for (let s: f32 = -1; s < 2; s += 2) {
        m.bar(Vector.xyz(s * 0.28, 0.18, -0.42), Vector.xyz(s * 0.28, 1.02, -0.60), 0.022, 6, kFixed, steel);
        for (let e: f32 = -1; e < 2; e += 2) {
            m.bar(Vector.xyz(s * 0.25 - 0.03, 0.07, e * 0.36), Vector.xyz(s * 0.25 + 0.03, 0.07, e * 0.36), 0.07, 9, kFixed, paint(3, 4));
        }
    }
    m.bar(Vector.xyz(-0.30, 1.02, -0.60), Vector.xyz(0.30, 1.02, -0.60), 0.026, 6, kFixed, paint(3, 4));
    slab(m, Vector.xyz(-0.27, 0.20, -0.36), Vector.xyz(0.27, 0.58, 0.40), paint(1, 5));
    slab(m, Vector.xyz(-0.24, 0.58, -0.30), Vector.xyz(0.24, 0.88, 0.30), paint(2, 6));
    slab(m, Vector.xyz(-0.17, 0.88, -0.20), Vector.xyz(0.15, 1.04, 0.16), paint(7, 7));
    slab(m, Vector.xyz(-0.275, 0.36, -0.365), Vector.xyz(0.275, 0.40, 0.405), paint(3, 5));
}

// ---- A shirt spread flat, its back to +z. It lies where a shirt lies on a
// body, so that it is painted like one ----

export function buildShirt(m: Mesh): void {
    let half: Array<f32> = [ // x and y down its right edge, from the neck
        0.062, 1.420, 0.150, 1.398, 0.205, 1.360, 0.335, 1.215, 0.262, 1.130, 0.196, 1.190, 0.192, 1.05, 0.196, 0.93, 0.204, 0.80];
    let shirt = pack(1, 1, 0, 0);
    let trim = pack(2, 1, 0, 0);
    let back = Vector.xyz(0, 0, -1);
    let n = half.length / 2;
    let first = m.vertexCount;
    for (let i = 0; i < n; i++) {
        for (let s: f32 = -1; s < 2; s += 2) {
            // Loose at the hem, for the wind.
            let loose = <i32>clampByte((1.25 - half[i * 2 + 1]) * 300);
            m.vertex(Vector.xyz(s * half[i * 2], half[i * 2 + 1], -0.03), back, pack(0, 0, 255, loose), shirt);
        }
    }
    let at = (i: i32, s: i32): u32 => <u32>(i * 2 + s);
    let rows: Array<i32> = [0, 1, 1, 2, 5, 6, 6, 7, 7, 8];
    for (let r = 0; r < rows.length; r += 2) {
        m.tri(first + at(rows[r], 0), first + at(rows[r], 1), first + at(rows[r + 1], 1));
        m.tri(first + at(rows[r], 0), first + at(rows[r + 1], 1), first + at(rows[r + 1], 0));
    }
    m.tri(first + at(2, 0), first + at(2, 1), first + at(5, 1));
    m.tri(first + at(2, 0), first + at(5, 1), first + at(5, 0));
    for (let s = 0; s < 2; s++) { // sleeves
        m.tri(first + at(2, s), first + at(3, s), first + at(4, s));
        m.tri(first + at(2, s), first + at(4, s), first + at(5, s));
    }
    for (let s: f32 = -1; s < 2; s += 2) {
        let a = Vector.xyz(s * 0.338, 1.217, -0.032);
        let b = Vector.xyz(s * 0.262, 1.128, -0.032);
        let c = Vector.xyz(-s * 0.018, 0.016, 0);
        m.quad(a, b, b + c, a + c, kFixed, trim);
    }
    let neck = m.vertexCount;
    for (let i = 0; i <= 6; i++) {
        let a = <f32>i / 6 * Mathf.PI;
        m.vertex(Vector.xyz(Mathf.cos(a) * 0.066, 1.424 - Mathf.sin(a) * 0.022, -0.033), back, kFixed, trim);
        m.vertex(Vector.xyz(Mathf.cos(a) * 0.066, 1.406 - Mathf.sin(a) * 0.022, -0.033), back, kFixed, trim);
    }
    for (let i = 0; i < 6; i++) {
        let k = neck + <u32>(i * 2);
        m.tri(k, k + 1, k + 2);
        m.tri(k + 1, k + 3, k + 2);
    }
}

function clampByte(v: f32): f32 { return Mathf.min(Mathf.max(v, 0), 255); }
