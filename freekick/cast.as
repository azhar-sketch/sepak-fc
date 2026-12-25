// The players and what they do over time: run-up, plant and strike, the
// jumping wall, the diving keeper. main.as owns the clock and the ball.
import { Vector } from "rive/vector";
import { Actor } from "./actor";
import { Bone, buildBody, kHips } from "./body";
import { Gfx, MeshBuffers } from "./gfx";
import { Hair, kHairColors, kHairLights } from "./hair";
import { Mesh } from "./mesh";
import { Ball, Shot, clampf, kBallRadius, kGoalHalf, kGoalHeight, kStep, kWallDistance, smooth01 } from "./physics";
import { P, Pose, kPoseSize } from "./pose";
import { Cheer, Flair, RunUp, runUps } from "./runup";

const kWallMen: i32 = 4;
// The kicker's first cut, the wall's from the left, the keeper's.
const kCuts: StaticArray<Hair> = [Hair.fade, Hair.afro, Hair.curtains, Hair.hawk, Hair.locs, Hair.tail];
const kGravity: f32 = 9.81;
const kKeeperX: f32 = 0.42;
const kKeeperZ: f32 = 0.42;

// Poses at moments, joined by a natural cubic spline: speed and acceleration
// both run on through every key, so no key can be seen going by.
class Clip {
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
function soft(v: f32): f32 {
    return 0.5 * (v + Mathf.sqrt(v * v + 0.012));
}

// One round hill a turn, for c = 1, and flat on the far side.
function lobe(c: f32): f32 {
    return (0.5 + 0.5 * c) * (0.5 + 0.5 * c);
}

// From 0 to 1 with no kink in speed or in acceleration at either end.
function ease(v: f32): f32 {
    let t = clampf(v, 0, 1);
    return t * t * t * (t * (t * 6 - 15) + 10);
}

// The strike of a right footed player: 0 is the touch. Each shot has its own
// lean, swing and finish.
function strikeClip(shot: Shot, f: Flair): Clip {
    let back: f32 = -1.05;      // how far the leg goes back
    let fold: f32 = 1.75;       // and how much the knee folds
    let across: f32 = -0.05;    // the leg's way through: negative goes across the body
    let lean: f32 = 0.10;       // of the trunk at the touch, forwards
    let end: f32 = 1.35;        // the leg at the end of its swing
    let open: f32 = -0.35;      // turn of the hips at the touch, negative opens to the right
    let roll: f32 = 0.20;       // lean away from the ball
    let toe: f32 = -0.45;
    switch (shot) {
        case Shot.curve: across = -0.30; open = -0.55; roll = 0.34; toe = -0.15; end = 1.25; break;
        case Shot.knuckle: back = -0.85; end = 0.70; lean = 0.24; roll = 0.12; toe = -0.55; open = -0.20; break;
        case Shot.power: back = -1.30; fold = 2.0; lean = 0.26; end = 1.60; open = -0.30; toe = -0.60; break;
        case Shot.chip: back = -0.62; fold = 1.35; lean = -0.20; end = 0.62; open = -0.20; toe = 0.05; break;
        default: across = 0.26; open = 0.05; roll = 0.10; toe = -0.65; end = 1.10; break;
    }
    back *= f.swing;
    fold = Mathf.min(fold * (0.4 + 0.6 * f.swing), 2.1);
    end *= 0.35 + 0.65 * f.swing;
    roll += f.roll;
    let w = f.arms;
    let late = f.pause;
    let c = new Clip();
    // Last long stride onto the left foot.
    c.key(-0.44, new Pose().hips(0, 0.10, open * 0.5 - 0.10).chest(0.10, 0.20).head(0.30)
        .armL(-0.35, 0.35, 1.0).armR(0.55, 0.25, 1.1).legL(0.45, 0.02, 0.75, 0.25).legR(-0.45, 0.02, 0.65, -0.3));
    // Drawn like a bow: leg back, opposite arm out, chest open.
    c.key(-0.20, new Pose().hips(0, -0.10, open - 0.35).set(P.roll, roll * 0.7).chest(-0.08, -0.34).head(0.42, 0.25)
        .armL(0.55, 1.20 + w, 0.40).armR(-0.75, 0.55 + w * 0.7, 0.7).legL(0.60, 0.04, 0.25, 0.20).legR(back, 0.10, fold * 0.75, -0.7));
    c.key(-0.09, new Pose().hips(0, -0.03, open - 0.14).set(P.roll, roll).chest(lean * 0.4, -0.22).head(0.45, 0.15)
        .armL(0.36, 1.45 + w, 0.35).armR(-0.62, 0.80 + w * 0.7, 0.6).legL(0.34, 0.05, 0.40, 0).legR(back * 0.48, 0.12, fold, -0.8));
    c.key(0, new Pose().hips(0, 0.02, open + 0.12).set(P.roll, roll).chest(lean + 0.12, 0.02).head(0.42, 0.05)
        .armL(-0.08, 1.38 + w, 0.40).armR(-0.18, 0.95 + w * 0.7, 0.5).legL(0.08, 0.05, 0.34, 0).legR(0.46, 0.10 + across * 0.3, 0.34, toe));
    c.key(0.11, new Pose().hips(0, 0.02, open + 0.42).set(P.roll, roll * 0.8).chest(lean + 0.20, 0.20).head(0.24)
        .armL(-0.44, 1.12 + w, 0.55).armR(0.28, 0.92 + w * 0.7, 0.5).legL(-0.08, 0.05, 0.22, 0).legR(end * 0.82 + 0.08, 0.05 + across * 0.7, 0.14, toe * 0.8));
    // The leg floats at the top of its swing, then comes down in front of him.
    c.key(0.26, new Pose().hips(0, 0.03, open + 0.60).set(P.roll, roll * 0.5).chest(lean + 0.16, 0.30).head(0.05)
        .armL(-0.60, 0.85 + w, 0.75).armR(0.45, 0.80 + w * 0.7, 0.6).legL(-0.20, 0.05, 0.16, -0.30).legR(end, across, 0.26, toe * 0.5));
    if (late > 0) {
        // He keeps the leg up there for a moment, to be looked at.
        c.key(0.26 + late, new Pose().hips(0, 0.02, open + 0.66).set(P.roll, roll * 0.45).chest(lean + 0.10, 0.28).head(-0.02)
            .armL(-0.52, 0.78 + w, 0.75).armR(0.40, 0.76 + w * 0.7, 0.6).legL(-0.18, 0.05, 0.16, -0.26).legR(end * 0.92, across, 0.24, toe * 0.4));
    }
    c.key(0.52 + late, new Pose().hips(0, 0.10, open * 0.3 + 0.24 + f.turn).set(P.roll, roll * 0.15).chest(0.16, 0.14).head(-0.06)
        .armL(-0.28, 0.56, 0.85).armR(0.22, 0.56, 0.8).legL(-0.22, 0.05, 0.34, -0.25).legR(0.50, across * 0.35, 0.58, 0.05));
    c.key(0.82 + late, new Pose().hips(0, 0.12, 0.04 + f.turn * 0.45).chest(0.12, 0.02).head(-0.12)
        .armL(0.06, 0.41, 0.80).armR(-0.04, 0.41, 0.75).legL(0.06, 0.10, 0.34, 0.02).legR(0.10, 0.12, 0.28, 0));
    c.key(1.15 + late, watching());
    c.finish();
    return c;
}

function standing(): Pose {
    return new Pose().hips(0, 0.02).chest(0.03).head(0.05)
        .armL(0.02, 0.24, 0.32, 0.2).armR(0.02, 0.24, 0.32, 0.2).legL(0.05, 0.16, 0.05).legR(0.02, 0.16, 0.05);
}

function watching(): Pose {
    return new Pose().hips(0, 0.10).chest(0.08).head(-0.12)
        .armL(0.15, 0.38, 0.75).armR(0.12, 0.38, 0.70).legL(0.18, 0.14, 0.34, 0).legR(-0.05, 0.14, 0.22, 0.0);
}

function handsOnHead(): Pose {
    return new Pose().hips(0, 0.06).chest(-0.06).head(0.30)
        .armL(2.45, 0.62, 2.25, -0.5).armR(2.45, 0.62, 2.25, -0.5).legL(0.10, 0.13, 0.12).legR(0.02, 0.13, 0.10);
}

function cheering(): Pose {
    return new Pose().hips(0, -0.06).chest(-0.14).head(-0.25)
        .armL(2.85, 0.42, 0.35).armR(2.85, 0.42, 0.35).legL(0.25, 0.14, 0.45, 0.1).legR(-0.10, 0.14, 0.55, -0.2);
}

function covered(): Pose {
    return new Pose().hips(0, 0.05).chest(0.10).head(-0.02)
        .armL(0.42, -0.06, 0.62, -0.85).armR(0.40, -0.06, 0.70, -0.85).legL(0.10, 0.05, 0.14).legR(0.08, 0.05, 0.14);
}

function braced(): Pose { // the wall's crouch before the jump
    return new Pose().hips(0, 0.30).chest(0.14).head(-0.20)
        .armL(0.30, 0.02, 0.75, -0.8).armR(0.30, 0.02, 0.75, -0.8).legL(0.85, 0.06, 1.35).legR(0.85, 0.06, 1.35);
}

function leaping(): Pose {
    return new Pose().hips(0, -0.02).chest(0.05).head(0.12, 0.25)
        .armL(0.48, -0.02, 0.80, -0.9).armR(0.46, -0.02, 0.85, -0.9).legL(-0.10, 0.05, 0.42, -0.6).legR(0.02, 0.05, 0.62, -0.6);
}

function ready(): Pose { // the keeper on his toes
    return new Pose().hips(0, 0.34).chest(0.18).head(-0.30)
        .armL(0.55, 0.62, 0.95, 0.35).armR(0.55, 0.62, 0.95, 0.35).legL(0.72, 0.30, 0.95).legR(0.72, 0.30, 0.95);
}

function diving(): Pose { // to his own left; the left side is underneath
    return new Pose().hips(0, 0.05, 0.12).chest(-0.05).head(-0.10)
        .armL(2.9, 0.12, 0.05).armR(2.8, 0.05, 0.15).legL(0.30, 0.10, 0.85, -0.5).legR(-0.12, 0.28, 0.20, -0.5);
}

function gathered(): Pose { // ball held to the chest
    return new Pose().hips(0, 0.18).chest(0.16).head(0.15)
        .armL(0.70, 0.10, 1.75, -0.6).armR(0.70, 0.10, 1.75, -0.6).legL(0.30, 0.16, 0.45).legR(0.22, 0.16, 0.40);
}

function slumped(): Pose {
    return new Pose().hips(0, 0.14).chest(0.26).head(0.50)
        .armL(0.10, 0.08, 0.12).armR(0.10, 0.08, 0.12).legL(0.14, 0.12, 0.22).legR(0.08, 0.12, 0.18);
}

function folded(): Pose { // arms crossed, chin up
    return new Pose().hips(0, -0.02).chest(-0.08).head(-0.14)
        .armL(0.62, 0.10, 1.95, -1.15).armR(0.74, 0.10, 1.95, -1.15).legL(0.03, 0.26, 0.03).legR(0.03, 0.26, 0.03);
}

function wings(): Pose {
    return new Pose().hips(0, 0.12).chest(0.10).head(-0.15)
        .armL(0.15, 1.52, 0.08).armR(0.15, 1.52, 0.08).legL(0.30, 0.16, 0.50, 0).legR(-0.05, 0.16, 0.35, -0.1);
}

function pumping(): Pose {
    return new Pose().hips(0, 0.10).chest(0.04).head(-0.18)
        .armL(0.30, 0.45, 1.30).armR(1.95, 0.45, 1.35).legL(0.40, 0.18, 0.55, 0).legR(-0.10, 0.18, 0.30, -0.1);
}

function skyward(): Pose {
    return new Pose().hips(0, -0.04).chest(-0.16).head(-0.42)
        .armL(2.70, 0.30, 0.10).armR(2.70, 0.30, 0.10).legL(0.08, 0.14, 0.10).legR(0.02, 0.14, 0.08);
}

export enum Mood { none = 0, goal = 1, saved = 2, missed = 3 }

export class Cast {
    kicker: Actor = new Actor(1);
    wall: Array<Actor> = [];
    keeper: Actor = new Actor(6);
    spot: Vector;
    time: f32 = 0;
    since: f32 = -100;     // the strike: negative while running up
    held: bool = false;    // the keeper has the ball
    kickedFrom: Vector = Vector.xyz(0, 0, 0);

