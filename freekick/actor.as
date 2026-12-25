// One player on the pitch: turns a pose into bones, plants feet and hands with
// two-bone reach, and offers its limbs for the ball to hit.
import { Mat4 } from "rive/mat4";
import { Vector } from "rive/vector";
import { Bone, kAnkle, kForeArm, kHips, kParent, kRest, kShin, kThigh, kUpperArm } from "./body";
import { kActorBytes, kBones, kColors, kInfo, kSway, vec4 } from "./gfx";
import { Ball, clampf } from "./physics";
import { Loose } from "./loose";
import { P, Pose } from "./pose";

const kHead: f32 = 0.92; // heads are built a little large

export class Actor {
    slot: i32;
    pose: Pose = new Pose();
    // Standing place on the grass and the way it faces: 0 is +z, towards the
    // kicker, and it grows to the player's left.
    x: f32 = 0;
    z: f32 = 0;
    facing: f32 = 0;
    lift: f32 = 0;           // feet off the grass
    grounded: bool = true;   // rest the lower foot on the grass
    air: f32 = 0;            // 1 while nothing carries him and `lift` and the pose set the height
    springy: f32 = 0;        // how fast the height follows the feet, 0 for at once
    private ride: f32 = 0;
    private rideSpeed: f32 = 0;
    number: f32 = 0;
    pattern: f32 = 0;
    face: f32 = 0;
    traits: StaticArray<f32> = new StaticArray<f32>(kColors); // of a face of his own, see roster.as
    size: f32 = 1;           // only how he is drawn
    palette: StaticArray<u32> = new StaticArray<u32>(kColors);
    joints: Array<Mat4> = [];
    // Points to hold to, when set.
    plantL: f32 = 0;
    plantR: f32 = 0;
    plantLAt: Vector = Vector.xyz(0, 0, 0);
    plantRAt: Vector = Vector.xyz(0, 0, 0);
    reach: f32 = 0;
    reachAt: Vector = Vector.xyz(0, 0, 0);
    reachGap: f32 = 0.10;
    // Overrides the lean with an axis for the spine; for dives.
    tilt: f32 = 0;
    // Cloth lag.
    private sway: Vector = Vector.xyz(0, 0, 0);
    private swaySpeed: Vector = Vector.xyz(0, 0, 0);
    private lastHips: Vector = Vector.xyz(0, 0, 0);
    private lastMove: Vector = Vector.xyz(0, 0, 0);
    private fresh: bool = true;
    loose: Loose;
    private push: Vector = Vector.xyz(0, 0, 0); // what the hips are pushed with, m/s2, evened out
    private prior: StaticArray<f32> = new StaticArray<f32>(kBones * 3);
    private velocity: StaticArray<f32> = new StaticArray<f32>(kBones * 3);
    blink: f32 = 0;

    // The looks of another man: his colours, his face, his number and height.
    like(a: Actor): void {
        for (let i = 0; i < kColors; i++) {
            this.palette[i] = a.palette[i];
            this.traits[i] = a.traits[i];
        }
        this.face = Mathf.floor(a.face);
        this.number = a.number;
        this.size = a.size;
        this.pattern = a.pattern;
    }

    constructor(slot: i32) {
        this.slot = slot;
        this.loose = new Loose(<f32>slot * 2.3);
        for (let i = 0; i < kBones; i++) {
            this.joints.push(Mat4.identity());
        }
    }

    joint(b: i32): Vector {
        let m = this.joints[b].m;
        return Vector.xyz(m[12], m[13], m[14]);
    }

    // The palm, past the wrist.
    palm(side: i32): Vector {
        return this.joints[side == 0 ? Bone.foreL : Bone.foreR].transformPoint(0, -kForeArm, 0);
    }

    settle(): void {
        this.fresh = true;
        this.loose.drawn = 0;
    }

