// How a player gets about: running, standing off an opponent, and moving from
// one to the other or into a trick without a jerk.
import { Actor } from "./actor";
import { Flow, Follow, Spring, ease, lobe } from "./clip";
import { clampf } from "./physics";
import { P, Pose } from "./pose";

// A running figure; at half a turn the left leg is in front. `reach` is the
// length of his steps, 1 for a full stride.
export function running(mix: Pose, phase: f32, effort: f32, reach: f32): void {
    let s = Mathf.sin(phase);
    let c = Mathf.cos(phase);
    let e = 0.35 + 0.65 * effort;
    // The hips turn with the leg in front and drop on the side in the air; the
    // ribs turn and tip the other way. An elbow closes in front and opens behind.
    // Short quick steps move the arms and the trunk less.
    let wide = 0.25 + 0.75 * Mathf.min(reach, 1);
    let twist = s * e * wide;
    let tip = c * e * wide;
    let front = 0.5 + 0.5 * s * wide;
    let behind = 0.5 - 0.5 * s * wide;
    mix.hips(0.040 * s * s * effort * reach, 0.04 + 0.12 * e, -0.20 * twist).set(P.roll, -0.085 * tip)
        .chest(0.07 + 0.09 * e + 0.04 * Mathf.sin(phase * 2) * e * wide, 0.46 * twist, 0.13 * tip).head(-0.02 - 0.03 * e, -0.24 * twist)
        .armL(-0.10 * e - 0.82 * twist, 0.26 - 0.10 * behind * e, 0.35 + (0.70 + 0.75 * behind) * e, -0.05 * e)
        .armR(-0.10 * e + 0.82 * twist, 0.26 - 0.10 * front * e, 0.35 + (0.70 + 0.75 * front) * e, -0.05 * e)
        .legL((0.26 + 0.76 * s * reach) * e, 0.03 + 0.085 * tip, (0.30 + 1.50 * lobe(c)) * e + 0.02, (0.10 - 0.50 * lobe(-s) * reach) * e)
        .legR((0.26 - 0.76 * s * reach) * e, 0.03 - 0.085 * tip, (0.30 + 1.50 * lobe(-c)) * e + 0.02, (0.10 - 0.50 * lobe(s) * reach) * e);
    for (let i = <i32>P.gripL; i < mix.v.length; i++) {
        mix.v[i] = 0;
    }
    mix.v[P.x] = 0;
    mix.v[P.z] = 0;
    mix.v[P.headRoll] = -0.03 * tip;
}

// Knees bent, arms out, on his toes; the feet patter with `phase`.
export function guarding(mix: Pose, phase: f32, effort: f32): void {
    let s = Mathf.sin(phase);
    let e = 0.12 + 0.88 * effort;
    let up = Mathf.max(0, s) * e;
    let down = Mathf.max(0, -s) * e;
    for (let i = 0; i < mix.v.length; i++) {
        mix.v[i] = 0;
    }
    mix.hips(0, 0.26, 0.14).set(P.roll, s * 0.04 * e).chest(0.16, -0.08).head(-0.24)
        .armL(0.30 + s * 0.12 * e, 0.62, 0.85, 0.2).armR(0.18 - s * 0.12 * e, 0.62, 0.90, 0.2)
        .legL(0.58 + up * 0.30, 0.26 + down * 0.10, 0.84 + up * 0.55).legR(0.30 + down * 0.30, 0.26 + up * 0.10, 0.72 + down * 0.55);
}

export function wrap(a: f32): f32 {
    return a - Mathf.floor(a / (2 * Mathf.PI) + 0.5) * 2 * Mathf.PI;
}

// Moves one actor: say where he is and which way he looks, and he does the rest.
export class Mover {
    a: Actor;
    guard: f32 = 0;        // 1 when he stands off someone
    speed: f32 = 0;
    vx: f32 = 0;           // how he moves over the grass
    vz: f32 = 0;
    spin: f32 = 0;         // turned on top of where he looks
    groove: f32 = 0;       // how much he sways and rolls his shoulders over the ball
    stretch: f32 = 0;      // how much longer his strides get at full speed
    private grooveNow: f32 = 0;
    private ahead: Pose = new Pose();
    private act: Flow? = null;
    private actAge: f32 = 0;
    private actMix: f32 = 0;
    private hold: Pose? = null; // a way to stand, for as long as it is set
    private holdMix: f32 = 0;
    private lastHold: Pose = new Pose();
    private want: Pose = new Pose();
    private mix: Pose = new Pose();
    private soft: Follow = new Follow();
    private turn: Spring = new Spring();
    private look: f32 = 0;
    private steps: f32 = 0;
    private guardNow: f32 = 0;
    private time: f32 = 0;