    private leap: f32 = 0;
    private stand: Pose = standing();
    private rest: Pose = standing();
    private watch: Pose = watching();
    private despair: Pose = handsOnHead();
    private joy: Pose = cheering();
    private joys: Array<Pose> = [cheering(), folded(), wings(), pumping(), skyward()];
    private runs: Array<RunUp> = runUps();
    private runUp: RunUp;
    private bodies: Array<MeshBuffers?> = []; // the kicker in each haircut
    private cover: Pose = covered();
    private brace: Pose = braced();
    private spring: Pose = leaping();
    private alert: Pose = ready();
    private dive: Pose = diving();
    private hug: Pose = gathered();
    private slump: Pose = slumped();
    private mix: Pose = new Pose();

    private side: f32 = -1;        // where the kicker waits: -1 left of the ball
    private from: Vector = Vector.xyz(0, 0, 0);
    private to: Vector = Vector.xyz(0, 0, 0);
    private aimed: f32 = Mathf.PI;
    private clip: Clip;
    private right: bool = true;
    private stride: f32 = 0;
    private before: Pose = new Pose();  // as he stood when the run began
    private faced: f32 = 0;
    private mood: Mood = Mood.none;
    private moodAge: f32 = 0;
    private moodMix: f32 = 0;

    private jumps: StaticArray<f32> = new StaticArray<f32>(kWallMen);
    private leaps: StaticArray<f32> = new StaticArray<f32>(kWallMen);