    // Bones from the pose.
    solve(dt: f32): void {
        let sin = Mathf.sin(this.facing);
        let cos = Mathf.cos(this.facing);
        let move = this.lastMove;
        let push = this.push;
        let free = Mathf.max(this.air, this.grounded ? <f32>0 : 1);
        this.loose.step(this.pose, dt, this.fresh, Mathf.sqrt(move.x * move.x + move.z * move.z),
            push.x * sin + push.z * cos, push.x * cos - push.z * sin, push.y, free);
        let v = this.loose.v;
        let px = this.x + v[P.x] * cos + v[P.z] * sin;
        let pz = this.z - v[P.x] * sin + v[P.z] * cos;
        let root = Mat4.fromTranslation(px, kHips + v[P.y] + this.lift, pz)
            * Mat4.fromRotationZ(-this.tilt)
            * Mat4.fromRotationY(this.facing + v[P.yaw]);
        root = root * Mat4.fromRotationX(v[P.pitch]) * Mat4.fromRotationZ(-v[P.roll]);
        this.joints[0] = root;
        // The turn is shared by the loins and the ribs, over the slight bow
        // that every back has.
        let half = Mat4.fromRotationY(v[P.chestYaw] * 0.5) * Mat4.fromRotationX(v[P.chestPitch] * 0.5 - 0.06) * Mat4.fromRotationZ(-v[P.chestRoll] * 0.5);
        this.hang(Bone.chest, half);
        this.hang(Bone.upper, Mat4.fromRotationX(0.15) * half);
        this.hang(Bone.head, Mat4.fromRotationY(v[P.headYaw]) * Mat4.fromRotationX(v[P.headPitch] - 0.05) * Mat4.fromRotationZ(-v[P.headRoll]));
        this.joints[Bone.head] = this.joints[Bone.head] * Mat4.fromScale(kHead, kHead, kHead);
        for (let side = 0; side < 2; side++) {
            let s: f32 = side == 0 ? 1 : -1;
            let a = side == 0 ? <i32>P.armL : <i32>P.armR;
            let up = side == 0 ? Bone.armL : Bone.armR;
            // The shoulder goes with the arm: up when he lifts it, forward when
            // he reaches, and it hangs when he does nothing.
            let raise = 0.5 - 0.5 * Mathf.cos(v[a]) * Mathf.cos(v[a + 1]);
            this.hang(up, Mat4.fromTranslation(-s * 0.012 * raise, 0.060 * raise - 0.008, 0.036 * Mathf.sin(v[a]) * Mathf.cos(v[a + 1]))
                * Mat4.fromRotationX(-v[a]) * Mat4.fromRotationZ(s * v[a + 1]) * Mat4.fromRotationY(s * v[a + 2]));
            this.hang(up + 1, Mat4.fromRotationX(-v[a + 3]));
            let l = side == 0 ? <i32>P.legL : <i32>P.legR;
            let thigh = side == 0 ? Bone.thighL : Bone.thighR;
            this.hang(thigh, Mat4.fromRotationX(-v[l]) * Mat4.fromRotationZ(s * v[l + 1]));
            this.hang(thigh + 1, Mat4.fromRotationX(v[l + 2]));
            this.hang(thigh + 2, Mat4.fromRotationX(-v[l + 3]));
        }
        if (this.grounded) {
            // The lower foot carries him; the change of foot is rounded off.
            let left = this.sole(Bone.footL);
            let right = this.sole(Bone.footR);
            let near = Mathf.max(0.06 - Mathf.abs(left - right), 0);
            let low = Mathf.min(left, right) - near * near * 4;
            // Or he is down on a knee, or lies there.
            let knee = Mathf.min(this.joint(Bone.shinL).y, this.joint(Bone.shinR).y) - 0.062;
            knee = Mathf.min(knee, Mathf.min(this.joint(Bone.footL).y, this.joint(Bone.footR).y) - 0.040);
            knee = Mathf.min(knee, this.joint(Bone.hips).y - 0.15);
            knee = Mathf.min(knee, Mathf.min(this.joint(Bone.armL).y, this.joint(Bone.armR).y) - 0.080);
            knee = Mathf.min(knee, Mathf.min(this.joint(Bone.foreL).y, this.joint(Bone.foreR).y) - 0.045);
            let both = Mathf.max(0.06 - Mathf.abs(low - knee), 0);
            low = (Mathf.min(low, knee) - both * both * 4 - this.lift - v[P.y]) * (1 - this.air);
            if (this.springy > 0) {
                // The weight rides on the legs like on a spring.
                if (this.fresh || dt <= 0) {
                    this.ride = low;
                    this.rideSpeed = 0;
                }
                let h = dt * 0.25;
                for (let n = 0; n < 4; n++) {
                    let w = this.springy;
                    this.rideSpeed += ((low - this.ride) * w * w - this.rideSpeed * 2 * w) * h;
                    this.ride += this.rideSpeed * h;
                }
                low = this.ride;
            }
            for (let i = 0; i < <i32>Bone.handL; i++) {
                this.joints[i].m[13] -= low;
            }
        }
        let forward = Vector.xyz(sin, 0, cos);
        if (this.plantL > 0) {
            this.plant(Bone.thighL, this.plantLAt, this.plantL, forward);
        }
        if (this.plantR > 0) {
            this.plant(Bone.thighR, this.plantRAt, this.plantR, forward);
        }
        if (this.reach > 0) {
            let across = this.joints[Bone.upper];
            let side = Vector.xyz(across.m[0], across.m[1], across.m[2]) * this.reachGap;
            this.grasp(Bone.armL, this.reachAt + side, this.reach);
            this.grasp(Bone.armR, this.reachAt - side, this.reach);
        }
        this.hold(Bone.armL, P.gripL, 1);
        this.hold(Bone.armR, P.gripR, -1);
        let firm = 1 - Mathf.min(this.reach, 1);
        let easyL = firm * (1 - Mathf.min(v[P.gripL], 1));
        let easyR = firm * (1 - Mathf.min(v[P.gripR], 1));
        this.hang(Bone.handL, Mat4.fromRotationX(this.loose.wristL * firm) * Mat4.fromRotationZ(-0.20 * easyL));
        this.hang(Bone.handR, Mat4.fromRotationX(this.loose.wristR * firm) * Mat4.fromRotationZ(0.20 * easyR));
        this.trackCloth(dt);
        this.trackSpeed(dt);
    }

