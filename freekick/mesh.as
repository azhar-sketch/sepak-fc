// Builds the scene's meshes in code: lofted rings, balls and boxes with smooth
// normals. A vertex is 32 bytes: position, normal, and two groups of 4 bytes.
import { Vector } from "rive/vector";

export function pack(a: i32, b: i32, c: i32, d: i32): u32 {
    return <u32>(a & 255) | (<u32>(b & 255) << 8) | (<u32>(c & 255) << 16) | (<u32>(d & 255) << 24);
}

// 0xRRGGBB as the bytes of a unorm8x4.
export function rgb(hex: u32): u32 {
    return ((hex >> 16) & 255) | (hex & 0xFF00) | ((hex & 255) << 16) | 0xFF000000;
}

// One ring of a loft: a centre and the two half axes of its ellipse.
export class Ring {
    c: Vector;
    u: Vector;
    v: Vector;
    skin: u32 = 0;
    data: u32 = 0;
    fold: f32 = 0; // depth of the cloth folds around the ring

    constructor(c: Vector, u: Vector, v: Vector, skin: u32, data: u32, fold: f32 = 0) {
        this.c = c;
        this.u = u;
        this.v = v;
        this.skin = skin;
        this.data = data;
        this.fold = fold;
    }
}

export class Mesh {
    verts: Array<u32> = [];
    index: Array<u32> = [];

    get vertexCount(): u32 {
        return <u32>(this.verts.length / 8);
    }

    vertex(p: Vector, n: Vector, a: u32, b: u32): u32 {
        let at = this.vertexCount;
        this.verts.push(reinterpret<u32>(p.x));
        this.verts.push(reinterpret<u32>(p.y));
        this.verts.push(reinterpret<u32>(p.z));
        this.verts.push(reinterpret<u32>(n.x));
        this.verts.push(reinterpret<u32>(n.y));
        this.verts.push(reinterpret<u32>(n.z));
        this.verts.push(a);
        this.verts.push(b);
        return at;
    }

    position(i: u32): Vector {
        let k = <i32>i * 8;
        return Vector.xyz(
            reinterpret<f32>(this.verts[k]), reinterpret<f32>(this.verts[k + 1]), reinterpret<f32>(this.verts[k + 2]));
    }

    // Hangs a vertex on other bones.
    reskin(i: u32, skin: u32): void {
        this.verts[<i32>i * 8 + 6] = skin;
    }

    move(i: u32, p: Vector): void {
        let k = <i32>i * 8;
        this.verts[k] = reinterpret<u32>(p.x);
        this.verts[k + 1] = reinterpret<u32>(p.y);
        this.verts[k + 2] = reinterpret<u32>(p.z);
    }

    // The normals anew, after vertices since the marks were moved.
    again(firstVertex: u32, firstIndex: i32): void {
        for (let i = firstVertex; i < this.vertexCount; i++) {
            for (let k = 3; k < 6; k++) {
                this.verts[<i32>i * 8 + k] = 0;
            }
        }
        this.smooth(firstVertex, firstIndex);
    }

    // Takes in all of another one, turned half round and moved to `at`.
    join(other: Mesh, at: Vector): void {
        let first = this.vertexCount;
        for (let i: u32 = 0; i < other.vertexCount; i++) {
            let k = <i32>i * 8;
            let p = other.position(i);
            for (let j = 0; j < 8; j++) {
                this.verts.push(other.verts[k + j]);
            }
            this.move(first + i, Vector.xyz(at.x - p.x, at.y + p.y, at.z - p.z));
            for (let j = 3; j < 6; j += 2) {
                let at2 = <i32>(first + i) * 8 + j;
                this.verts[at2] = reinterpret<u32>(-reinterpret<f32>(this.verts[at2]));
            }
        }
        for (let i = 0; i < other.index.length; i++) {
            this.index.push(other.index[i] + first);
        }
    }

    private addNormal(i: u32, n: Vector): void {
        let k = <i32>i * 8 + 3;
        this.verts[k] = reinterpret<u32>(reinterpret<f32>(this.verts[k]) + n.x);
        this.verts[k + 1] = reinterpret<u32>(reinterpret<f32>(this.verts[k + 1]) + n.y);
        this.verts[k + 2] = reinterpret<u32>(reinterpret<f32>(this.verts[k + 2]) + n.z);
    }

    tri(a: u32, b: u32, c: u32): void {
        this.index.push(a);
        this.index.push(b);
        this.index.push(c);
    }

