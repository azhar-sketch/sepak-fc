// The players and what they do over time: run-up, plant and strike, the
// jumping wall, the diving keeper. main.as owns the clock and the ball.
import { Vector } from "rive/vector";
import { Actor } from "./actor";
import { Bone, buildBody, kHips } from "./body";
import { Gfx, MeshBuffers } from "./gfx";
import { Clip, Follow, Spring, ease } from "./clip";
import { running, wrap } from "./gait";
import { Hair, kHairColors, kHairLights } from "./hair";
import { Player, kStars, playerOf } from "./roster";
import { Look, Sleeve, Socks, Wrap, kKeeperKit, kKits, kRivals } from "./kit";
import { Mesh } from "./mesh";
import { Ball, Shot, clampf, kBallRadius, kGoalHalf, kGoalHeight, kStep, kWallDistance, smooth01 } from "./physics";
import { Beat, Party, parties } from "./party";
import { P, Pose } from "./pose";
import { Flair, RunUp, runUps, snapShot } from "./runup";

const kWallMen: i32 = 4;
// The kicker's first cut, the wall's from the left, the keeper's.
// How the wall and the keeper like it.
const kLooks: Array<Look> = [
    new Look(Sleeve.short, Wrap.left, Socks.medium), new Look(Sleeve.long), new Look(Sleeve.inner, Wrap.none, Socks.full),
    new Look(Sleeve.short, Wrap.none, Socks.short), new Look(Sleeve.long),
];
const kOwnSkin: u32 = 0xD8996B;
const kCuts: StaticArray<Hair> = [Hair.fade, Hair.afro, Hair.curtains, Hair.hawk, Hair.locs, Hair.tail];
const kGravity: f32 = 9.81;
const kKeeperX: f32 = 0.42;
const kKeeperZ: f32 = 0.42;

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
    return new Pose().hips(0, 0.03, 0.10).chest(0.06, -0.08).head(0.0, -0.03)
        .armL(-0.08, 0.17, 0.30, -0.10).armR(0.10, 0.15, 0.42, -0.25).legL(0.20, 0.13, 0.30, 0.06).legR(-0.07, 0.09, 0.10);
}

function watching(): Pose {
    return new Pose().hips(0, 0.10).chest(0.08).head(-0.12)
        .armL(0.18, 0.24, 0.80, -0.25).armR(-0.04, 0.28, 0.52, -0.1).legL(0.24, 0.14, 0.42, 0).legR(-0.08, 0.13, 0.22, 0.0);
}

function modelling(): Pose { // arms clear of the shirt
    return new Pose().hips(0, 0.03, 0.04).chest(0.04).head(0.0)
        .armL(0.06, 0.30, 0.34, -0.05).armR(0.10, 0.30, 0.38, -0.05).legL(0.12, 0.12, 0.16, 0.04).legR(-0.04, 0.12, 0.08);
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
        .armL(0.16, 0.06, 0.22, -0.2).armR(0.06, 0.09, 0.14, -0.1).legL(0.20, 0.12, 0.34).legR(0.02, 0.10, 0.12);
}

export enum Mood { none = 0, goal = 1, saved = 2, missed = 3 }

export class Cast {
    me: Actor = new Actor(1);
    kicker: Actor;         // who shoots: me, but for an attacker who got past
    wall: Array<Actor> = [];
    keeper: Actor = new Actor(6);
    spot: Vector;
    time: f32 = 0;
    since: f32 = -100;     // the strike: negative while running up
    held: bool = false;    // the keeper has the ball
    open: bool = false;    // open play: duel.as moves everyone until a shot
    men: i32 = kWallMen;   // how many of the wall are in play
    kickedFrom: Vector = Vector.xyz(0, 0, 0);

