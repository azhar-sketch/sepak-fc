// Loose things in the air: grass off the boot, petals on the wind, stars and
// paper when a goal goes in.
import { Gfx } from "./gfx";
import { Vector } from "rive/vector";

const kMax: i32 = 260;
const kPetals: i32 = 26;

export enum Mark { dot = 0, leaf = 1, star = 2 }

function random(): f32 {
    return <f32>Math.random();
}

function spread(): f32 {
    return <f32>Math.random() * 2 - 1;
}

class Bit {
    pos: Vector = Vector.xyz(0, 0, 0);
    vel: Vector = Vector.xyz(0, 0, 0);
    life: f32 = 0;
    span: f32 = 1;
    size: f32 = 0;
    color: u32 = 0; // 0xBBGGRR
    mark: Mark = Mark.dot;
    weight: f32 = 0;
    drag: f32 = 0;
}

export class Fx {
    calm: bool = false; // no wind in a room
    private bits: Array<Bit> = [];
    private next: i32 = 0;
    private petals: Array<Vector> = [];
    private time: f32 = 0;

    constructor() {
        for (let i = 0; i < kMax; i++) {
            this.bits.push(new Bit());
        }
        for (let i = 0; i < kPetals; i++) {
            this.petals.push(Vector.xyz(-10 + 18 * random(), 0.3 + 3.2 * random(), -4 + 30 * random()));
        }
    }

    private add(pos: Vector, vel: Vector, life: f32, size: f32, color: u32, mark: Mark, weight: f32, drag: f32): void {
        let b = this.bits[this.next];
        this.next = (this.next + 1) % kMax;
        b.pos = pos;
        b.vel = vel;
        b.life = life;
        b.span = life;
        b.size = size;
        b.color = color;
        b.mark = mark;
        b.weight = weight;
        b.drag = drag;
    }

    // Turf thrown up where a boot or the ball digs in.
    turf(at: Vector, along: Vector, amount: i32): void {
        let greens: StaticArray<u32> = [0x3F8E5A, 0x58C98F, 0x8AE6C4, 0x3A6B8A];
        for (let i = 0; i < amount; i++) {
            let v = along * (0.6 + 2.2 * random()) + Vector.xyz(spread() * 1.3, 1.2 + 2.6 * random(), spread() * 1.0);
            this.add(at + Vector.xyz(spread() * 0.12, 0.02, spread() * 0.10), v, 0.45 + 0.4 * random(), 0.022 + 0.030 * random(), greens[i % 4], Mark.leaf, 9, 1.2);
        }
    }

    // A quick star where the ball meets something hard.
    knock(at: Vector): void {
        this.add(at, Vector.xyz(0, 0, 0), 0.20, 0.42, 0xFFFFFF, Mark.star, 0, 0);
        for (let i = 0; i < 7; i++) {
            this.add(at, Vector.xyz(spread() * 3, spread() * 3, 1 + random() * 2), 0.25 + 0.2 * random(), 0.05 + 0.05 * random(), 0xD8F6FF, Mark.star, 0, 3);
        }
    }

    // The net takes it: stars, and paper from the crowd.
    goal(at: Vector): void {
        for (let i = 0; i < 26; i++) {
            let v = Vector.xyz(spread() * 4.5, spread() * 3.6 + 1, 1.5 + random() * 3.5);
            this.add(at, v, 0.5 + 0.7 * random(), 0.05 + 0.12 * random(), i % 3 == 0 ? 0xE8E05A : 0xFFFFFF, Mark.star, 0.6, 2.4);
        }
        let papers: StaticArray<u32> = [0x3A53E4, 0x959A1E, 0x2FC0F8, 0xDFF6FF, 0x8A5A3A, 0x5A7AF0];
        for (let i = 0; i < 150; i++) {
            let from = Vector.xyz(-8 + 18 * random(), 1.8 + 1.6 * random(), -5.4 - random() * 2);
            this.add(from, Vector.xyz(spread() * 1.6, 4.2 + 4.0 * random(), 1.2 + 2.6 * random()), 2.2 + 1.6 * random(), 0.055 + 0.045 * random(), papers[i % 6], Mark.leaf, 4.2, 1.5);
        }
    }

    // Paper that sinks round someone.
    shower(at: Vector): void {
        let papers: StaticArray<u32> = [0x3A53E4, 0x959A1E, 0x2FC0F8, 0xDFF6FF, 0xF0EDE0, 0x5A7AF0];
        for (let i = 0; i < 90; i++) {
            let from = at + Vector.xyz(spread() * 1.9, 2.5 + 2.0 * random(), spread() * 1.7 - 0.5);
            this.add(from, Vector.xyz(spread() * 0.7, -0.3 - 0.6 * random(), spread() * 0.5), 2.6 + 1.6 * random(), 0.026 + 0.022 * random(), papers[i % 6], Mark.leaf, 1.6, 1.8);
        }
    }

    clear(): void {
        for (let i = 0; i < kMax; i++) {
            this.bits[i].life = 0;
        }
    }

    advance(dt: f32): void {
        this.time += dt;
        for (let i = 0; i < kMax; i++) {
            let b = this.bits[i];
            if (b.life <= 0) {
                continue;
            }
            b.life -= dt;
            b.vel = b.vel * Mathf.exp(-b.drag * dt) + Vector.xyz(0, -b.weight * dt, 0);
            b.pos = b.pos + b.vel * dt;
            if (b.pos.y < 0.02) {
                b.pos = Vector.xyz(b.pos.x, 0.02, b.pos.z);
                b.vel = Vector.xyz(0, 0, 0);
            }
        }
        for (let i = 0; i < kPetals; i++) {
            let p = this.petals[i];
            let k = <f32>i;
            let x = p.x + dt * (0.55 + 0.35 * Mathf.sin(this.time * 0.5 + k));
            let y = p.y + dt * (0.22 * Mathf.sin(this.time * 1.3 + k * 2.1) - 0.05);
            if (x > 9) {
                x = -10;
            }
            this.petals[i] = Vector.xyz(x, y < 0.15 ? <f32>3.4 : y, p.z);
        }
    }

    draw(gfx: Gfx): void {
        for (let i = 0; i < kPetals && !this.calm; i++) {
            let c: u32 = i % 3 == 0 ? 0xE6D8E9FF : i % 3 == 1 ? 0xE6F2FFFF : 0xD99BE6F5;
            gfx.spark(this.petals[i], (i % 3 == 2 ? <f32>0.018 : 1.026), c);
        }
        for (let i = 0; i < kMax; i++) {
            let b = this.bits[i];
            if (b.life <= 0) {
                continue;
            }
            let t = b.life / b.span;
            let fade = Mathf.min(1, t * 3);
            let size = b.mark == Mark.star ? b.size * (0.3 + 0.7 * Mathf.sin(t * Mathf.PI)) : b.size;
            gfx.spark(b.pos, <f32>b.mark + size, (<u32>(fade * 255) << 24) | b.color);
        }
    }
}