    // Takes a hand to its place by the chest, the elbow out and down.
    private hold(arm: i32, grip: i32, side: f32): void {
        let v = this.loose.v;
        let firm = v[grip];
        if (firm < 0.01) {
            return;
        }
        // Places are measured from the chest's joint, below the ribs'.
        let chest = this.joints[Bone.upper];
        let below = kRest[Bone.upper * 3 + 1] - kRest[Bone.chest * 3 + 1];
        let at = chest.transformPoint(v[grip + 1] / firm, v[grip + 2] / firm - below, v[grip + 3] / firm);
        let m = chest.m;
        let pole = Vector.xyz(m[0], m[1], m[2]) * (side * 0.66) - Vector.xyz(m[4], m[5], m[6]) * 0.72 - Vector.xyz(m[8], m[9], m[10]) * 0.22;
        this.bend(arm, at, kUpperArm, kForeArm, pole.normalized(), Mathf.min(firm, 1));
    }

    // Height of a boot's sole at heel or toe, whichever is lower.
    private sole(foot: i32): f32 {
        let m = this.joints[foot];
        return Mathf.min(m.transformPoint(0, -kAnkle, -0.07).y, m.transformPoint(0, -kAnkle, 0.15).y);
    }

    private hang(b: i32, turn: Mat4): void {
        let p = kParent[b];
        this.joints[b] = this.joints[p]
            * Mat4.fromTranslation(kRest[b * 3] - kRest[p * 3], kRest[b * 3 + 1] - kRest[p * 3 + 1], kRest[b * 3 + 2] - kRest[p * 3 + 2])
            * turn;
    }