    constructor(a: Actor, offset: f32) {
        this.a = a;
        this.time = offset;
    }

    place(x: f32, z: f32, facing: f32, guard: f32): void {
        let a = this.a;
        a.x = x;
        a.z = z;
        a.facing = facing;
        a.lift = 0;
        a.air = 0;
        a.tilt = 0;
        a.reach = 0;
        a.plantL = 0;
        a.plantR = 0;
        a.grounded = true;
        a.springy = 24;
        this.guard = guard;
        this.guardNow = guard;
        this.speed = 0;
        this.vx = 0;
        this.vz = 0;
        this.spin = 0;
        this.act = null;
        this.actMix = 0;
        this.groove = 0;
        this.grooveNow = 0;
        this.hold = null;
        this.holdMix = 0;
        this.look = facing;
        this.turn.start(facing);
        this.shape(0);
        this.soft.start(this.want, this.want, 0);
        a.pose.copy(this.want);
        a.settle();
        a.solve(0);
    }

    // Plays a trick from its start; `null` goes back to running.
    play(act: Flow?, at: f32 = 0): void {
        if (act != null) {
            this.act = act;
        }
        this.actAge = act != null ? at : -1;
    }

    // Where the trick is now, when something else keeps the time.
    seek(at: f32): void {
        this.actAge = at;
    }

    // Towards a speed, as quick as legs allow.
    drift(vx: f32, vz: f32, quick: f32, dt: f32, facing: f32): void {
        let k = 1 - Mathf.exp(-quick * dt);
        this.advance(dt, this.a.x + (this.vx + (vx - this.vx) * k) * dt, this.a.z + (this.vz + (vz - this.vz) * k) * dt, facing);
    }

    // Towards a place, without a jerk.
    reach(x: f32, z: f32, quick: f32, dt: f32, facing: f32): void {
        let gx = this.a.x - x;
        let gz = this.a.z - z;
        let e = Mathf.exp(-quick * dt);
        let mx = (this.vx + quick * gx) * dt;
        let mz = (this.vz + quick * gz) * dt;
        this.advance(dt, x + (gx + mx) * e, z + (gz + mz) * e, facing);
    }

    // Stopped in a turn: the rest of it unwinds.
    unwind(): void {
        this.turn.x += wrap(this.spin);
        this.spin = 0;
    }

    stand(as: Pose?): void {
        this.hold = as;
        if (as != null) {
            this.lastHold = as;
        }
    }

    advance(dt: f32, x: f32, z: f32, facing: f32): void {
        let a = this.a;
        if (dt <= 0) {
            return;
        }
        let vx = (x - a.x) / dt;
        let vz = (z - a.z) / dt;
        this.vx = vx;
        this.vz = vz;
        a.x = x;
        a.z = z;
        this.look += wrap(facing - this.look);
        a.facing = this.turn.step(this.look, 13, dt) + this.spin;
        let ahead = vx * Mathf.sin(facing) + vz * Mathf.cos(facing);
        let now = Mathf.min(Mathf.sqrt(vx * vx + vz * vz), 8);
        this.speed += (now - this.speed) * Mathf.min(1, dt * 14);
        let reach = clampf(this.speed / 2.5, 0.42, 1.05);
        let back: f32 = ahead < -0.15 * now ? -1 : 1;
        let long = 1 + this.stretch * clampf((this.speed - 3) / 4.5, 0, 1);
        this.steps += this.speed * dt / (0.78 * reach * long) * Mathf.PI * back;
        this.time += dt;
        this.guardNow += (this.guard - this.guardNow) * Mathf.min(1, dt * 7);
        this.grooveNow += (this.groove - this.grooveNow) * Mathf.min(1, dt * 6);
        this.actMix += ((this.act != null && this.actAge >= 0 ? <f32>1 : 0) - this.actMix) * Mathf.min(1, dt * 14);
        this.holdMix += ((this.hold != null ? <f32>1 : 0) - this.holdMix) * Mathf.min(1, dt * 9);
        if (this.actAge >= 0) {
            this.actAge += dt;
        }
        this.shape(this.speed, long);
        this.soft.step(this.want, dt, a.pose, 1 + 0.45 * this.actMix);
        let blink = (this.time + 0.6) / 3.1;
        a.loose.drawn = this.actMix;
        a.blink = blink - Mathf.floor(blink) < 0.04 ? 1 : 0;
        a.solve(dt);
    }

