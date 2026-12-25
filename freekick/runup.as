// How the free kick taker comes to the ball. A run-up is two curves over time,
// how far along the way he is and how many steps are still to come, with
// bends, hops and a way to wait.
import { P, Pose } from "./pose";
import { clampf } from "./physics";

// A smooth curve through keys. It starts at rest, and ends at rest or at speed.
export class Track {
    private t: Array<f32> = [];
    private v: Array<f32> = [];
    private m: Array<f32> = []; // second derivatives

    constructor(times: Array<f32>, values: Array<f32>, stops: bool = false) {
        this.t = times;
        this.v = values;
        let n = times.length;
        let c = new StaticArray<f32>(n);
        let d = new StaticArray<f32>(n);
        for (let i = 0; i < n - 1; i++) {
            let left: f32 = i > 0 ? times[i] - times[i - 1] : 0;
            let right = times[i + 1] - times[i];
            let into: f32 = i > 0 ? (values[i] - values[i - 1]) / left : 0;
            let out = (values[i + 1] - values[i]) / right;
            let p = 2 * (left + right) - (i > 0 ? left * c[i - 1] : 0);
            c[i] = right / p;
            d[i] = (6 * (out - into) - (i > 0 ? left * d[i - 1] : 0)) / p;
        }
        for (let i = 0; i < n; i++) {
            this.m.push(0);
        }
        if (stops) {
            let h = times[n - 1] - times[n - 2];
            let into = (values[n - 1] - values[n - 2]) / h;
            this.m[n - 1] = (-6 * into - h * d[n - 2]) / (2 * h - h * c[n - 2]);
        }
        for (let i = n - 2; i >= 0; i--) {
            this.m[i] = d[i] - c[i] * this.m[i + 1];
        }
    }

    at(time: f32): f32 {
        let n = this.t.length;
        let t = clampf(time, this.t[0], this.t[n - 1]);
        let i = 0;
        while (i < n - 2 && t > this.t[i + 1]) {
            i++;
        }
        let h = this.t[i + 1] - this.t[i];
        let b = (t - this.t[i]) / h;
        let a = 1 - b;
        return a * this.v[i] + b * this.v[i + 1] + ((a * a * a - a) * this.m[i] + (b * b * b - b) * this.m[i + 1]) * h * h / 6;
    }

    slope(time: f32): f32 {
        let n = this.t.length;
        let t = clampf(time, this.t[0] + 0.004, this.t[n - 1] - 0.004);
        return (this.at(t + 0.004) - this.at(t - 0.004)) / 0.008;
    }
}

export const kRunNames: Array<string> = ["Classic", "Stutter", "Power stance", "Hop skip", "Wide arc", "Slow walk", "Two step", "Zigzag"];

// What a player adds to every strike of his.
export class Flair {
    swing: f32; // size of the backswing and the follow-through
    arms: f32;  // how much wider he throws his arms
    roll: f32;  // how much further he leans away from the ball
    leap: f32;  // metres off the ground after the strike
    turn: f32;  // how far he spins round after it
    pause: f32; // seconds he holds the end of the swing

    constructor(swing: f32, arms: f32, roll: f32, leap: f32, turn: f32, pause: f32) {
        this.swing = swing;
        this.arms = arms;
        this.roll = roll;
        this.leap = leap;
        this.turn = turn;
        this.pause = pause;
    }
}

export class RunUp {
    flair: Flair;
    time: f32;          // from the release of the finger to the strike
    back: f32;          // where he waits: metres behind the ball
    side: f32;          // and to the side
    way: Track;         // 0 at the start, 1 at the ball
    steps: Track;       // steps left before the planted foot
    arc: f32 = 0;       // how far the way bows out
    zig: f32 = 0;       // how far he darts from side to side
    hold: f32 = 0;      // how long he stays as he stood
    hops: Array<f32> = []; // the middle of each hop
    bounce: f32 = 0;    // up and down while he waits
    stand: Pose;

    constructor(back: f32, side: f32, times: Array<f32>, way: Array<f32>, steps: Array<f32>, stand: Pose, flair: Flair) {
        this.flair = flair;
        this.time = -times[0];
        this.back = back;
        this.side = side;
        this.way = new Track(times, way);
        this.steps = new Track(times, steps);
        this.stand = stand;
    }

    hop(t: f32): f32 {
        let up: f32 = 0;
        for (let i = 0; i < this.hops.length; i++) {
            let u = clampf((t - this.hops[i]) / 0.36 + 0.5, 0, 1);
            let s = Mathf.sin(u * Mathf.PI);
            up += s * s;
        }
        return up;
    }
}

// No run-up at all: he is on the ball already and hits it in his stride.
export function snapShot(): RunUp {
    return new RunUp(0.9, 0.3, [-0.44, -0.22, 0], [0, 0.36, 1], [0.95, 0.40, -0.42], easy(), new Flair(0.85, 0, 0, 0, 0, 0));
}