    // The keeper's plan.
    private react: f32 = 0.2;
    private planned: bool = false;
    private reachX: f32 = 0;
    private reachY: f32 = 1;
    private arrive: f32 = 1;
    private launch: f32 = 0;
    private wayX: f32 = 0;
    private lean: f32 = 0;
    private riseY: f32 = 0;
    private stays: bool = true;
    private hipY: f32 = kHips;
    private hipX: f32 = kKeeperX;
    private slide: f32 = 0;
    private down: bool = false;
    private standUp: f32 = 0;

    constructor(spotX: f32, spotZ: f32) {
        this.spot = Vector.xyz(spotX, 0, spotZ);
        this.runUp = this.runs[0];
        this.clip = strikeClip(Shot.curve, this.runUp.flair);
        for (let i = 0; i < kWallMen; i++) {
            this.wall.push(new Actor(2 + i));
        }
        this.kicker.springy = 24;
        this.dress();
        this.reset(true);
    }

    // Kits: the town's own. Teal with a cream sash, red with a hoop, yellow.
    private dress(): void {
        let skins: StaticArray<u32> = [0xD8996B, 0xB9784E, 0xF0BC93, 0x8B5638, 0xE2A778, 0xEBB288];
        let faces: StaticArray<f32> = [1, 3, 0, 1, 2, 1];
        for (let i = 0; i < 6; i++) {
            let a = i == 0 ? this.kicker : i == 5 ? this.keeper : this.wall[i - 1];
            let p = a.palette;
            p[0] = skins[i];
            p[6] = kHairColors[<i32>kCuts[i]];
            p[10] = kHairLights[<i32>kCuts[i]];
            p[7] = skins[i];
            p[8] = skins[i];
            p[11] = 0;
            a.face = faces[i];
            if (i == 0) {
                kit(p, 0x1E9A95, 0xFBF0D4, 0x2C3560, 0xFBF0D4, 0xF0593A, 0xFFF6DF);
                a.number = 10;
                a.pattern = 1;
            } else if (i == 5) {
                kit(p, 0xF8C02F, 0x2B2F52, 0x2B2F52, 0xF8C02F, 0x1F9E98, 0xFFF6DF);
                p[7] = 0xF6F3EA;
                p[8] = 0xF8C02F;
                a.pattern = 3;
            } else {
                kit(p, 0xE4533A, 0xFFEFD2, i % 2 == 0 ? 0xFFEFD2 : 0xFFEFD2, 0xE4533A, i % 2 == 0 ? 0x2B2F52 : 0xF6F3EA, 0xFFF6DF);
                p[3] = 0x40304A;
                a.pattern = 2;
            }
        }
    }

