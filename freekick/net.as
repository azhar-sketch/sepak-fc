// The goal net: a grid of points on springs that the ball pushes out.
import { Vector } from "rive/vector";
import { kGoalHalf, kGoalHeight, kNetTop, kBallRadius, netBack } from "./physics";

const kColumns: i32 = 28;
const kRoofRows: i32 = 4;
const kBackRows: i32 = 10;
const kSideColumns: i32 = 7;
const kStride: i32 = 16; // bytes a line vertex: position and glow

export class Net {
    rest: Array<f32> = [];
    move: Array<f32> = [];  // offset from rest
    speed: Array<f32> = [];
    out: Array<f32> = [];   // which way each point gives
    hold: Array<f32> = [];  // 0 where it is tied to the frame
    links: Array<i32> = [];
    pull: Array<f32> = [];
    lines: ArrayBuffer;
    energy: f32 = 0;

    constructor() {
        let rows = kRoofRows + kBackRows;
        for (let r = 0; r <= rows; r++) {
            for (let c = 0; c <= kColumns; c++) {
                let x = -kGoalHalf + 2 * kGoalHalf * <f32>c / <f32>kColumns;
                let edge = c == 0 || c == kColumns;
                if (r <= kRoofRows) {
                    let z = -kNetTop * <f32>r / <f32>kRoofRows;
                    this.point(x, kGoalHeight, z, 0, 1, -0.4, r == 0 ? 0 : edge ? <f32>0.25 : 0.8);
                } else {
                    let y = kGoalHeight * (1 - <f32>(r - kRoofRows) / <f32>kBackRows);
                    this.point(x, y, -netBack(y), 0, 0.1, -1, r == rows ? <f32>0.1 : edge ? <f32>0.25 : 1);
                }
                let at = r * (kColumns + 1) + c;
                if (c > 0) {
                    this.link(at - 1, at);
                }
                if (r > 0) {
                    this.link(at - kColumns - 1, at);
                }
            }
        }
        for (let side = 0; side < 2; side++) {
            let s: f32 = side == 0 ? -1 : 1;
            let base = this.count;
            for (let r = 0; r <= kBackRows; r++) {
                let y = kGoalHeight * (1 - <f32>r / <f32>kBackRows);
                for (let c = 0; c <= kSideColumns; c++) {
                    let t = <f32>c / <f32>kSideColumns;
                    let tied = c == 0 || r == kBackRows;
                    this.point(s * kGoalHalf, y, -netBack(y) * t, s, 0, 0, tied ? 0 : 0.8);
                    let at = base + r * (kSideColumns + 1) + c;
                    if (c > 0) {
                        this.link(at - 1, at);
                    }
                    if (r > 0) {
                        this.link(at - kSideColumns - 1, at);
                    }
                }
            }
        }
        for (let i = 0; i < this.rest.length; i++) {
            this.move.push(0);
            this.speed.push(0);
            this.pull.push(0);
        }
        this.lines = new ArrayBuffer(this.links.length * kStride);
        this.write();
    }

    get count(): i32 {
        return this.rest.length / 3;
    }

    private point(x: f32, y: f32, z: f32, ox: f32, oy: f32, oz: f32, hold: f32): void {
        this.rest.push(x);
        this.rest.push(y);
        this.rest.push(z);
        this.out.push(ox);
        this.out.push(oy);
        this.out.push(oz);
        this.hold.push(hold);
    }

    private link(a: i32, b: i32): void {
        this.links.push(a);
        this.links.push(b);
    }

    // Spreads the pull of neighbours, then lets every point swing.
    advance(dt: f32, ball: Vector, inside: bool): void {
        let n = this.count;
        let steps = 2;
        let h = dt / <f32>steps;
        for (let step = 0; step < steps; step++) {
            for (let i = 0; i < n * 3; i++) {
                this.pull[i] = -26 * this.move[i] - 3.4 * this.speed[i];
            }
            for (let l = 0; l < this.links.length; l += 2) {
                let a = this.links[l] * 3;
                let b = this.links[l + 1] * 3;
                for (let k = 0; k < 3; k++) {
                    let d = (this.move[b + k] - this.move[a + k]) * 420;
                    this.pull[a + k] += d;
                    this.pull[b + k] -= d;
                }
            }
            let energy: f32 = 0;
            for (let i = 0; i < n; i++) {
                let hold = this.hold[i];
                for (let k = i * 3; k < i * 3 + 3; k++) {
                    let v = (this.speed[k] + this.pull[k] * h) * hold;
                    this.speed[k] = v;
                    this.move[k] += v * h;
                    energy += v * v;
                }
            }
            this.energy = energy;
            if (inside) {
                this.push(ball);
            }
        }
        this.write();
    }

    // Points near the ball sit on its far side.
    private push(ball: Vector): void {
        for (let i = 0; i < this.count; i++) {
            let k = i * 3;
            let ox = this.out[k];
            let oy = this.out[k + 1];
            let oz = this.out[k + 2];
            let dx = ball.x - this.rest[k];
            let dy = ball.y - this.rest[k + 1];
            let dz = ball.z - this.rest[k + 2];
            let along = dx * ox + dy * oy + dz * oz + kBallRadius;
            if (along <= 0) {
                continue;
            }
            let flat = Mathf.max(dx * dx + dy * dy + dz * dz - (along - kBallRadius) * (along - kBallRadius), 0);
            let want = along * Mathf.exp(-flat * 2.6) * Mathf.min(1, this.hold[i] * 1.6);
            let now = this.move[k] * ox + this.move[k + 1] * oy + this.move[k + 2] * oz;
            if (want > now) {
                let d = want - now;
                this.move[k] += ox * d;
                this.move[k + 1] += oy * d;
                this.move[k + 2] += oz * d;
            }
        }
    }

    private write(): void {
        let to = changetype<usize>(this.lines);
        for (let i = 0; i < this.links.length; i++) {
            let k = this.links[i] * 3;
            let mx = this.move[k];
            let my = this.move[k + 1];
            let mz = this.move[k + 2];
            store<f32>(to, this.rest[k] + mx);
            store<f32>(to, Mathf.max(this.rest[k + 1] + my, 0.02), 4);
            store<f32>(to, this.rest[k + 2] + mz, 8);
            store<f32>(to, Mathf.min((mx * mx + my * my + mz * mz) * 4, 0.45), 12);
            to += kStride;
        }
    }
}
