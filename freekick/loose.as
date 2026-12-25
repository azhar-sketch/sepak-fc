// What makes a body look alive between the poses. A pose says where the limbs
// should be; here they get weight: he rests on one leg and then the other, the
// ribs lean against the hips, the arms and the head arrive late and swing a
// little too far, and no knee or elbow ever locks.
import { ease } from "./clip";
import { clampf } from "./physics";
import { P, Pose, kPoseSize } from "./pose";

const kKnee: f32 = 0.17;  // the least a knee or an elbow is bent
const kElbow: f32 = 0.30;
const kMost: f32 = 0.55;  // how far a limb may trail its pose, radians

// A number on a spring that swings past its goal before it settles.
class Swing {
    x: f32 = 0;
    v: f32 = 0;

    start(x: f32): void {
        this.x = x;
        this.v = 0;
    }

    // The same for a limb: it may trail only so far, and gets there without a bump.
    trail(to: f32, quick: f32, firm: f32, dt: f32): f32 {
        return to + kMost * <f32>Math.tanh((this.step(to, quick, firm, dt) - to) / kMost);
    }

    // `quick` in radians a second; `firm` 1 does not swing at all.
    step(to: f32, quick: f32, firm: f32, dt: f32): f32 {
        let n = <i32>Mathf.ceil(dt * 200);
        let h = dt / <f32>n;
        for (let i = 0; i < n; i++) {
            this.v += ((to - this.x) * quick * quick - this.v * 2 * firm * quick) * h;
            this.x += this.v * h;
        }
        return this.x;
    }
}

export class Loose {
    v: StaticArray<f32> = new StaticArray<f32>(kPoseSize); // the pose with all that in it
    // The wrists: bent back, and turned in towards the body.
    wristL: f32 = 0;
    wristR: f32 = 0;
    drawn: f32 = 0; // 1 when the pose itself says where the weight is
    private limbs: Array<Swing> = [];   // chest, head and arms, from P.chestPitch to P.elbowR
    private hands: Array<Swing> = [new Swing(), new Swing()];
    private load: Swing = new Swing();  // 1 when the right leg has the weight, -1 the left
    private still: Swing = new Swing();
    private time: f32 = 0;

    constructor(offset: f32) {
        this.time = offset;
        for (let k = <i32>P.chestPitch; k <= P.elbowR; k++) {
            this.limbs.push(new Swing());
        }
    }