    build(gfx: Gfx): void {
        for (let i = 1; i < 6; i++) {
            let m = new Mesh();
            buildBody(m, kCuts[i], i == 5);
            gfx.meshes[i + 1] = new MeshBuffers(m);
        }
        this.cut(gfx, kCuts[0]);
    }

    // Gives the kicker a haircut. Each is built the first time it is worn.
    cut(gfx: Gfx, hair: Hair): void {
        let i = <i32>hair;
        while (this.bodies.length <= i) {
            this.bodies.push(null);
        }
        if (this.bodies[i] == null) {
            let m = new Mesh();
            buildBody(m, hair, false);
            this.bodies[i] = new MeshBuffers(m);
        }
        gfx.meshes[1] = this.bodies[i];
        this.kicker.palette[6] = kHairColors[i];
        this.kicker.palette[10] = kHairLights[i];
    }

    // How the kicker comes to the ball from now on.
    style(i: i32): void {
        this.runUp = this.runs[i];
    }

    // Everyone back to his place. The kicker walks there unless `now`.
    reset(now: bool): void {
        this.since = -100;
        this.mood = Mood.none;
        this.moodMix = 0;
        this.planned = false;
        this.held = false;
        this.down = false;
        this.stays = true;
        this.launch = 0;
        this.standUp = 0;
        this.hipX = kKeeperX;
        this.hipY = kHips;
        this.lean = 0;
        this.kicker.plantL = 0;
        this.kicker.plantR = 0;
        this.kicker.lift = 0;
        // Shoulder to shoulder, from outside the near post inwards.
        for (let i = 0; i < kWallMen; i++) {
            let a = this.wall[i];
            a.x = this.spot.x - 0.86 + <f32>i * 0.50;
            a.z = this.spot.z - kWallDistance + (i % 2 == 0 ? <f32>0.03 : -0.03);
            a.facing = Mathf.atan2(this.spot.x - a.x, this.spot.z - a.z);
            a.lift = 0;
            a.settle();
        }
        let start = this.waiting();
        this.kicker.x = start.x;
        this.kicker.z = start.z;
        this.kicker.settle();
        this.keeper.settle();
        this.aimed = Mathf.atan2(-this.spot.x, -this.spot.z);
    }

    private waiting(): Vector {
        // Behind the ball, off to the side of the foot that stays on the ground.
        let r = this.runUp;
        return Vector.xyz(this.spot.x + this.side * r.side - 0.115 * r.back, 0, this.spot.z + r.back);
    }

    // Starts the run-up. The ball goes when `since` reaches 0.
    run(shot: Shot, rightFoot: bool, dx: f32, dz: f32): void {
        this.since = -this.runUp.time;
        this.right = rightFoot;
        this.side = rightFoot ? -1 : 1;
        this.clip = strikeClip(shot, this.runUp.flair);
        // A hard shot takes him off the ground, and so do some habits.
        this.leap = Mathf.max(shot == Shot.power ? <f32>0.15 : 0, this.runUp.flair.leap * (shot == Shot.chip ? <f32>0.4 : 1));
        this.aimed = Mathf.atan2(dx, dz);
        this.from = Vector.xyz(this.kicker.x, 0, this.kicker.z);
        this.stride = 0;
        this.before.copy(this.kicker.pose);
        this.faced = this.kicker.facing;
        // Try the touch on the spot to learn where the feet will be, then
        // place the run's end so that the boot meets the ball.
        let k = this.kicker;
        let facing = k.facing;
        k.plantL = 0;
        k.plantR = 0;
        k.facing = this.aimed;
        k.x = 0;
        k.z = 0;
        this.clip.sample(0, k.pose);
        if (!rightFoot) {
            k.pose.mirror();
        }
        k.solve(0);
        let boot = k.joints[rightFoot ? Bone.footR : Bone.footL].transformPoint(0, -0.03, 0.12);
        let foot = k.joint(rightFoot ? Bone.footL : Bone.footR);
        this.to = Vector.xyz(this.spot.x - dx * (kBallRadius + 0.02) - boot.x, 0, this.spot.z - dz * (kBallRadius + 0.02) - boot.z);
        let plant = Vector.xyz(this.to.x + foot.x, 0, this.to.z + foot.z);
        k.plantLAt = plant;
        k.plantRAt = plant;
        k.facing = facing;
        k.x = this.from.x;
        k.z = this.from.z;
        k.pose.copy(this.before);
        k.solve(0);
    }

    // The ball has just been hit.
    struck(ball: Ball): void {
        this.kickedFrom = ball.pos;
        let chip = ball.vel.length() < 20;
        this.react = 0.19 + <f32>Math.random() * 0.10 + (chip ? <f32>0.06 : 0);
        for (let i = 0; i < kWallMen; i++) {
            this.jumps[i] = <f32>Math.random() * 0.06 + 0.02;
            this.leaps[i] = 0.36 + <f32>Math.random() * 0.10;
        }
    }

    feel(mood: Mood): void {
        this.mood = mood;
        this.moodAge = 0;
    }

    advance(dt: f32, rightFoot: bool, ball: Ball, power: f32): void {
        this.time += dt;
        if (this.since > -50) {
            this.since += dt;
        }
        this.moodAge += dt;
        if (this.mood != Mood.none) {
            this.moodMix = Mathf.min(1, this.moodMix + dt * 3.2);
        }
        this.moveKicker(dt, rightFoot, power);
        this.moveWall(dt);
        this.moveKeeper(dt, ball);
    }