    // Averages the triangle normals of everything added since the marks.
    // Rings run so that these point outwards.
    smooth(firstVertex: u32, firstIndex: i32): void {
        for (let i = firstIndex; i < this.index.length; i += 3) {
            let a = this.index[i];
            let b = this.index[i + 1];
            let c = this.index[i + 2];
            let pa = this.position(a);
            let n = Vector.cross3(this.position(b) - pa, this.position(c) - pa);
            this.addNormal(a, n);
            this.addNormal(b, n);
            this.addNormal(c, n);
        }
        for (let i = firstVertex; i < this.vertexCount; i++) {
            let k = <i32>i * 8 + 3;
            let n = Vector.xyz(
                reinterpret<f32>(this.verts[k]), reinterpret<f32>(this.verts[k + 1]), reinterpret<f32>(this.verts[k + 2]));
            let len = n.length();
            n = len > 0 ? n * (1 / len) : Vector.xyz(0, 1, 0);
            this.verts[k] = reinterpret<u32>(n.x);
            this.verts[k + 1] = reinterpret<u32>(n.y);
            this.verts[k + 2] = reinterpret<u32>(n.z);
        }
    }

    // A skin over a list of rings, closed at both ends when asked. u x v must
    // point along the loft for the normals to face out.
    loft(rings: Array<Ring>, sides: i32, capStart: bool, capEnd: bool): void {
        let firstVertex = this.vertexCount;
        let firstIndex = this.index.length;
        let zero = Vector.xyz(0, 0, 0);
        for (let r = 0; r < rings.length; r++) {
            let ring = rings[r];
            for (let s = 0; s < sides; s++) {
                let t = <f32>s / <f32>sides * Mathf.PI * 2;
                let k: f32 = 1 + ring.fold * (Mathf.sin(t * 5 + 0.6) * 0.6 + Mathf.sin(t * 3 + 2) * 0.4);
                this.vertex(ring.c + ring.u * (Mathf.cos(t) * k) + ring.v * (Mathf.sin(t) * k), zero, ring.skin, ring.data);
            }
        }
        for (let r = 0; r + 1 < rings.length; r++) {
            for (let s = 0; s < sides; s++) {
                let n = (s + 1) % sides;
                let a = firstVertex + <u32>(r * sides + s);
                let b = firstVertex + <u32>(r * sides + n);
                let c = firstVertex + <u32>((r + 1) * sides + s);
                let d = firstVertex + <u32>((r + 1) * sides + n);
                this.tri(a, b, c);
                this.tri(b, d, c);
            }
        }
        if (capStart) {
            let ring = rings[0];
            let m = this.vertex(ring.c, zero, ring.skin, ring.data);
            for (let s = 0; s < sides; s++) {
                this.tri(m, firstVertex + <u32>((s + 1) % sides), firstVertex + <u32>s);
            }
        }
        if (capEnd) {
            let last = rings.length - 1;
            let ring = rings[last];
            let m = this.vertex(ring.c, zero, ring.skin, ring.data);
            let base = firstVertex + <u32>(last * sides);
            for (let s = 0; s < sides; s++) {
                this.tri(m, base + <u32>s, base + <u32>((s + 1) % sides));
            }
        }
        this.smooth(firstVertex, firstIndex);
    }

    // An egg around `c`, from the top down.
    egg(c: Vector, rx: f32, ry: f32, rz: f32, sides: i32, rows: i32, skin: u32, data: u32): void {
        let rings: Array<Ring> = [];
        for (let i = 0; i <= rows; i++) {
            let t = (<f32>i / <f32>rows) * Mathf.PI;
            let r = Mathf.max(Mathf.sin(t), 0.02);
            rings.push(new Ring(
                Vector.xyz(c.x, c.y + Mathf.cos(t) * ry, c.z),
                Vector.xyz(rx * r, 0, 0), Vector.xyz(0, 0, rz * r), skin, data));
        }
        this.loft(rings, sides, true, true);
    }

    // A round bar between two points.
    bar(a: Vector, b: Vector, radius: f32, sides: i32, skin: u32, data: u32): void {
        let d = (b - a).normalized();
        let side = Mathf.abs(d.y) > 0.9 ? Vector.xyz(1, 0, 0) : Vector.xyz(0, 1, 0);
        let u = Vector.cross3(side, d).normalized() * radius;
        let v = Vector.cross3(d, u).normalized() * radius;
        this.loft([new Ring(a, u, v, skin, data), new Ring(b, u, v, skin, data)], sides, true, true);
    }

    quad(a: Vector, b: Vector, c: Vector, d: Vector, skin: u32, data: u32): void {
        let n = Vector.cross3(b - a, c - a).normalized();
        let i = this.vertex(a, n, skin, data);
        this.vertex(b, n, skin, data);
        this.vertex(c, n, skin, data);
        this.vertex(d, n, skin, data);
        this.tri(i, i + 1, i + 2);
        this.tri(i, i + 2, i + 3);
    }

    vertexBytes(): ArrayBuffer {
        return words(this.verts);
    }

    indexBytes(): ArrayBuffer {
        return words(this.index);
    }
}

function words(from: Array<u32>): ArrayBuffer {
    let out = new ArrayBuffer(from.length * 4);
    let at = changetype<usize>(out);
    for (let i = 0; i < from.length; i++) {
        store<u32>(at + <usize>i * 4, from[i]);
    }
    return out;
}