    private plant(thigh: i32, at: Vector, amount: f32, forward: Vector): void {
        let foot = thigh + 2;
        let was = this.joints[foot];
        let end = this.bend(thigh, Vector.xyz(at.x, kAnkle + at.y, at.z), kThigh, kShin, forward, amount);
        this.joints[foot] = between(was, Vector.xyz(0, 1, 0), forward, amount, end);
    }

    private grasp(arm: i32, at: Vector, amount: f32): void {
        // Elbows point back and down.
        let m = this.joints[Bone.upper].m;
        this.bend(arm, at, kUpperArm, kForeArm, Vector.xyz(m[8], m[9], m[10]) * -1, amount);
    }

    // Two bones from joint `a` to `target`; the middle bends towards `pole`.
    // `amount` turns both bones part of the way there. Returns the far end.
    private bend(a: i32, target: Vector, l1: f32, l2: f32, pole: Vector, amount: f32): Vector {
        let from = this.joint(a);
        let d = target - from;
        let len = clampf(d.length(), 0.05, l1 + l2 - 0.002);
        let dir = d.normalized();
        let cosine = clampf((l1 * l1 + len * len - l2 * l2) / (2 * l1 * len), -1, 1);
        let aside = (pole - dir * pole.dot(dir)).normalized();
        let mid = from + dir * (l1 * cosine) + aside * (l1 * Mathf.sqrt(1 - cosine * cosine));
        let end = from + dir * len;
        // At rest a limb hangs along -y with the body's front at +z.
        let isArm = a == Bone.armL || a == Bone.armR;
        let front = isArm ? pole * -1 : pole;
        let upper = between(this.joints[a], (from - mid).normalized(), front, amount, from);
        let elbow = upper.transformPoint(0, -l1, 0);
        let lower = between(this.joints[a + 1], (mid - end).normalized(), front, amount, elbow);
        this.joints[a] = upper;
        this.joints[a + 1] = lower;
        return lower.transformPoint(0, -l2, 0);
    }

    private trackCloth(dt: f32): void {
        let hips = this.joint(0);
        if (this.fresh || dt <= 0) {
            this.lastHips = hips;
            this.lastMove = Vector.xyz(0, 0, 0);
            this.push = Vector.xyz(0, 0, 0);
            this.sway = Vector.xyz(0, 0, 0);
            this.swaySpeed = Vector.xyz(0, 0, 0);
            return;
        }
        // Loose cloth trails the body and swings past it.
        let move = (hips - this.lastHips) * (1 / dt);
        let jolt = (move - this.lastMove) * (1 / dt);
        this.lastHips = hips;
        this.lastMove = move;
        this.push = Vector.lerp(this.push, jolt * Mathf.min(1, 25 / Mathf.max(jolt.length(), 0.001)), Mathf.min(1, dt * 18));
        let limit = Mathf.min(1, 60 / Mathf.max(jolt.length(), 0.001));
        let pull = jolt * (-0.55 * limit) - move * 1.6 - this.sway * 190 - this.swaySpeed * 13;
        let h = Mathf.min(dt, 0.02);
        this.swaySpeed = this.swaySpeed + pull * h;
        this.sway = this.sway + this.swaySpeed * h;
        let far = this.sway.length();
        if (far > 0.09) {
            this.sway = this.sway * (0.09 / far);
        }
    }

    private trackSpeed(dt: f32): void {
        for (let i = 0; i < kBones; i++) {
            let m = this.joints[i].m;
            for (let k = 0; k < 3; k++) {
                let now = m[12 + k];
                this.velocity[i * 3 + k] = this.fresh || dt <= 0 ? 0 : clampf((now - this.prior[i * 3 + k]) / dt, -9, 9);
                this.prior[i * 3 + k] = now;
            }
        }
        this.fresh = false;
    }

    private speedOf(b: i32): Vector {
        return Vector.xyz(this.velocity[b * 3], this.velocity[b * 3 + 1], this.velocity[b * 3 + 2]);
    }