    // ---- Kicker ----

    private moveKicker(dt: f32, rightFoot: bool, power: f32): void {
        let k = this.kicker;
        let pose = k.pose;
        if (this.since < -50) {
            // Waiting; he walks over when the foot is switched.
            this.side = rightFoot ? -1 : 1;
            let goal = this.waiting();
            let dx = goal.x - k.x;
            let dz = goal.z - k.z;
            let gap = Mathf.sqrt(dx * dx + dz * dz);
            let go = Mathf.min(gap, dt * 3.6 * clampf(gap * 3, 0.15, 1));
            if (gap > 0.001) {
                k.x += dx / gap * go;
                k.z += dz / gap * go;
            }
            let moving = clampf(gap * 4, 0, 1);
            let look = Mathf.atan2(this.spot.x - k.x, this.spot.z - k.z);
            k.facing = turnTo(k.facing, look, dt * 9);
            this.mix.copy(this.runUp.stand);
            if (this.side > 0) {
                this.mix.mirror();
            }
            // From one way of standing to another without a jump.
            this.rest.blend(this.mix, Mathf.min(1, dt * 7));
            pose.copy(this.rest);
            let spring = this.runUp.bounce * (0.5 - 0.5 * Mathf.cos(this.time * 9));
            pose.v[P.legL] += spring * 0.26;
            pose.v[P.legR] += spring * 0.26;
            pose.v[P.kneeL] += spring * 0.44;
            pose.v[P.kneeR] += spring * 0.44;
            let breath = Mathf.sin(this.time * 2.1);
            pose.v[P.chestPitch] += breath * 0.018 + power * 0.12;
            pose.v[P.armLOut] += breath * 0.02;
            pose.v[P.armROut] += breath * 0.02;
            pose.v[P.headPitch] += 0.14;
            // The harder the pull, the deeper he sinks onto his toes.
            pose.v[P.legL] += power * 0.30;
            pose.v[P.kneeL] += power * 0.42;
            pose.v[P.legR] += -power * 0.16;
            pose.v[P.kneeR] += power * 0.34;
            pose.v[P.armL] += -power * 0.35;
            pose.v[P.armR] += power * 0.45;
            pose.v[P.elbowL] += power * 0.6;
            pose.v[P.elbowR] += power * 0.6;
            if (moving > 0.02) {
                this.stride += go * 5.2;
                this.running(this.stride, 0.55, 1);
                pose.blend(this.mix, moving);
            }
        } else {
            let t = this.since;
            let r = this.runUp;
            let gone = t + r.time;
            let s = r.way.at(t);
            let way = this.to - this.from;
            let length = Mathf.max(way.length(), 0.01);
            // He arrives with this speed and rolls on through the ball with it.
            let speed = r.way.slope(t) * length;
            let past: f32 = t > 0 ? speed * 0.22 * (1 - Mathf.exp(-t / 0.22)) : 0;
            // The way may bow out or zigzag; both die away before the ball.
            let left = 1 - s;
            let across = Vector.xyz(-way.z, 0, way.x) * (-this.side / length);
            let bow = r.arc * 6.75 * s * left * left;
            let swing = s * 4 * Mathf.PI;
            let dart = r.zig * Mathf.sin(swing) * left * Mathf.min(1, left * 2.5) * ease(s * 4);
            let at = this.from + way * (s + past / length) + across * (bow + dart);
            k.x = at.x;
            k.z = at.z;
            let ahead = way + across * (r.arc * 6.75 * left * (1 - 3 * s));
            let heading = Mathf.atan2(ahead.x, ahead.z);
            let run = this.faced + wrap(heading - this.faced) * ease((gone - r.hold) / 0.40);
            k.facing = run + wrap(this.aimed - run) * ease((t + 0.70) / 0.62);
            this.clip.sample(t, pose);
            if (!this.right) {
                pose.mirror();
            }
            let fromRun = 1 - ease((t + 0.60) / 0.46);
            let hop = r.hop(t);
            if (fromRun > 0) {
                // Steps are counted back from the plant, so the last one fits.
                let phase = (this.right ? <f32>0.5 : 1.5) * Mathf.PI - r.steps.at(t) * Mathf.PI;
                let beat = Mathf.abs(r.steps.slope(t));
                let reach = clampf((speed + 0.25) / (beat * 0.78 + 0.25), 0.30, 1.15);
                this.running(phase, clampf(speed / 3, 0, 1) * ease(gone / 0.45), reach);
                // Up in the air: a knee high, arms wide.
                this.mix.v[P.armLOut] += hop * 0.45;
                this.mix.v[P.armROut] += hop * 0.45;
                this.mix.v[P.chestPitch] -= hop * 0.10;
                // He leans into a bend and into each dart.
                this.mix.v[P.roll] += this.side * (r.arc * 0.42 * Mathf.sin(s * Mathf.PI) + r.zig * 1.1 * Mathf.cos(swing) * left * ease(s * 4));
                pose.blend(this.mix, fromRun);
            }
            pose.blend(this.before, 1 - ease((gone - r.hold) / 0.34));
            if (r.hold > 0) {
                // A deep breath: the chest fills, the shoulders rise and drop.
                let b = Mathf.sin(clampf(gone / (r.hold + 0.15), 0, 1) * Mathf.PI);
                pose.v[P.chestPitch] -= b * b * 0.16;
                pose.v[P.headPitch] -= b * b * 0.10;
                pose.v[P.armLOut] += b * b * 0.16;
                pose.v[P.armROut] += b * b * 0.16;
            }
            let planted = ease((t + 0.24) / 0.18) * (1 - ease((t - 0.10) / 0.34));
            k.plantL = this.right ? planted : 0;
            k.plantR = this.right ? 0 : planted;
            let jump = Mathf.sin(clampf((t - 0.10) / 0.42, 0, 1) * Mathf.PI);
            k.lift = hop * 0.19 + this.leap * jump * jump;
        }
        if (this.moodMix > 0) {
            let w = smooth01(this.moodMix);
            if (this.mood == Mood.goal) {
                this.celebrate(k, pose, w);
            } else {
                pose.blend(this.despair, w);
            }
        }
        k.blink = blinkAt(this.time, 0.3);
        k.solve(dt);
    }