    private leap: f32 = 0;
    private stand: Pose = standing();
    private rest: Pose = standing();
    private watch: Pose = watching();
    private shown: Pose = modelling();
    private despair: Pose = handsOnHead();
    private joy: Pose = cheering();
    private runs: Array<RunUp> = runUps();
    private runUp: RunUp;
    private rush: RunUp;        // the one now on
    private quick: RunUp = snapShot();
    private stood: Vector = Vector.xyz(0, 0, 0); // where he was when he was glad
    private stance: Pose = new Pose();
    look: Look = new Look();  // what the kicker wears, on top of his kit
    private own: Look = new Look();
    private homes: Array<Actor> = [];              // the looks of the six while others stand in
    private homeMeshes: Array<MeshBuffers?> = [];
    self: Player? = null;     // the man of a career, who takes the place of one of them
    star: i32 = 6;            // which of the club's eleven he is
    kit: i32 = 0;             // of kKits
    hair: Hair = kCuts[0];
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
    mood: Mood = Mood.none;
    private moodAge: f32 = 0;
    private moodMix: f32 = 0;

    // The celebration.
    parties: Array<Party> = parties();
    party: Party;
    chosen: i32 = -1;              // -1 for a surprise each time
    partyAge: f32 = -1;            // seconds into it, below 0 before it starts
    scrape: f32 = 0;               // how hard he slides over the grass
    private lastParty: i32 = -1;
    private chase: Follow = new Follow();
    private turning: Spring = new Spring();
    private act: Pose = new Pose();
    private last: Pose = new Pose(); // the pose one frame ago
    private heading: f32 = 0;
    private steps: f32 = 0;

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
        this.kicker = this.me;
        this.spot = Vector.xyz(spotX, 0, spotZ);
        this.party = this.parties[0];
        this.runUp = this.runs[0];
        this.rush = this.runUp;
        this.clip = strikeClip(Shot.curve, this.runUp.flair);
        for (let i = 0; i < kWallMen; i++) {
            this.wall.push(new Actor(2 + i));
            this.wall[i].springy = 34;
        }
        this.kicker.springy = 24;
        this.dress();
        this.reset(true);
    }

    private dress(): void {
        let skins: StaticArray<u32> = [kOwnSkin, 0xB9784E, 0xF0BC93, 0x8B5638, 0xE2A778, 0xEBB288];
        let faces: StaticArray<f32> = [1, 3, 0, 1, 2, 1];
        for (let i = 0; i < 6; i++) {
            let a = i == 0 ? this.kicker : i == 5 ? this.keeper : this.wall[i - 1];
            let p = a.palette;
            p[0] = skins[i];
            p[6] = kHairColors[<i32>kCuts[i]];
            p[10] = kHairLights[<i32>kCuts[i]];
            p[7] = skins[i];
            p[8] = skins[i];
            a.face = faces[i];
            if (i == 0) {
                a.number = 10;
            } else if (i == 5) {
                kKeeperKit.dress(p);
                p[7] = 0xF6F3EA;
                a.pattern = <f32>kKeeperKit.pattern;
            }
        }
        this.wear(0);
    }

    // Puts the kicker in one of kKits, and the others in what differs from it.
    wear(kit: i32): void {
        this.kit = kit;
        let mine = kKits[kit];
        mine.dress(this.me.palette);
        this.me.pattern = <f32>mine.pattern;
        this.star = kStars[kit];
        this.become();
        let theirs = kRivals[mine.red ? 1 : 0];
        for (let i = 0; i < kWallMen; i++) {
            let a = this.wall[i];
            theirs.dress(a.palette);
            a.palette[5] = i % 2 == 0 ? theirs.boot : 0x2B2F52;
            a.pattern = <f32>theirs.pattern;
        }
    }

    build(gfx: Gfx): void {
        for (let i = 1; i < 6; i++) {
            let m = new Mesh();
            buildBody(m, kCuts[i], i == 5, kLooks[i - 1]);
            gfx.meshes[i + 1] = new MeshBuffers(m);
        }
        this.cut(gfx, kCuts[0]);
    }

    // Men of a match take the places of the six, by their slots; home() ends it.
    guests(gfx: Gfx, slots: Array<i32>, men: Array<Actor>): void {
        if (this.homes.length == 0) {
            for (let i = 0; i < 6; i++) {
                let a = new Actor(1 + i);
                a.like(this.slotted(1 + i));
                this.homes.push(a);
                this.homeMeshes.push(gfx.meshes[1 + i]);
            }
        }
        for (let i = 0; i < slots.length; i++) {
            this.slotted(slots[i]).like(men[i]);
            gfx.meshes[slots[i]] = gfx.crew[men[i].slot];
        }
    }

    home(gfx: Gfx): void {
        for (let i = 0; i < this.homes.length; i++) {
            this.slotted(1 + i).like(this.homes[i]);
            gfx.meshes[1 + i] = this.homeMeshes[i];
        }
        this.homes = [];
        this.homeMeshes = [];
    }

    private slotted(slot: i32): Actor {
        return slot == this.me.slot ? this.me : slot == this.keeper.slot ? this.keeper : this.wall[slot - 2];
    }

    // Who wears it: one of the club's players, or your own man.
    get player(): Player? { return this.self ?? playerOf(this.kit, this.star); }

    // Puts a man of your own, or nobody, among a club's eleven.
    turn(gfx: Gfx, self: Player?, kit: i32, star: i32): void {
        this.self = self;
        this.wear(kit);
        if (self != null) {
            this.star = star;
        }
        this.shape(gfx);
    }

    // The next of the club's ten outfield players, or the one before.
    swap(by: i32): void {
        this.star = (this.star - 1 + by + 10) % 10 + 1;
        this.become();
    }

    private become(): void {
        let me = this.me;
        let p = this.player;
        let own = this.own;
        if (p != null) {
            p.paint(me);
        } else {
            let c = me.palette;
            c[0] = kOwnSkin;
            c[6] = kHairColors[<i32>this.hair];
            c[7] = kOwnSkin;
            c[8] = kOwnSkin;
            c[10] = kHairLights[<i32>this.hair];
            me.face = 1;
            me.number = 10;
            me.size = 1;
        }
        let from = p != null ? p.look : own;
        this.look.sleeve = from.sleeve;
        this.look.wrap = from.wrap;
        this.look.socks = from.socks;
    }

    // Your own man keeps what he is given in the locker.
    keep(): void {
        if (this.player == null) {
            this.own = new Look(this.look.sleeve, this.look.wrap, this.look.socks);
        }
    }

    // Gives the kicker a haircut.
    cut(gfx: Gfx, hair: Hair): void {
        this.hair = hair;
        this.me.palette[6] = kHairColors[<i32>hair];
        this.me.palette[10] = kHairLights[<i32>hair];
        this.shape(gfx);
    }

    // Builds the kicker anew, after a change of hair, sleeves, tape or socks.
    shape(gfx: Gfx): void {
        let m = new Mesh();
        let p = this.player;
        if (p != null) {
            buildBody(m, p.cut, false, this.look, p.shape);
        } else {
            buildBody(m, this.hair, false, this.look);
        }
        gfx.meshes[1] = new MeshBuffers(m);
    }

    // He stands and shows what he has on. Nothing else moves.
    model(dt: f32, facing: f32): void {
        this.time += dt;
        let k = this.me;
        k.pose.copy(this.shown);
        let b = Mathf.sin(this.time * 2.1);
        k.pose.v[P.chestPitch] += b * 0.018;
        k.pose.v[P.armLOut] += b * 0.02;
        k.pose.v[P.armROut] += b * 0.02;
        k.pose.v[P.headYaw] = Mathf.sin(this.time * 0.7) * 0.12;
        k.facing = facing;
        k.lift = 0;
        k.plantL = 0;
        k.plantR = 0;
        k.blink = blinkAt(this.time, 0);
        k.solve(dt);
    }

    // How the kicker comes to the ball from now on.
    style(i: i32): void {
        this.runUp = this.runs[i];
    }

    // Everyone back to his place. The kicker walks there unless `now`.
    reset(now: bool): void {
        this.kicker = this.me;
        this.since = -100;
        this.mood = Mood.none;
        this.moodMix = 0;
        this.partyAge = -1;
        this.scrape = 0;
        this.kicker.air = 0;
        this.kicker.springy = 24;
        this.kicker.face = Mathf.floor(this.kicker.face);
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
        if (this.open) {
            this.keeper.settle();
            return;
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
        this.rush = this.runUp;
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

    // A shot in open play by `who`, from where the ball is, in a stride or two.
    snap(who: Actor, at: Vector, shot: Shot, rightFoot: bool, dx: f32, dz: f32): void {
        this.kicker = who;
        this.spot = Vector.xyz(at.x, 0, at.z);
        let own = this.runUp;
        this.runUp = this.quick;
        who.springy = 24;
        this.run(shot, rightFoot, dx, dz);
        this.runUp = own;
        this.rush = this.quick;
    }

    get partying(): bool {
        return this.partyAge >= 0;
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
        this.stood = Vector.xyz(this.kicker.x, 0, this.kicker.z);
        this.stance.copy(this.kicker.pose);
        if (this.open && this.since < -50) {
            this.last.copy(this.kicker.pose);
        }
        if (mood == Mood.goal) {
            let i = this.chosen;
            if (i < 0) {
                // Not the same surprise twice in a row.
                let n = this.parties.length;
                i = <i32>((Math.random() + <f64>this.time * 7.3) % 1 * <f64>n) % n;
                i = i == this.lastParty ? (i + 1) % n : i;
            }
            this.lastParty = i;
            this.party = this.parties[i];
        }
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
        if (!this.open) {
            this.moveWall(dt);
        }
        this.moveKeeper(dt, ball);
    }

    // ---- Kicker ----

    private moveKicker(dt: f32, rightFoot: bool, power: f32): void {
        let k = this.kicker;
        let pose = k.pose;
        if (this.since < -50 && this.open) {
            if (this.mood != Mood.goal) {
                return;
            }
            k.x = this.stood.x;
            k.z = this.stood.z;
            k.lift = 0;
            pose.copy(this.stance);
        } else if (this.since < -50) {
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
                running(this.mix, this.stride, 0.55, 1);
                pose.blend(this.mix, moving);
            }
        } else {
            let t = this.since;
            let r = this.rush;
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
            let fromRun = 1 - ease((t + 0.67) / 0.53);
            let hop = r.hop(t);
            if (fromRun > 0) {
                // Steps are counted back from the plant, so the last one fits.
                let phase = (this.right ? <f32>0.5 : 1.5) * Mathf.PI - r.steps.at(t) * Mathf.PI;
                let beat = Mathf.abs(r.steps.slope(t));
                let reach = clampf((speed + 0.25) / (beat * 0.78 + 0.25), 0.30, 1.15);
                running(this.mix, phase, clampf(speed / 3, 0, 1) * ease(gone / 0.45), reach);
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
            if (this.mood == Mood.goal) {
                this.celebrate(dt, k, pose);
            } else {
                pose.blend(this.despair, smooth01(this.moodMix));
            }
        }
        this.last.copy(pose);
        k.blink = this.partyAge > 0 ? Mathf.max(blinkAt(this.time, 0.3), ease((this.partyAge - this.party.sleep) / 0.4)) : blinkAt(this.time, 0.3);
        k.solve(dt);
    }

    // How fast time runs: it slows down for the best moment.
    get pace(): f32 {
        let p = this.party;
        if (this.partyAge < 0 || p.slowFor <= 0) {
            return 1;
        }
        let t = this.partyAge - p.slowAt;
        return 1 - (1 - p.slowTo) * ease((t + 0.10) / 0.16) * (1 - ease((t - p.slowFor) / 0.24));
    }

    // Out of the strike, a run round to face the camera, then the party piece.
    private celebrate(dt: f32, k: Actor, pose: Pose): void {
        let t = this.moodAge - 0.16;
        if (t < 0) {
            return;
        }
        let p = this.party;
        if (this.partyAge < 0) {
            this.chase.start(this.last, pose, dt);
            this.heading = k.facing;
            this.turning.start(k.facing);
            this.steps = 0;
        }
        this.partyAge = t;
        // Firmer on the ground, so that he does not hang above it when he drops.
        k.springy = 24 + 26 * ease(t / 0.6);
        k.plantL *= 1 - ease(t / 0.25);
        k.plantR *= 1 - ease(t / 0.25);
        k.x += p.x.at(t);
        k.z += p.z.at(t);
        let vx = p.x.slope(t);
        let vz = p.z.slope(t);
        let speed = Mathf.sqrt(vx * vx + vz * vz);
        let going = ease((t - 0.06) / 0.30) * (1 - ease((t - p.stop) / 0.34));

        // Legs from the run, arms from the run until the piece wants them.
        let reach = clampf(speed / 2.5, 0.42, 1.05);
        this.steps += speed * dt / (0.78 * reach) * Mathf.PI;
        running(this.mix, this.steps, clampf(speed / 2.8, 0, 1), reach);
        p.flow.sample(t, this.act);
        let arms = going * (1 - ease((t - p.arms) / 0.32));
        for (let i = 0; i < this.act.v.length; i++) {
            let legs = i < P.chestPitch || (i >= P.legL && i < P.gripL);
            this.act.v[i] += (this.mix.v[i] - this.act.v[i]) * (legs ? going : arms);
        }
        this.move(p, t, going, k);
        pose.blend(this.act, ease(t / 0.30));
        this.chase.step(pose, dt, this.act);
        // The springs take over little by little.
        pose.blend(this.act, ease(t / 0.30));

        // He looks where he runs, then to where the piece is played.
        if (speed > 0.15) {
            this.heading += wrap(Mathf.atan2(vx, vz) - this.heading) * going;
        }
        let look = p.face.at(t);
        k.facing = this.turning.step(this.heading + wrap(look - this.heading) * (1 - going) + p.spin.at(t), 15, dt);
        k.air = ease((t - p.air0) / 0.14) * (1 - ease((t - p.air1) / 0.14));
        let up = Mathf.sin(clampf((t - p.leapAt) / p.leapFor, 0, 1) * Mathf.PI);
        k.lift += p.leap * up * up;
        this.scrape = p.slide1 > p.slide0 ? clampf(speed / 2, 0, 1) * ease((t - p.slide0) / 0.08) * (1 - ease((t - p.slide1) / 0.2)) : 0;
        k.face = Mathf.floor(k.face) + 0.49 * p.grin * ease((t - 0.05) / 0.25);
    }

    // What goes on under the poses: breath, beat, engine, wobble.
    private move(p: Party, t: f32, going: f32, k: Actor): void {
        let v = this.act.v;
        let on = 1 - going;
        let breath = Mathf.sin(t * 5.2);
        v[P.chestPitch] += breath * 0.022 * on;
        v[P.armLOut] += breath * 0.018 * on;
        v[P.armROut] += breath * 0.018 * on;
        if (p.beat == Beat.dance) {
            // Hops from side to side, a knee and a fist up on every one.
            let w = ease((t - p.stop) / 0.4);
            let b = (t - p.stop) * 2.15 * Mathf.PI;
            let s = Mathf.sin(b);
            let c = Mathf.cos(b);
            k.lift += s * s * 0.17 * w;
            v[P.x] += c * 0.17 * w;
            v[P.roll] += c * 0.16 * w;
            v[P.chestRoll] -= c * 0.20 * w;
            v[P.headRoll] += c * 0.12 * w;
            let l = 0.5 + 0.5 * c;
            let r = 0.5 - 0.5 * c;
            v[P.legR] += l * l * 0.95 * w;
            v[P.kneeR] += l * l * 1.25 * w;
            v[P.legROut] += l * 0.16 * w;
            v[P.legL] += r * r * 0.95 * w;
            v[P.kneeL] += r * r * 1.25 * w;
            v[P.legLOut] += r * 0.16 * w;
            v[P.armL] += (l - 0.5) * 0.9 * w;
            v[P.armR] += (r - 0.5) * 0.9 * w;
        } else if (p.beat == Beat.ride) {
            // The engine shakes him and he works the throttle.
            let w = ease((t - p.stop) / 0.3);
            let rev = Mathf.max(0, Mathf.sin(t * 8.5));
            v[P.pitch] += Mathf.sin(t * 17) * 0.018 * w;
            v[P.gripRy] += rev * 0.045 * w;
            v[P.gripRz] -= rev * 0.030 * w;
            v[P.roll] += Mathf.sin(t * 3.4) * 0.13 * w;
            v[P.headRoll] -= Mathf.sin(t * 3.4) * 0.10 * w;
            v[P.legL] += Mathf.max(0, Mathf.sin(t * 9)) * 0.20 * w;
            v[P.kneeL] += Mathf.max(0, Mathf.sin(t * 9)) * 0.30 * w;
            v[P.legR] += Mathf.max(0, -Mathf.sin(t * 9)) * 0.20 * w;
            v[P.kneeR] += Mathf.max(0, -Mathf.sin(t * 9)) * 0.30 * w;
        } else if (p.beat == Beat.wobble) {
            let w = ease((t - p.stop) / 0.5);
            let a = Mathf.sin(t * 5.6) * 0.6 + Mathf.sin(t * 9.1 + 1) * 0.4;
            v[P.roll] += a * 0.055 * w;
            v[P.chestRoll] += a * 0.10 * w;
            v[P.armLOut] -= a * 0.24 * w;
            v[P.armROut] += a * 0.24 * w;
        } else if (p.beat == Beat.bank) {
            // Leans into the bends like a plane.
            let bend = p.x.slope(t + 0.12) * p.z.slope(t - 0.12) - p.z.slope(t + 0.12) * p.x.slope(t - 0.12);
            let lean = clampf(bend * 0.20, -0.45, 0.45) * going + Mathf.sin(t * 3.6) * 0.20 * on;
            v[P.roll] += lean * 0.6;
            v[P.chestRoll] += lean * 0.7;
        } else if (p.beat == Beat.strut) {
            v[P.chestYaw] += Mathf.sin(this.steps) * 0.12 * going;
            v[P.chestRoll] += Mathf.cos(this.steps) * 0.07 * going;
            v[P.headRoll] -= Mathf.cos(this.steps) * 0.05 * going;
        } else if (p.beat == Beat.sway) {
            let w = ease((t - p.stop) / 0.6);
            v[P.roll] += Mathf.sin(t * 3.2) * 0.07 * w;
            v[P.chestRoll] += Mathf.sin(t * 3.2 - 0.5) * 0.10 * w;
            v[P.headRoll] += Mathf.sin(t * 3.2 - 0.9) * 0.10 * w;
        }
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
                    // The knees take the fall, and he comes up again slowly.
                    pose.blend(this.spring, 1 - ease(f / 0.10));
                    pose.blend(this.brace, 0.95 * ease(f / 0.11) * (1 - ease((f - 0.10) / 0.55)));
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
        for (let i = 0; i < this.men; i++) {
            if (this.wall[i] !== this.kicker && this.wall[i].collide(ball, 0.05, 0.42) != 0) {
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
        this.me.write(gfx.actors);
        for (let i = 0; i < kWallMen; i++) {
            this.wall[i].write(gfx.actors);
        }
        this.keeper.write(gfx.actors);
    }
}

function turnTo(from: f32, to: f32, most: f32): f32 {
    return from + clampf(wrap(to - from), -most, most);
}

function blinkAt(time: f32, offset: f32): f32 {
    let t = (time + offset) / 3.1;
    return t - Mathf.floor(t) < 0.04 ? 1 : 0;
}