export function runUps(): Array<RunUp> {
    let all: Array<RunUp> = [];
    all.push(new RunUp(2.45, 1.02, [-1.10, -0.825, -0.55, -0.275, 0], [0, 0.109, 0.375, 0.703, 1],
        [2.9, 2.5, 1.6, 0.55, -0.42], easy(), new Flair(1, 0, 0, 0, 0, 0)));

    // Runs, chops his steps to make the keeper move, and goes again.
    all.push(new RunUp(3.00, 0.86, [-1.90, -1.50, -1.15, -0.85, -0.60, -0.30, 0], [0, 0.14, 0.38, 0.50, 0.57, 0.76, 1],
        [6.6, 5.7, 4.2, 2.7, 1.5, 0.52, -0.42], easy(), new Flair(0.82, -0.25, -0.06, 0, 0, 0.10)));

    // Feet apart, a deep breath, then flat out.
    let power = new RunUp(3.30, 0.80, [-1.85, -1.25, -0.90, -0.60, -0.30, 0], [0, 0.012, 0.13, 0.39, 0.71, 1],
        [4.15, 3.9, 3.15, 1.92, 0.60, -0.42], astride(), new Flair(1.22, 0.22, 0.04, 0.20, 0, 0));
    power.hold = 0.50;
    all.push(power);

    let skip = new RunUp(3.00, 0.90, [-1.55, -1.15, -0.72, -0.35, 0], [0, 0.16, 0.47, 0.76, 1],
        [4.2, 3.4, 2.0, 0.72, -0.42], easy(), new Flair(1.05, 0.30, 0.02, 0.14, 0.25, 0));
    skip.hops = [-1.10, -0.66];
    all.push(skip);

    let arc = new RunUp(2.55, 1.00, [-1.35, -1.00, -0.65, -0.32, 0], [0, 0.12, 0.40, 0.72, 1],
        [3.7, 3.2, 2.05, 0.68, -0.42], easy(), new Flair(1.10, 0.26, 0.20, 0, 0.10, 0.06));
    arc.arc = 0.50;
    all.push(arc);

    // Hands on hips, a stroll, and a burst at the end.
    all.push(new RunUp(3.10, 0.84, [-2.10, -1.70, -1.20, -0.75, -0.40, 0], [0, 0.08, 0.26, 0.46, 0.69, 1],
        [5.4, 4.7, 3.2, 1.9, 0.85, -0.42], akimbo(), new Flair(0.78, -0.45, -0.08, 0, 0, 0.24)));

    all.push(new RunUp(1.40, 0.66, [-0.85, -0.58, -0.28, 0], [0, 0.15, 0.53, 1],
        [1.8, 1.45, 0.50, -0.42], casual(), new Flair(0.70, -0.30, -0.04, 0, 0, 0)));

    let zig = new RunUp(3.00, 0.80, [-1.80, -1.40, -1.00, -0.60, -0.30, 0], [0, 0.13, 0.36, 0.61, 0.80, 1],
        [6.6, 5.6, 4.0, 2.0, 0.66, -0.42], easy(), new Flair(1.10, 0.15, 0.06, 0.08, 0.70, 0));
    zig.zig = 0.24;
    zig.bounce = 1;
    all.push(zig);
    return all;
}

function easy(): Pose {
    return new Pose().hips(0, 0.03, -0.12).chest(0.08, 0.10).head(0.0, 0.04)
        .armL(-0.08, 0.17, 0.30, -0.10).armR(0.10, 0.15, 0.42, -0.25).legL(0.20, 0.13, 0.30, 0.06).legR(-0.07, 0.09, 0.10);
}

function astride(): Pose {
    return new Pose().hips(0, 0.02, -0.05).chest(-0.03, 0.06).head(0.02)
        .armL(-0.12, 0.40, 0.30, -0.1).armR(-0.02, 0.44, 0.38, -0.1).legL(0.10, 0.42, 0.20).legR(-0.02, 0.44, 0.08);
}

function akimbo(): Pose {
    return new Pose().hips(0, 0.01, 0.06).set(P.roll, 0.06).chest(-0.02, 0, -0.05).head(0.06)
        .armL(-0.35, 0.80, 1.75, -1.25).armR(-0.35, 0.80, 1.75, -1.25).legL(0.16, 0.18, 0.24).legR(0.00, 0.12, 0.02);
}

function casual(): Pose { // weight on one leg, one hand up to ask for quiet
    return new Pose().hips(0, 0.03, -0.12).set(P.roll, -0.05).chest(0.02, 0.06, 0.04).head(0.05)
        .armL(2.75, 0.30, 0.25).armR(0.00, 0.22, 0.28, 0.2).legL(0.02, 0.10, 0.04).legR(0.18, 0.20, 0.30);
}