    // Each run-up has its own way to enjoy a goal.
    private celebrate(k: Actor, pose: Pose, w: f32): void {
        let kind = this.runUp.cheer;
        let t = this.moodAge;
        pose.blend(this.joys[<i32>kind], w);
        let beat = Mathf.sin(t * 6);
        k.lift = kind == Cheer.jump ? Mathf.abs(beat) * 0.30 * w : kind == Cheer.pump ? Mathf.abs(beat) * 0.10 * w : 0;
        if (kind == Cheer.jump) {
            pose.v[P.armL] += Mathf.sin(t * 12) * 0.16 * w;
            pose.v[P.armR] -= Mathf.sin(t * 12) * 0.16 * w;
        } else if (kind == Cheer.pump) {
            pose.v[P.armR] += Mathf.sin(t * 12) * 0.40 * w;
            pose.v[P.elbowR] -= Mathf.sin(t * 12) * 0.30 * w;
        } else if (kind == Cheer.plane) {
            pose.v[P.roll] += Mathf.sin(t * 4.2) * 0.24 * w;
        }
        if (kind != Cheer.jump) {
            // Round to face the camera.
            let round = this.side * -0.25;
            k.facing += wrap(round - k.facing) * ease(t / 0.75);
        }
    }

    // A running figure into `mix`; at half a turn the left leg is in front.
    // `reach` is the length of his steps, 1 for a full stride.
    private running(phase: f32, effort: f32, reach: f32): void {
        let s = Mathf.sin(phase);
        let c = Mathf.cos(phase);
        let e = 0.35 + 0.65 * effort;
        this.mix.hips(0, 0.05 + 0.13 * e, -0.10 * s * e).set(P.roll, 0).chest(0.05 + 0.07 * e, 0.26 * s * e).head(0.08)
            .armL((-0.15 - 0.85 * s) * e, 0.20, 0.35 + 1.15 * e).armR((-0.15 + 0.85 * s) * e, 0.20, 0.35 + 1.15 * e)
            .legL((0.22 + 0.74 * s * reach) * e, 0.03, (0.26 + 1.30 * lobe(c)) * e + 0.02, (0.10 - 0.45 * lobe(-s) * reach) * e)
            .legR((0.22 - 0.74 * s * reach) * e, 0.03, (0.26 + 1.30 * lobe(-c)) * e + 0.02, (0.10 - 0.45 * lobe(s) * reach) * e);
        this.mix.v[P.x] = 0;
        this.mix.v[P.z] = 0;
        this.mix.v[P.chestRoll] = 0;
        this.mix.v[P.headRoll] = 0;
        this.mix.v[P.headYaw] = 0;
    }

    // ---- Wall ----

    private moveWall(dt: f32): void {
        for (let i = 0; i < kWallMen; i++) {
            let a = this.wall[i];
            let pose = a.pose;
            pose.copy(this.cover);
            let own = this.time * 1.9 + <f32>i * 1.7;
            pose.v[P.chestPitch] += Mathf.sin(own) * 0.016;
            pose.v[P.headYaw] += Mathf.sin(own * 0.37) * 0.16;
            pose.v[P.roll] += Mathf.sin(own * 0.5) * 0.02;
            a.lift = 0;
            if (this.since > -50) {
                // On their toes as he runs in, then down and up.
                let tense = smooth01((this.since + 1.1) / 0.5);
                pose.blend(this.brace, tense * 0.22);
                let t = this.since - this.jumps[i];
                let rise = this.leaps[i];
                let air = 2 * Mathf.sqrt(2 * rise / kGravity);
                let off: f32 = 0.13;
                if (t > 0 && t < off) {
                    pose.blend(this.brace, 0.75 * smooth01(t / off));
                } else if (t >= off && t < off + air) {
                    let f = t - off;
                    a.lift = Mathf.sqrt(2 * rise * kGravity) * f - 0.5 * kGravity * f * f;
                    pose.blend(this.brace, 0.75);
                    pose.blend(this.spring, smooth01(f / 0.12));
                } else if (t >= off + air) {
                    let f = t - off - air;
                    pose.blend(this.brace, 0.62 * Mathf.exp(-f * 7));
                }
            }
            if (this.moodMix > 0) {
                let w = smooth01(clampf(this.moodMix * 1.5 - <f32>i * 0.12, 0, 1));
                if (this.mood == Mood.goal) {
                    pose.blend(i == 1 ? this.despair : this.slump, w);
                    // They look round at the goal.
                    pose.v[P.headYaw] += (i % 2 == 0 ? <f32>1.0 : -0.7) * w;
                } else if (i % 2 == 1) {
                    pose.blend(this.joy, w);
                    a.lift = Mathf.max(a.lift, Mathf.abs(Mathf.sin(this.moodAge * 5.5 + <f32>i)) * 0.16 * w);
                } else {
                    pose.blend(this.stand, w);
                }
            }
            a.blink = blinkAt(this.time, 1.3 + <f32>i * 0.71);
            a.solve(dt);
        }
    }

