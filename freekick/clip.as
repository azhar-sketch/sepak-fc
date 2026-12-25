// Motion over time: poses joined by curves, and springs that chase them.
import { clampf } from "./physics";
import { P, Pose, kPoseSize } from "./pose";

// Poses at moments, joined by a natural cubic spline: speed and acceleration
// both run on through every key, so no key can be seen going by.
export class Clip {
    times: Array<f32> = [];
    poses: Array<Pose> = [];
    private curve: Array<Pose> = []; // second derivatives at the keys

    key(time: f32, pose: Pose): void {
        this.times.push(time);
        this.poses.push(pose);
    }

    // After the last key.
    finish(): void {
        let n = this.times.length;
        for (let i = 0; i < n; i++) {
            this.curve.push(new Pose());
        }
        let t = this.times;
        let c = new StaticArray<f32>(n);
        let d = new StaticArray<f32>(n);
        for (let k = 0; k < kPoseSize; k++) {
            // The motion starts and ends at rest.
            for (let i = 0; i < n; i++) {
                let left: f32 = i > 0 ? t[i] - t[i - 1] : 0;
                let right: f32 = i < n - 1 ? t[i + 1] - t[i] : 0;
                let into: f32 = i > 0 ? (this.poses[i].v[k] - this.poses[i - 1].v[k]) / left : 0;
                let out: f32 = i < n - 1 ? (this.poses[i + 1].v[k] - this.poses[i].v[k]) / right : 0;
                let m = 2 * (left + right) - (i > 0 ? left * c[i - 1] : 0);
                c[i] = right / m;
                d[i] = (6 * (out - into) - (i > 0 ? left * d[i - 1] : 0)) / m;
            }
            let next: f32 = 0;
            for (let i = n - 1; i >= 0; i--) {
                next = d[i] - c[i] * next;
                this.curve[i].v[k] = next;
            }
        }
    }

    sample(at: f32, out: Pose): void {
        let n = this.times.length;
        let t = clampf(at, this.times[0], this.times[n - 1]);
        let i = 0;
        while (i < n - 2 && t > this.times[i + 1]) {
            i++;
        }
        let h = this.times[i + 1] - this.times[i];
        let b = (t - this.times[i]) / h;
        let a = 1 - b;
        let p = this.poses[i].v;
        let q = this.poses[i + 1].v;
        let pc = this.curve[i].v;
        let qc = this.curve[i + 1].v;
        for (let k = 0; k < kPoseSize; k++) {
            out.v[k] = a * p[k] + b * q[k] + ((a * a * a - a) * pc[k] + (b * b * b - b) * qc[k]) * h * h / 6;
        }
        // Joints that only fold one way.
        out.v[P.kneeL] = soft(out.v[P.kneeL]);
        out.v[P.kneeR] = soft(out.v[P.kneeR]);
        out.v[P.elbowL] = soft(out.v[P.elbowL]);
        out.v[P.elbowR] = soft(out.v[P.elbowR]);
    }
}

// Like max(0, v), but round at the corner.
export function soft(v: f32): f32 {
    return 0.5 * (v + Mathf.sqrt(v * v + 0.012));
}

// One round hill a turn, for c = 1, and flat on the far side.
export function lobe(c: f32): f32 {
    return (0.5 + 0.5 * c) * (0.5 + 0.5 * c);
}

// From 0 to 1 with no kink in speed or in acceleration at either end.
export function ease(v: f32): f32 {
    let t = clampf(v, 0, 1);
    return t * t * t * (t * (t * 6 - 15) + 10);
}

// Poses at moments that never swing past a key: he settles into each one and
// can hold it. The corners this leaves are taken off by a Follow.
export class Flow {
    private times: Array<f32> = [];
    private poses: Array<Pose> = [];
    private slopes: Array<Pose> = [];

    key(time: f32, pose: Pose): Flow {
        this.times.push(time);
        this.poses.push(pose);
        return this;
    }