    private shape(speed: f32, long: f32 = 1): void {
        let v = this.want;
        running(v, this.steps, clampf(speed / 2.8, 0, 1), clampf(speed / 2.5, 0.42, 1.05) * (0.7 + 0.3 * long));
        // Standing still he breathes and shifts his weight.
        let still = 1 - ease(speed / 1.1);
        if (still > 0) {
            let b = Mathf.sin(this.time * 2.3);
            this.mix.copy(kEasy);
            this.mix.v[P.chestPitch] += b * 0.02;
            this.mix.v[P.armLOut] += b * 0.02;
            this.mix.v[P.armROut] += b * 0.02;
            v.blend(this.mix, still);
        }
        if (this.guardNow > 0.001) {
            guarding(this.mix, this.steps * 0.9 + this.time * 5, clampf(speed / 2.2, 0, 1));
            v.blend(this.mix, this.guardNow);
        }
        if (this.holdMix > 0.001) {
            this.mix.copy(this.lastHold);
            let b = Mathf.sin(this.time * 4.1);
            this.mix.v[P.chestPitch] += b * 0.02;
            this.mix.v[P.kneeL] += b * 0.05;
            this.mix.v[P.kneeR] += b * 0.05;
            v.blend(this.mix, this.holdMix);
        }
        if (this.grooveNow > 0.001) {
            // From one foot to the other: hips, then shoulders, then the head;
            // the arms are loose and go against it.
            let g = this.grooveNow;
            let w = this.time * 7.5;
            let s = Mathf.sin(w);
            let late = Mathf.sin(w - 0.7);
            let p = v.v;
            p[P.x] += s * 0.05 * g;
            p[P.roll] += s * 0.13 * g;
            p[P.legLOut] += (0.12 + s * 0.17) * g;
            p[P.legROut] += (0.12 - s * 0.17) * g;
            p[P.kneeL] += (0.22 + 0.24 * s) * g;
            p[P.kneeR] += (0.22 - 0.24 * s) * g;
            p[P.legL] += (0.12 + 0.12 * s) * g;
            p[P.legR] += (0.12 - 0.12 * s) * g;
            p[P.pitch] += 0.10 * g;
            p[P.chestPitch] += 0.06 * g;
            p[P.chestYaw] += late * 0.26 * g;
            p[P.chestRoll] += late * 0.20 * g;
            p[P.headRoll] -= late * 0.20 * g;
            p[P.headYaw] -= late * 0.14 * g;
            p[P.headPitch] -= 0.08 * g;
            p[P.armL] -= late * 0.42 * g;
            p[P.armR] += late * 0.42 * g;
            p[P.armLOut] += (0.20 + late * 0.16) * g;
            p[P.armROut] += (0.20 - late * 0.16) * g;
            p[P.elbowL] += (0.20 - late * 0.20) * g;
            p[P.elbowR] += (0.20 + late * 0.20) * g;
        }
        let act = this.act;
        if (act != null && this.actMix > 0.001) {
            let t = Mathf.max(this.actAge, 0);
            act.sample(t, this.mix);
            // Trunk, arms and head are slower to follow, so they start sooner.
            act.sample(t + 0.05, this.ahead);
            for (let k = <i32>P.chestPitch; k <= P.elbowR; k++) {
                this.mix.v[k] = this.ahead.v[k];
            }
            v.blend(this.mix, this.actMix);
        }
    }
}

const kEasy: Pose = new Pose().hips(0, 0.10).chest(0.08).head(0.02)
    .armL(0.12, 0.20, 0.66, -0.25).armR(-0.08, 0.24, 0.48, -0.15).legL(0.26, 0.14, 0.42).legR(0.0, 0.12, 0.20);