    // `speed` is how fast he goes over the grass. `fwd`, `side` and `up` are how
    // hard his hips are being pushed, in m/s2, side to his left. `free` is 0
    // when he stands and 1 when he flies or lies.
    step(pose: Pose, dt: f32, fresh: bool, speed: f32, fwd: f32, side: f32, up: f32, free: f32): void {
        let v = this.v;
        for (let k = 0; k < kPoseSize; k++) {
            v[k] = pose.v[k];
        }
        let run = dt > 0 && !fresh;
        this.time += dt;

        // Weight on one leg. The bent one carries less; when he waits he
        // changes over now and then.
        let calm = (1 - this.drawn) * (1 - ease(speed / 0.7)) * (1 - free) * (1 - ease((Mathf.max(v[P.kneeL], v[P.kneeR]) - 0.7) / 0.6));
        calm = run ? this.still.step(calm, 6, 1, dt) : this.keep(this.still, calm, fresh);
        let turn = Mathf.sin(this.time * 0.62);
        turn = turn / Mathf.sqrt(turn * turn + 0.02) * calm;
        let want = clampf((v[P.kneeL] - v[P.kneeR]) * 1.5 + turn, -1, 1) * (1 - free) * (1 - this.drawn);
        let load = run ? this.load.step(want, 13, 0.85, dt) : this.keep(this.load, want, fresh);
        let rest = turn * 0.5; // the free leg is let go
        v[P.legL] += Mathf.max(rest, 0) * 0.34;
        v[P.kneeL] += Mathf.max(rest, 0) * 0.74;
        v[P.legR] += Mathf.max(-rest, 0) * 0.34;
        v[P.kneeR] += Mathf.max(-rest, 0) * 0.74;
        // The hips go out over the standing leg and tip; ribs and head lean back.
        v[P.x] -= load * 0.045;
        v[P.roll] += load * 0.13;
        let feet: f32 = load * 0.185;
        v[P.legLOut] += feet;
        v[P.legROut] -= feet;
        v[P.chestRoll] -= load * 0.23;
        v[P.headRoll] += load * 0.09;
        v[P.chestYaw] += turn * 0.09;
        v[P.yaw] -= turn * 0.07;
        // The arm over the free hip hangs in front, the other by the side.
        v[P.armL] += turn * 0.10;
        v[P.armR] -= turn * 0.10;
        v[P.elbowL] += Mathf.max(turn, 0) * <f32>0.12;
        v[P.elbowR] += Mathf.max(-turn, 0) * <f32>0.12;

        this.unlock(P.kneeL, kKnee, P.legL);
        this.unlock(P.kneeR, kKnee, P.legR);
        v[P.elbowL] = atLeast(v[P.elbowL], kElbow);
        v[P.elbowR] = atLeast(v[P.elbowR], kElbow);

        // He is thrown about by his own speed.
        v[P.chestPitch] -= clampf(fwd, -14, 14) * 0.011;
        v[P.chestRoll] -= clampf(side, -14, 14) * 0.010;
        v[P.armL] -= clampf(fwd, -14, 14) * 0.012;
        v[P.armR] -= clampf(fwd, -14, 14) * 0.012;
        v[P.armLOut] -= clampf(up, -14, 14) * 0.009;
        v[P.armROut] -= clampf(up, -14, 14) * 0.009;
        v[P.headPitch] += clampf(up, -14, 14) * 0.006;

        // Trunk, head and arms on springs, slower the further out they are.
        for (let k = <i32>P.chestPitch; k <= P.elbowR; k++) {
            let s = this.limbs[k - P.chestPitch];
            if (!run) {
                this.keep(s, v[k], fresh);
                continue;
            }
            if (k < P.headPitch) {
                v[k] += (s.trail(v[k], 19, 0.55, dt) - v[k]) * 0.80;
            } else if (k < P.armL) {
                v[k] += (s.trail(v[k], 15, 0.50, dt) - v[k]) * 0.80;
            } else if (k == P.elbowL || k == P.elbowR) {
                v[k] += (s.trail(v[k], 13, 0.42, dt) - v[k]) * 0.85;
            } else {
                v[k] += (s.trail(v[k], 16, 0.50, dt) - v[k]) * 0.85;
            }
        }
        v[P.elbowL] = Mathf.max(v[P.elbowL], 0.04);
        v[P.elbowR] = Mathf.max(v[P.elbowR], 0.04);
        this.wristL = this.wrist(0, <i32>P.armL, <i32>P.gripL, run, fresh, dt);
        this.wristR = this.wrist(1, <i32>P.armR, <i32>P.gripR, run, fresh, dt);
    }

    // A hand hangs from the arm and drags behind it.
    private wrist(i: i32, arm: i32, grip: i32, run: bool, fresh: bool, dt: f32): f32 {
        let a = arm - P.chestPitch;
        let to = clampf((this.limbs[a].v + this.limbs[a + 3].v) * 0.06, -0.75, 0.75) * (1 - Mathf.min(this.v[grip], 1));
        let s = this.hands[i];
        return run ? s.trail(to, 17, 0.42, dt) : this.keep(s, to, fresh);
    }

    // Without time passing: starts a spring when he is new, else leaves it be.
    private keep(s: Swing, to: f32, fresh: bool): f32 {
        if (fresh) {
            s.start(to);
        }
        return to;
    }

    private unlock(knee: i32, least: f32, leg: i32): void {
        let v = this.v;
        let was = v[knee];
        v[knee] = atLeast(was, least);
        v[leg] += (v[knee] - was) * 0.5;
    }
}

// max(v, least), round at the corner.
function atLeast(v: f32, least: f32): f32 {
    let d = v - least;
    return least + 0.5 * (d + Mathf.sqrt(d * d + 0.008));
}