    // True when the ball hit this body; 2 when it hit a hand.
    collide(ball: Ball, hand: f32, bounce: f32): i32 {
        let hips = this.joint(0);
        if (hips.distanceSquared(ball.pos) > 3.2) {
            return 0;
        }
        for (let side = 0; side < 2; side++) {
            let palm = this.palm(side);
            let fore = side == 0 ? Bone.foreL : Bone.foreR;
            if (ball.capsule(this.joint(fore), palm, hand, this.speedOf(fore), bounce)) {
                return 2;
            }
            if (ball.capsule(this.joint(fore - 1), this.joint(fore), 0.05, this.speedOf(fore), bounce)) {
                return 1;
            }
        }
        let skull = this.joints[Bone.head].transformPoint(0, 0.165, 0);
        if (ball.capsule(skull, skull, 0.14, this.speedOf(Bone.head), bounce)) {
            return 1;
        }
        let neck = this.joints[Bone.upper].transformPoint(0, 0.07, 0);
        if (ball.capsule(hips, neck, 0.15, this.speedOf(Bone.chest), bounce)) {
            return 1;
        }
        for (let side = 0; side < 2; side++) {
            let thigh = side == 0 ? Bone.thighL : Bone.thighR;
            if (ball.capsule(this.joint(thigh), this.joint(thigh + 1), 0.08, this.speedOf(thigh + 1), bounce)
                || ball.capsule(this.joint(thigh + 1), this.joint(thigh + 2), 0.055, this.speedOf(thigh + 2), bounce)) {
                return 1;
            }
        }
        return 0;
    }

    write(to: ArrayBuffer): void {
        let at = changetype<usize>(to) + <usize>(this.slot * kActorBytes);
        // Taller or smaller from where he stands.
        let s = this.size;
        let ox = this.x * (1 - s);
        let oz = this.z * (1 - s);
        for (let i = 0; i < kBones; i++) {
            // The bone's place now, after taking away its place at rest.
            let m = this.joints[i].m;
            let x = kRest[i * 3];
            let y = kRest[i * 3 + 1];
            let z = kRest[i * 3 + 2];
            let b = at + <usize>i * 64;
            vec4(b, m[0] * s, m[1] * s, m[2] * s, 0);
            vec4(b + 16, m[4] * s, m[5] * s, m[6] * s, 0);
            vec4(b + 32, m[8] * s, m[9] * s, m[10] * s, 0);
            vec4(b + 48,
                (m[12] - m[0] * x - m[4] * y - m[8] * z) * s + ox,
                (m[13] - m[1] * x - m[5] * y - m[9] * z) * s,
                (m[14] - m[2] * x - m[6] * y - m[10] * z) * s + oz, 1);
        }
        for (let i = 0; i < kColors; i++) {
            let c = this.palette[i];
            vec4(at + 1024 + <usize>i * 16, <f32>((c >> 16) & 255) / 255, <f32>((c >> 8) & 255) / 255, <f32>(c & 255) / 255, this.traits[i]);
        }
        vec4(at + kInfo, <f32>(40 + ((this.slot + 11) % 12 + 1) * 16), this.number, this.pattern, this.face);
        vec4(at + kSway, this.sway.x, this.sway.y, this.sway.z, this.blink);
    }
}

// A frame at `p` whose y axis is `up`, with z as close to `front` as it goes.
function basis(p: Vector, up: Vector, front: Vector): Mat4 {
    let x = Vector.cross3(up, front).normalized();
    let z = Vector.cross3(x, up);
    return Mat4.values(x.x, x.y, x.z, 0, up.x, up.y, up.z, 0, z.x, z.y, z.z, 0, p.x, p.y, p.z, 1);
}

// The frame `was`, turned by `amount` towards `basis(p, up, front)` and put at `p`.
function between(was: Mat4, up: Vector, front: Vector, amount: f32, p: Vector): Mat4 {
    let to = basis(p, up, front);
    let y = Vector.lerp(Vector.xyz(was.m[4], was.m[5], was.m[6]), up, amount).normalized();
    let z = Vector.lerp(Vector.xyz(was.m[8], was.m[9], was.m[10]), Vector.xyz(to.m[8], to.m[9], to.m[10]), amount);
    return basis(p, y, z);
}