    // The same with left and right swapped.
    mirror(): Flow {
        let f = new Flow();
        for (let i = 0; i < this.times.length; i++) {
            let p = this.poses[i].clone();
            p.mirror();
            f.key(this.times[i], p);
        }
        f.finish();
        return f;
    }

    // After the last key.
    finish(): void {
        let n = this.times.length;
        for (let i = 0; i < n; i++) {
            let m = new Pose();
            if (i > 0 && i < n - 1) {
                let h0 = this.times[i] - this.times[i - 1];
                let h1 = this.times[i + 1] - this.times[i];
                for (let k = 0; k < kPoseSize; k++) {
                    let d0 = (this.poses[i].v[k] - this.poses[i - 1].v[k]) / h0;
                    let d1 = (this.poses[i + 1].v[k] - this.poses[i].v[k]) / h1;
                    m.v[k] = d0 * d1 > 0 ? 3 * (h0 + h1) / ((2 * h1 + h0) / d0 + (h1 + 2 * h0) / d1) : 0;
                }
            }
            this.slopes.push(m);
        }
    }

    sample(at: f32, out: Pose): void {
        let n = this.times.length;
        let t = clampf(at, this.times[0], this.times[n - 1]);
        let i = 0;
        while (i < n - 2 && t > this.times[i + 1]) {
            i++;
        }
        let h = this.times[i + 1] - this.times[i];
        let u = (t - this.times[i]) / h;
        let w = u * u * (3 - 2 * u);
        let a = u * (1 - u) * (1 - u) * h;
        let b = -u * u * (1 - u) * h;
        let p = this.poses[i].v;
        let q = this.poses[i + 1].v;
        let pm = this.slopes[i].v;
        let qm = this.slopes[i + 1].v;
        for (let k = 0; k < kPoseSize; k++) {
            out.v[k] = p[k] + (q[k] - p[k]) * w + pm[k] * a + qm[k] * b;
        }
    }
}

// The same for one number.
export class Line {
    private flow: Flow = new Flow();
    private out: Pose = new Pose();

    constructor(times: Array<f32>, values: Array<f32>) {
        for (let i = 0; i < times.length; i++) {
            this.flow.key(times[i], new Pose().set(P.x, values[i]));
        }
        this.flow.finish();
    }

    at(t: f32): f32 {
        this.flow.sample(t, this.out);
        return this.out.v[P.x];
    }
}

// A number on a spring without bounce. It is solved exactly, so it holds at
// any frame rate.
export class Spring {
    x: f32 = 0;
    v: f32 = 0;

    start(x: f32, v: f32 = 0): void {
        this.x = x;
        this.v = v;
    }

    step(to: f32, quick: f32, dt: f32): f32 {
        let d = this.x - to;
        let c = this.v + quick * d;
        let e = Mathf.exp(-quick * dt);
        this.x = to + (d + c * dt) * e;
        this.v = (this.v - quick * c * dt) * e;
        return this.x;
    }
}

// A whole pose on springs. The hips lead, the chest follows, then the arms
// and the head: that is what makes a body look loose.
export class Follow {
    private parts: Array<Spring> = [];

    constructor() {
        for (let k = 0; k < kPoseSize; k++) {
            this.parts.push(new Spring());
        }
    }

    // From `now`, moving on as it did since `last`.
    start(last: Pose, now: Pose, dt: f32): void {
        for (let k = 0; k < kPoseSize; k++) {
            this.parts[k].start(now.v[k], dt > 0 ? (now.v[k] - last.v[k]) / dt : 0);
        }
    }

    // `brisk` above 1 keeps closer to the pose.
    step(to: Pose, dt: f32, out: Pose, brisk: f32 = 1): void {
        for (let k = 0; k < kPoseSize; k++) {
            out.v[k] = this.parts[k].step(to.v[k], quick(k) * brisk, dt);
        }
    }
}

function quick(k: i32): f32 {
    if (k < P.chestPitch || (k >= P.legL && k < P.gripL)) {
        return 30;
    }
    return k < P.headPitch ? 22 : k < P.armL ? 13 : 17;
}