    // ---- Keeper ----

    // Reads the flight once, a moment after the strike, with a human error.
    private plan(ball: Ball): void {
        this.planned = true;
        let probe = new Ball();
        probe.pos = ball.pos;
        probe.vel = ball.vel;
        probe.spin = ball.spin * 0.84;
        let t: f32 = 0;
        while (probe.pos.z > kKeeperZ && t < 2.5 && probe.vel.z < -1) {
            probe.fly(kStep * 2);
            probe.ground();
            t += kStep * 2;
        }
        let slip = 0.26;
        let x = probe.pos.x + <f32>((Math.random() - 0.5) * 2 * slip);
        let y = clampf(probe.pos.y + <f32>((Math.random() - 0.5) * slip), 0.12, 2.5);
        let wide = Mathf.abs(probe.pos.x) > kGoalHalf + 0.6 || probe.pos.y > kGoalHeight + 0.55 || t >= 2.5;
        this.arrive = this.since + t;
        this.reachX = x;
        this.reachY = y;
        let dx = x - kKeeperX;
        this.launch = this.since + 0.02;
        this.stays = Mathf.abs(dx) < 0.55 || wide;
        if (wide) {
            this.reachY = -1; // lets it go
            return;
        }
        if (this.stays) {
            this.wayX = clampf(dx, -0.5, 0.5);
            return;
        }
        // Flat for a low ball, steep for a high one, and only so far.
        let side: f32 = dx > 0 ? 1 : -1;
        let high = clampf((y - 0.2) / 2.0, 0, 1);
        let lean = 1.50 - 0.72 * high;
        let body: f32 = 0.90;
        let hip = clampf(y - Mathf.cos(lean) * body, 0.26, 1.30);
        this.lean = lean * side;
        this.wayX = side * clampf(Mathf.abs(dx) - Mathf.sin(lean) * body, 0.12, 1.75);
        let air = clampf(this.arrive - this.launch - 0.10, 0.22, 0.56);
        this.launch = Mathf.max(this.launch, this.arrive - air - 0.10);
        this.riseY = (hip - 0.66 + 0.5 * kGravity * air * air) / air;
        this.slide = this.wayX / air;
        this.hipY = 0.66;
        this.hipX = kKeeperX;
    }

    private moveKeeper(dt: f32, ball: Ball): void {
        let a = this.keeper;
        let pose = a.pose;
        a.z = kKeeperZ;
        a.facing = 0.0;
        a.tilt = 0;
        a.reach = 0;
        a.grounded = true;
        a.lift = 0;
        pose.copy(this.alert);
        let sway = this.since > -50 ? <f32>0.6 : 1;
        let bob = Mathf.sin(this.time * 5.2);
        pose.v[P.kneeL] += bob * 0.07;
        pose.v[P.kneeR] += bob * 0.07;
        pose.v[P.armL] += bob * 0.06;
        pose.v[P.armR] += bob * 0.06;
        if (this.since < -50) {
            this.hipX = kKeeperX + Mathf.sin(this.time * 0.9) * 0.16 * sway;
        } else if (this.since < 0) {
            this.hipX += (kKeeperX - this.hipX) * Mathf.min(1, dt * 5);
        }
        if (this.since > this.react && !this.planned) {
            this.plan(ball);
        }
        if (!this.planned || this.reachY < 0) {
            if (this.planned) {
                pose.v[P.headYaw] = clampf((ball.pos.x - this.hipX) * 0.5, -0.9, 0.9);
                pose.blend(this.stand, 0.35);
            }
            a.x = this.hipX;
        } else if (this.stays) {
            // Shuffles behind the ball and takes it in both hands.
            let t = clampf((this.since - this.launch) / Mathf.max(this.arrive - this.launch, 0.15), 0, 1);
            a.x = kKeeperX + this.wayX * smooth01(t * 1.2);
            this.hipX = a.x;
            let low = clampf((0.85 - this.reachY) / 0.7, 0, 1);
            pose.v[P.legL] += low * 0.75;
            pose.v[P.legR] += low * 0.75;
            pose.v[P.kneeL] += low * 1.15;
            pose.v[P.kneeR] += low * 1.15;
            pose.v[P.pitch] += low * 0.25;
            if (this.reachY > 1.75) {
                a.lift = 0.45 * Mathf.max(0, Mathf.sin(clampf((this.since - this.arrive + 0.26) / 0.52, 0, 1) * Mathf.PI)) * clampf((this.reachY - 1.75) * 2, 0, 1);
            }
            if (this.held) {
                pose.blend(this.hug, 0.85);
                a.reach = 1;
                let chest = Vector.xyz(a.x, 1.12, a.z + 0.30);
                a.reachAt = Vector.lerp(a.reachAt, chest, Mathf.min(1, dt * 9));
                a.reachGap = 0.115;
            } else if (this.since < this.arrive + 0.35) {
                let near = this.follow(ball);
                a.reach = smooth01(t * 1.6);
                a.reachAt = Vector.xyz(near.x, near.y, a.z + 0.36);
                a.reachGap = 0.10;
            }
        } else {
            this.fly(dt, ball);
        }
        if (this.moodMix > 0 && !this.held) {
            let w = smooth01(this.moodMix);
            if (this.stays || this.reachY < 0) {
                pose.blend(this.mood == Mood.goal ? this.slump : this.mood == Mood.saved ? this.joy : this.stand, w);
                a.reach = 0;
            }
        }
        a.blink = blinkAt(this.time, 2.2);
        a.solve(dt);
        if (this.held) {
            // The ball sits between the palms.
            let mid = (a.palm(0) + a.palm(1)) * 0.5;
            ball.pos = Vector.xyz(mid.x, mid.y, mid.z + 0.05);
            ball.vel = Vector.xyz(0, 0, 0);
            ball.spin = Vector.xyz(0, 0, 0);
        }
    }

    // Where the hands go: the read of the flight at first, the ball itself
    // once it is close.
    private follow(ball: Ball): Vector {
        let close = clampf(1 - (ball.pos.z - kKeeperZ) / 6, 0, 1) * 0.72;
        let y = Mathf.max(ball.pos.y, 0.12);
        return Vector.xyz(this.reachX + (ball.pos.x - this.reachX) * close, this.reachY + (y - this.reachY) * close, 0);
    }

    private fly(dt: f32, ball: Ball): void {
        let a = this.keeper;
        let pose = a.pose;
        let side: f32 = this.lean > 0 ? 1 : -1;
        let t = this.since - this.launch;
        let wind: f32 = 0.10; // a step and a crouch before he goes
        this.mix.copy(this.dive);
        if (side < 0) {
            this.mix.mirror();
        }
        if (t < wind) {
            let u = clampf(t / wind, 0, 1);
            a.x = this.hipX;
            pose.v[P.kneeL] += 0.35 * u;
            pose.v[P.kneeR] += 0.35 * u;
            pose.v[P.legL] += 0.22 * u;
            pose.v[P.legR] += 0.22 * u;
            pose.v[P.roll] = side * 0.30 * u;
            return;
        }
        let f = t - wind;
        if (!this.down) {
            this.hipX += this.slide * dt;
            this.riseY -= kGravity * dt;
            this.hipY += this.riseY * dt;
            if (this.hipY < 0.21 && this.riseY < 0) {
                this.down = true;
                this.hipY = 0.21;
            }
        } else {
            this.slide *= Mathf.exp(-6 * dt);
            this.hipX += this.slide * dt;
            this.hipY += (0.18 - this.hipY) * Mathf.min(1, dt * 12);
        }
        let over = smooth01(f / 0.24);
        pose.blend(this.mix, over);
        a.grounded = false;
        a.x = this.hipX;
        pose.v[P.y] = 0;
        a.lift = this.hipY - kHips;
        // He lands flat on his side.
        let flat = this.down ? <f32>1.52 : Mathf.abs(this.lean);
        let now = Mathf.abs(this.lean) + (flat - Mathf.abs(this.lean)) * smooth01(this.down ? (f - 0.3) * 4 : 0);
        a.tilt = side * (0.30 + (now - 0.30) * over);
        let near = this.follow(ball);
        if (this.since < this.arrive + 0.12) {
            a.reach = smooth01(f / 0.20);
            a.reachAt = Vector.xyz(near.x, near.y, a.z + 0.06);
            a.reachGap = 0.09;
        }
        if (this.down) {
            pose.v[P.headPitch] += 0.1;
            pose.v[P.kneeL] += 0.25;
        }
    }

    // ---- Contacts ----

    // The ball against everybody. Bits: 4 the wall, 8 the keeper.
    touch(ball: Ball): i32 {
        let hits = 0;
        for (let i = 0; i < kWallMen; i++) {
            if (this.wall[i].collide(ball, 0.05, 0.42) != 0) {
                hits |= 4;
            }
        }
        if (this.held || ball.pos.z > 3 || ball.pos.z < -0.6) {
            return hits;
        }
        let speed = ball.vel.length();
        let hit = this.keeper.collide(ball, 0.115, 0.34);
        if (hit != 0) {
            hits |= 8;
            if (hit == 2) {
                // A ball at the body sticks; at full stretch it is pushed away.
                if (this.stays && speed < 31) {
                    this.held = true;
                } else {
                    let out: f32 = ball.pos.x > this.hipX ? 1 : -1;
                    ball.vel = Vector.xyz(ball.vel.x * 0.5 + out * 2.4, Mathf.max(ball.vel.y, 0) * 0.6 + 1.0, Mathf.max(ball.vel.z, 1.4));
                }
            }
        }
        return hits;
    }

    write(gfx: Gfx): void {
        this.kicker.write(gfx.actors);
        for (let i = 0; i < kWallMen; i++) {
            this.wall[i].write(gfx.actors);
        }
        this.keeper.write(gfx.actors);
    }
}

function kit(p: StaticArray<u32>, shirt: u32, trim: u32, shorts: u32, sock: u32, boot: u32, number: u32): void {
    p[1] = shirt;
    p[2] = trim;
    p[3] = shorts;
    p[4] = sock;
    p[5] = boot;
    p[9] = number;
}

function wrap(a: f32): f32 {
    return a - Mathf.floor(a / (2 * Mathf.PI) + 0.5) * 2 * Mathf.PI;
}

function turnTo(from: f32, to: f32, most: f32): f32 {
    return from + clampf(wrap(to - from), -most, most);
}

function blinkAt(time: f32, offset: f32): f32 {
    let t = (time + offset) / 3.1;
    return t - Mathf.floor(t) < 0.04 ? 1 : 0;
}
