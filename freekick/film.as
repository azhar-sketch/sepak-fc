// The films round a match: the ride to the ground, the team sheets and the
// walk out of the tunnel; and what happens on the day a club signs somebody.
// Also the picture behind the screen before a match. Every shot says who
// stands where, and moves the camera; filmhud.as writes on top.
import { Vector } from "rive/vector";
import { Actor } from "./actor";
import { buildBody } from "./body";
import { Camera } from "./camera";
import { Cast } from "./cast";
import { Fx } from "./fx";
import { Game } from "./game";
import { Mover } from "./gait";
import { Gfx, MeshBuffers } from "./gfx";
import { Ground, kGrounds, mouth, outward } from "./grounds";
import { Hair } from "./hair";
import { Look, Sleeve, kKits } from "./kit";
import { kShape } from "./match";
import { Mesh } from "./mesh";
import { Ball, clampf } from "./physics";
import { P, Pose } from "./pose";
import {
    Prop, buildCabin, buildCabinet, buildCar, buildCoach, buildCupStand, buildPolice, buildShirt, buildTrain, buildTrolley, kCarAxles, kCoachAxles,
} from "./props";
import { Player, kBosses } from "./roster";
import { bootShop, cityStreet, cupRoom, kCrossZ, mamak, showroom } from "./town";
import { airport, board, homeRoom, kBoardX, kBoardZ, kStreetTo, lockerRoom, pressRoom, street } from "./sets";
import { Sign } from "./signs";
import { Sound } from "./sound";

export enum Reel { none = 0, hub = 1, day = 2, deal = 3, life = 4 }
export enum Room { locker = 0, city = 1, flat = 2, press = 3, cups = 4, pitch = 5, mamak = 6, boots = 7, cars = 8, hall = 9 }
const kRides: StaticArray<u32> = [0, 0x2FA89F, 0xF2B632, 0x4A5A78, 0xD8402C, 0x9BD62E];
export enum Day { behind = 0, inside = 1, front = 2, low = 3, title = 4, ours = 5, theirs = 6, both = 7, tunnel = 8 }
export enum Deal {
    locker = 0, arrive = 1, walk = 2, sign = 3, again = 4, press = 5, contract = 6, tunnel = 7, wave = 8, above = 9, cups = 10, tifo = 11,
}
export const kDay: Array<f32> = [3.6, 3.4, 3.4, 3.0, 4.6, 4.4, 4.4, 3.4, 4.4];
export const kDeal: Array<f32> = [6.0, 3.4, 3.2, 3.2, 2.8, 3.6, 0, 3.8, 3.4, 3.2, 5.0, 0]; // 0 waits for a finger
// Shots with the same number follow each other without a pause in the dark.
export const kDayPart: Array<i32> = [0, 0, 0, 0, 1, 2, 2, 2, 3];
export const kDealPart: Array<i32> = [0, 1, 1, 2, 2, 3, 3, 4, 5, 5, 5, 5];
const kDark: f32 = 0.28;
const kClubSigns: Array<Sign> = [Sign.home, Sign.chelsea, Sign.city, Sign.liverpool, Sign.united, Sign.arsenal];

function v3(x: f32, y: f32, z: f32): Vector { return Vector.xyz(x, y, z); }
function soft(t: f32): f32 {
    let u = clampf(t, 0, 1);
    return u * u * (3 - 2 * u);
}

function dayClothes(sleeve: Sleeve = Sleeve.long): Look {
    let l = new Look(sleeve);
    l.trousers = true;
    return l;
}

// Someone who is in a film and not in the match.
class Extra {
    a: Actor;
    m: Mover;

    constructor(slot: i32) {
        this.a = new Actor(slot);
        this.m = new Mover(this.a, <f32>slot * 0.71);
    }
}

// ---- Poses ----

function legs(p: Pose): Pose { return p.legL(0.16, 0.12, 0.24).legR(-0.05, 0.12, 0.14); }

function waving(t: f32): Pose {
    return legs(new Pose().hips(0, -0.02).chest(-0.08, 0.06).head(-0.10)
        .armR(2.62, 0.42 + 0.16 * Mathf.sin(t * 8), 0.55 + 0.30 * Mathf.sin(t * 8 + 0.5), 0).armL(0.08, 0.22, 0.40, -0.1));
}

function clapping(t: f32): Pose { // in front of him
    let open = 0.5 + 0.5 * Mathf.sin(t * 9);
    return legs(new Pose().hips(0, 0.02).chest(-0.04).head(-0.14).handL(0.035 + 0.16 * open, 0.24, 0.40).handR(-0.035 - 0.16 * open, 0.24, 0.40));
}

function seated(nod: f32): Pose {
    return new Pose().hips(0, -0.10).chest(0.14).head(0.02 + nod, 0).armL(0.36, 0.12, 0.62, -0.3).armR(0.36, 0.12, 0.62, -0.3)
        .legL(1.50, 0.10, 1.46, 0.02).legR(1.44, 0.12, 1.38, 0.04);
}

function atDesk(t: f32): Pose {
    let p = seated(0).handL(0.15, 0.02, 0.40).handR(-0.15, 0.02, 0.40);
    p.v[P.headYaw] = 0.10 * Mathf.sin(t * 0.8);
    return p;
}

function writing(t: f32, high: f32): Pose {
    return legs(new Pose().hips(0, 0.06).chest(0.10).head(0.10).handL(0.12, high - 0.06, 0.34)
        .handR(-0.02 - 0.05 * Mathf.sin(t * 5.1), high + 0.035 * Mathf.sin(t * 8.3), 0.47));
}

function resting(t: f32): Pose {
    let p = legs(new Pose().hips(0, 0.02, 0.10).chest(0.03 + 0.016 * Mathf.sin(t * 2), -0.05).head(0, 0.14 * Mathf.sin(t * 0.6)).armL(0.06, 0.24, 0.34, -0.05).armR(0.10, 0.26 + 0.02 * Mathf.sin(t * 2), 0.38, -0.05));
    return p;
}

function holding(t: f32): Pose {
    return legs(new Pose().hips(0, 0.02).chest(0.02).head(-0.04 + 0.04 * Mathf.sin(t * 3)).handL(0.24, 0.24, 0.36).handR(-0.24, 0.24, 0.36));
}

function pushing(): Pose {
    return new Pose().hips(0, 0.14).chest(0.10).head(-0.04).handL(0.22, -0.02, 0.38).handR(-0.22, -0.02, 0.38);
}

export class Film {
    reel: Reel = Reel.none;
    shot: i32 = 0;
    age: f32 = 0;           // of the shot
    time: f32 = 0;
    camera: Camera = new Camera();
    focus: f32 = 10;
    blur: f32 = 0.3;
    joy: f32 = 0;
    ball: Ball = new Ball();
    done: bool = false;
    brief: bool = false;    // only the team sheets, and back
    fx: Fx? = null;
    sound: Sound? = null;
    from: i32 = 0;          // the kit he wore before
    club: i32 = 0;          // and the one he signs for
    signed: bool = false;   // the contract has his name on it
    star: Player? = null;
    whole: bool = true;
    gone: f32 = 0;          // 0 to 1: how dark it is
    shadow: Vector = Vector.xyz(0, 0, 36);
    boardAt: StaticArray<f32> = [36 + kBoardZ + 0.4, 36 - kBoardZ - 0.4];

    house: i32 = 0;         // of a career: where he lives, what is on his shelf, his car
    shelf: i32 = 0;
    ride: i32 = 0;
    glad: bool = false;
    near: bool = false;     // to his face
    spin: f32 = 0;          // round him, while he is being drawn up
    private lifeAt: Vector = Vector.xyz(0, 0, 0);
    private last: i32 = 0;
    private shown: i32 = 0;
    inside: bool = false; // a room with a roof
    bare: bool = false;
    private leaving: bool = false;
    private part: i32 = -1;
    private props: Array<Prop> = [];
    private people: Array<Extra> = [];
    private who: Array<i32> = [];      // of `people`, who is in the shot
    private things: Array<i32> = [];   // and of `props`
    private team: bool = false;        // the twenty-two of the match are in it
    private meshes: Map<string, MeshBuffers> = new Map<string, MeshBuffers>();
    private hold: Pose = new Pose();
    private riders: StaticArray<i32> = [7, 9, 10, 4, 8, 2];
    private bus: f32 = 0;

    constructor(public game: Game, public cast: Cast) {
        this.camera.reach(0.6, 420);
        for (let i = 0; i < 6; i++) {
            this.people.push(new Extra(i + 1));
        }
        for (let i = 0; i < 3; i++) {
            this.props.push(new Prop(23 + i));
        }
    }

    get on(): bool { return this.reel == Reel.day || this.reel == Reel.deal; }
    get ground(): Ground { return kGrounds[this.home]; }
    get home(): i32 { return this.reel == Reel.deal || this.reel == Reel.life ? this.club : this.game.away ? this.game.other : this.game.view.kits[0]; }
    private get riding(): i32 { return this.reel == Reel.day ? this.game.view.kits[0] : this.home; } // whose bus it is
    get tifo(): Prop { return this.props[0]; }
    // It stays until a button is touched.
    get waits(): bool { return this.length == 0; }
    private get length(): f32 { return this.reel == Reel.day ? kDay[this.shot] : this.reel == Reel.deal ? kDeal[this.shot] : 0; }
    // The board on the screen, and whether men on it still come.
    get sheets(): bool { return this.reel == Reel.day && this.shot >= Day.ours && this.shot <= Day.both; }

    // ---- Things, each made once ----

    private mesh(name: string, make: (m: Mesh, k: i32) => void, k: i32 = 0): MeshBuffers {
        let key = name + k.toString();
        if (!this.meshes.has(key)) {
            let m = new Mesh();
            make(m, k);
            this.meshes.set(key, new MeshBuffers(m));
        }
        return this.meshes.get(key);
    }

    private body(p: Player, gloves: bool = false, sleeve: Sleeve = Sleeve.long): MeshBuffers {
        let key = "body " + p.name + (<i32>p.cut).toString() + "/" + p.shape.cheek.toString() + "/" + p.shape.beard.toString() + "/" + (<i32>sleeve).toString();
        if (!this.meshes.has(key)) {
            let m = new Mesh();
            buildBody(m, p.cut, gloves, dayClothes(sleeve), p.shape);
            this.meshes.set(key, new MeshBuffers(m));
        }
        return this.meshes.get(key);
    }

    private someone(k: i32): MeshBuffers {
        return this.mesh("someone", (m: Mesh, k: i32): void => {
            buildBody(m, k == 0 ? Hair.crew : k == 1 ? Hair.side : Hair.curly, false, dayClothes(k == 2 ? Sleeve.short : Sleeve.long));
        }, k);
    }

    // Puts a thing into the shot.
    private put(gfx: Gfx, i: i32, mesh: MeshBuffers, at: Vector, facing: f32, size: f32 = 1): Prop {
        let p = this.props[i];
        gfx.film[p.slot] = mesh;
        p.at = at;
        p.facing = facing;
        p.size = size;
        p.lean = 0;
        p.roll = 0;
        p.wheels = 0;
        p.axles = [];
        this.things.push(i);
        return p;
    }

    private enterMan(gfx: Gfx, i: i32, mesh: MeshBuffers, x: f32, z: f32, facing: f32): Extra {
        let e = this.people[i];
        gfx.film[e.a.slot] = mesh;
        e.a.size = 1;
        e.m.place(x, z, facing, 0);
        this.who.push(i);
        return e;
    }

    // ---- Clothes ----

    private outfit(a: Actor, pattern: i32, coat: u32, trim: u32, trousers: u32, shoes: u32): void {
        let p = a.palette;
        p[1] = coat;
        p[2] = trim;
        p[3] = trousers;
        p[4] = trousers;
        p[5] = shoes;
        p[9] = trim;
        p[11] = coat;
        p[12] = coat;
        p[13] = trousers;
        a.pattern = <f32>pattern;
        a.number = 0;
    }

    private face(a: Actor, p: Player?, k: i32): void {
        if (p != null) {
            let shoes = a.palette[5];
            p.paint(a);
            a.palette[5] = shoes;
            a.size = 1;
            a.number = 0;
            return;
        }
        let skins: Array<u32> = [0xE2A778, 0x8B5638, 0xF0BC93, 0xB9784E];
        let hairs: Array<u32> = [0x4A2E1E, 0x1E181C, 0x9C5A30, 0x35231D];
        let q = a.palette;
        q[0] = skins[k % 4];
        q[7] = q[0];
        q[8] = q[0];
        q[6] = hairs[k % 4];
        q[10] = hairs[k % 4];
        a.face = <f32>(k % 4);
    }

    private boss(gfx: Gfx, i: i32, club: i32, x: f32, z: f32, facing: f32): Extra {
        let b = kBosses[club];
        let kit = kKits[club];
        let e = this.enterMan(gfx, i, this.body(b), x, z, facing);
        this.outfit(e.a, 11, kit.shirt, kit.trim, club == 2 ? 0x1D2C5E : 0x23263A, 0xF6F3EA);
        this.face(e.a, b, 0);
        e.a.number = <f32>club;
        return e;
    }

    private steward(gfx: Gfx, i: i32, k: i32, x: f32, z: f32, facing: f32): Extra {
        let e = this.enterMan(gfx, i, this.someone(k), x, z, facing);
        this.outfit(e.a, 10, 0xC8F02A, 0x23202B, 0x23202B, 0x16161C);
        e.a.palette[11] = 0x23202B;
        this.face(e.a, null, i + k);
        return e;
    }

    // The new man, in a suit, as he travels, or in his shirt.
    private hero(gfx: Gfx, clothes: i32, x: f32, z: f32, facing: f32): Extra {
        let me = this.cast.me;
        let e = this.enterMan(gfx, 0, clothes == 2 || this.star == null ? gfx.meshes[1]! : this.body(this.star!, false, clothes == 3 ? Sleeve.short : Sleeve.long), x, z, facing);
        e.a.like(me);
        for (let c = 0; c < me.palette.length; c++) {
            e.a.palette[c] = me.palette[c];
        }
        e.a.number = me.number;
        e.a.pattern = me.pattern;
        if (clothes != 2) {
            if (clothes == 3) { // his own: a plain top and jeans
                this.outfit(e.a, 12, 0xF4EFE4, kKits[this.club].shirt, 0x33466E, 0xF4F1E8);
            } else if (clothes == 0) {
                this.outfit(e.a, 9, 0x8E1F4B, 0xF6F3EA, 0xF6F3EA, 0x23202B);
            } else {
                this.outfit(e.a, 9, 0x7B8494, kKits[this.club].shirt, 0x7B8494, 0x23202B);
            }
            this.face(e.a, this.star, 0);
        }
        e.a.size = 1;
        return e;
    }

    private shirtProp(gfx: Gfx, i: i32, kit: i32, number: i32, at: Vector, facing: f32, size: f32 = 1): Prop {
        let p = this.put(gfx, i, this.mesh("shirt", (m: Mesh, k: i32): void => { buildShirt(m); }), at, facing, size);
        kKits[kit].dress(p.palette);
        p.club = kKits[kit].pattern;
        p.row = number;
        return p;
    }

    private coachProp(gfx: Gfx, at: Vector, inside: bool): Prop {
        let club = this.riding;
        let kit = kKits[club];
        let p: Prop;
        if (inside) {
            p = this.put(gfx, 0, this.mesh("cabin", (m: Mesh, k: i32): void => { buildCabin(m); }), at, Mathf.PI);
            p.palette = [kit.shirt, 0x3A4058, kit.shirt, 0x22242E, 0xB9C2CC, 0xE6E2D8, 0xC9CDD6, 0xFFF1C4, 0, 0, 0, 0, 0, 0];
        } else {
            p = this.put(gfx, 0, this.mesh("coach", (m: Mesh, k: i32): void => { buildCoach(m, kClubSigns[k]); }, club), at, Mathf.PI);
            p.palette = [0, kit.shirt, kit.trim, 0x22242E, 0xD5DAE0, kit.shirt, 0xE9E6DE, 0, 0, 0, club == 2 ? 0x1D2C5E : 0xFFFFFF, 0, 0, 0];
            p.axles = kCoachAxles;
        }
        p.club = club;
        return p;
    }

    private stand(gfx: Gfx, i: i32, all: bool, at: Vector): void {
        let p = this.put(gfx, i, all ? this.mesh("cups", (m: Mesh, k: i32): void => { buildCabinet(m); })
            : this.mesh("cup", (m: Mesh, k: i32): void => { buildCupStand(m); }), at, 0);
        p.palette = [0, 0, 0, 0x22242E, 0, 0, 0, 0, 0x2A2C3E, 0xF7C23C, 0, 0, 0, 0];
        p.club = this.home;
    }

    // ---- Starting and stopping ----

    show(gfx: Gfx, reel: Reel, first: i32 = 0, last: i32 = -1): void {
        this.reel = reel;
        this.last = last >= 0 ? last : reel == Reel.day ? kDay.length - 1 : reel == Reel.deal ? kDeal.length - 1 : 0;
        this.brief = reel == Reel.day && last >= 0;
        this.done = false;
        this.leaving = false;
        this.part = -1;
        this.gone = this.on ? 1 : 0;
        this.signed = false;
        this.begin(gfx, first);
    }

    stop(gfx: Gfx): void {
        this.reel = Reel.none;
        this.who = [];
        this.things = [];
        gfx.stand(null);
        gfx.filming = false;
        gfx.bare = false;
    }

    // On to the next shot; from the last one to the end.
    next(): void {
        if (this.on && !this.leaving) {
            this.leaving = true;
        }
    }

    // Straight to the end.
    skip(): void {
        this.last = this.shot;
        this.leaving = true;
    }

    private follows(): bool {
        let parts = this.reel == Reel.day ? kDayPart : kDealPart;
        return this.shot < this.last && parts[this.shot] == parts[this.shot + 1];
    }

    advance(real: f32, gfx: Gfx): void {
        let dt = real;
        this.time += dt;
        this.age += dt;
        if (this.on) {
            let long = this.length;
            if (long > 0 && this.age > long - (this.follows() ? 0 : kDark)) {
                this.leaving = true;
            }
            if (this.leaving) {
                this.gone = this.follows() ? 1 : Mathf.min(1, this.gone + dt / kDark);
                if (this.gone >= 1) {
                    if (this.shot >= this.last) {
                        this.done = true;
                        return;
                    }
                    if (this.follows()) {
                        this.gone = 0;
                    }
                    this.begin(gfx, this.shot + 1);
                }
            } else {
                this.gone = Mathf.max(0, this.gone - dt / kDark);
            }
        }
        this.frame(dt);
    }

    private aim(eye: Vector, at: Vector, half: f32): void {
        let c = this.camera;
        let wide = Mathf.max(1, 0.462 / (c.width / c.height));
        c.view(eye, (at - eye).normalized(), half * wide);
        this.focus = (at - eye).length();
    }

    private begin(gfx: Gfx, shot: i32): void {
        this.shot = shot;
        this.age = 0;
        this.leaving = false;
        this.who = [];
        this.things = [];
        this.team = false;
        this.bare = false;
        this.whole = true;
        this.joy = 0.35;
        this.blur = 0.3;
        this.ball.place(0, -400);
        this.camera.reach(0.6, 420);
        for (let i = 0; i < gfx.film.length; i++) {
            gfx.film[i] = i > 0 && i < 23 ? gfx.crew[i] : i == 0 ? gfx.meshes[0] : null;
        }
        let part = this.reel == Reel.day ? kDayPart[shot] : this.reel == Reel.deal ? 10 + kDealPart[shot] + (shot == Deal.arrive || shot == Deal.walk ? 1 : 0) : 99;
        let fresh = part != this.part;
        this.part = part;
        if (this.reel == Reel.hub) {
            gfx.stand(null);
            this.lineUp(gfx);
        } else if (this.reel == Reel.life) {
            this.beginLife(gfx, <Room>shot, fresh);
        } else if (this.reel == Reel.day) {
            this.beginDay(gfx, <Day>shot, fresh);
        } else {
            this.beginDeal(gfx, <Deal>shot, fresh);
        }
        this.frame(0);
    }

    // ---- Before the match: two rows and the cup between them ----

    // Who stands where in a row: the captain first, the keeper behind him.
    private inRow(side: i32, i: i32): i32 {
        let star = side == 0 ? this.game.view.mine : 7;
        if (i == 0) {
            return star;
        }
        if (i == 1) {
            return 0;
        }
        let n = 0;
        for (let k = 1; k < 11; k++) {
            if (k != star) {
                n++;
                if (n == i - 1) {
                    return k;
                }
            }
        }
        return 10;
    }

    private lineUp(gfx: Gfx): void {
        this.team = true;
        for (let s = 0; s < 2; s++) {
            for (let i = 0; i < 11; i++) {
                let at: f32 = s == 0 ? -1 : 1;
                let m = this.game.view.movers[s * 11 + this.inRow(s, i)];
                m.place(at * (0.78 + <f32>i * 0.155), 40.6 - <f32>i * 0.92, at * -0.10, 0);
                m.a.size = 1;
            }
        }
        this.stand(gfx, 0, false, v3(0, 0, 40.4));
        this.ball.place(0.02, 41.15);
        this.shadow = v3(0, 0, 38);
        this.joy = 0.15;
    }

    // ---- The day of the match ----

    private beginDay(gfx: Gfx, shot: Day, fresh: bool): void {
        let club = this.home;
        if (shot <= Day.low) {
            if (fresh) {
                gfx.stand(street(club));
                this.sound!.cheer();
            }
            this.bus = shot == Day.behind ? kStreetTo - 22 : shot == Day.inside ? kStreetTo - 38 : shot == Day.front ? kStreetTo - 34 : 146;
            this.joy = 0.8;
            this.coachProp(gfx, v3(0, 0, this.bus), shot == Day.inside);
            if (shot == Day.inside) {
                this.camera.reach(0.15, 320);
                this.team = true;
                for (let i = 0; i < 6; i++) {
                    let m = this.game.view.movers[this.riders[i]];
                    m.place(0, 0, Mathf.PI, 0);
                    m.a.lift = 1.0;
                    m.stand(seated(0));
                }
            } else if (shot == Day.front) {
                for (let i = 1; i < 3; i++) {
                    let p = this.put(gfx, i, this.mesh("police", (m: Mesh, k: i32): void => { buildPolice(m); }), v3(0, 0, 0), Mathf.PI);
                    p.palette = [0, 0xF4F4F2, 0, 0x22242E, 0xC9CDD6, 0, 0, 0, 0, 0, 0x1F4FA8, 0, 0, 0];
                    p.axles = kCarAxles;
                }
            }
        } else if (shot == Day.title) {
            if (fresh) {
                gfx.stand(null);
                this.sound!.play("gemuruh", 0.7);
            }
            this.joy = 0.7;
        } else if (shot <= Day.both) {
            if (fresh) {
                let a = board(this.game.view.kits[0], v3(0, 0, this.boardAt[0]));
                let b = board(this.game.view.kits[1], v3(0, 0, 0));
                a.mesh.join(b.mesh, v3(0, 0, this.boardAt[1]));
                gfx.stand(a);
            }
            this.team = true;
            let turn = shot == Day.theirs ? Mathf.PI : <f32>0;
            for (let i = 0; i < 22; i++) {
                let p = this.placeOf(i);
                this.game.view.movers[i].place(p.x, p.z, turn, 0);
                this.game.view.actors[i].lift = 0.05;
            }
            if (shot != Day.both) {
                let s = shot == Day.ours ? 0 : 1;
                let to: f32 = s == 0 ? 1 : -1;
                let z = this.boardAt[s] + to * (kBoardZ + 1.7);
                this.boss(gfx, 0, this.game.view.kits[s], to * -7, z, to * Mathf.PI * 0.5);
                // His slot is one of theirs: he takes that of the other side.
                this.people[0].a.slot = s == 0 ? 22 : 1;
                gfx.film[this.people[0].a.slot] = this.body(kBosses[this.game.view.kits[s]]);
            }
            this.shadow = v3(0, 0, shot == Day.both ? 36 : this.boardAt[shot == Day.ours ? 0 : 1]);
            this.sound!.play("ketik", 0.5);
        } else {
            gfx.stand(null);
            this.team = true;
            this.sound!.cheer();
            this.joy = 0.9;
            this.people[0].a.slot = 1;
            for (let i = 0; i < 22; i++) {
                this.game.view.actors[i].size = 1;
            }
            this.walkOut(0);
        }
    }

    // Where a man of the match stands on the board.
    placeOf(i: i32): Vector {
        let side = i / 11;
        let to: f32 = side == 0 ? 1 : -1;
        let x = kShape[(i % 11) * 2] * (kBoardX - 1.35);
        let u = kShape[(i % 11) * 2 + 1] / 0.64;
        return v3(to * x, 0, this.boardAt[side] + to * (kBoardZ - 1.7 - u * (kBoardZ * 2 - 5.0)));
    }

    // Two lines side by side out of the tunnel.
    private walkOut(dt: f32): void {
        let g = this.ground;
        let turn = outward(g);
        let v = this.game.view;
        for (let s = 0; s < 2; s++) {
            for (let i = 0; i < 11; i++) {
                let n = s * 11 + this.inRow(s, i);
                let out = 1.6 + <f32>i * 1.05 - this.age * 1.35;
                let p = mouth(g, out);
                let off: f32 = s == 0 ? 0.62 : -0.62;
                let x = p.x + Mathf.cos(turn) * off;
                let z = p.z - Mathf.sin(turn) * off;
                v.seen[n] = out < 5.0;
                if (dt <= 0) {
                    v.movers[n].place(x, z, turn, 0);
                } else {
                    v.movers[n].advance(dt, x, z, turn);
                }
            }
        }
    }

    // ---- The day somebody signs ----

    // ---- Behind the papers of a career ----

    private beginLife(gfx: Gfx, room: Room, fresh: bool): void {
        let club = this.club;
        for (let i = 0; i < this.people.length; i++) {
            this.people[i].a.slot = i + 1;
        }
        this.bare = room != Room.cups && room != Room.pitch;
        this.inside = this.bare && room != Room.city;
        if (this.bare) {
            this.camera.reach(0.3, room == Room.city ? 320 : 90);
        }
        if (fresh) {
            gfx.stand(room == Room.locker ? lockerRoom(club) : room == Room.press ? pressRoom(club) : room == Room.flat ? homeRoom(this.house, this.shelf) : room == Room.city ? cityStreet()
                : room == Room.mamak ? mamak() : room == Room.boots ? bootShop() : room == Room.cars ? showroom() : room == Room.hall ? cupRoom(club) : null);
        }
        this.lifeAt = room == Room.city || room == Room.mamak || room == Room.boots || room == Room.cars || room == Room.hall ? v3(0, 0, 0) : room == Room.pitch || room == Room.cups ? v3(0, 0, 36) : room == Room.locker ? v3(-0.25, 0, 1.0) : room == Room.press ? v3(0, 0, -0.28) : v3(-0.1, 0, -0.2);
        let at = this.lifeAt;
        let about = room == Room.city || room == Room.flat || room == Room.mamak || room == Room.boots || room == Room.cars;
        this.hero(gfx, room == Room.press ? 1 : about ? 3 : 2, at.x, at.z, 0);
        this.shadow = at;
        if (room == Room.cups || room == Room.hall) {
            this.stand(gfx, 0, true, at);
        } else if (room == Room.city) {
            let train = this.put(gfx, 0, this.mesh("train", (m: Mesh, k: i32): void => { buildTrain(m); }), v3(-200, 8.5, -69), Mathf.PI * 0.5);
            train.palette = [0, 0xF1EEE8, 0, 0x24304A, 0x2F6FB5, 0, 0, 0, 0, 0, 0, 0, 0, 0];
            if (this.ride > 0) {
                this.car(gfx, 1, this.ride, at + (this.ride == 1 ? v3(-1.05, 0, -0.5) : v3(-1.85, 0, -2.0)), 0.55);
            }
            this.car(gfx, 2, 2, v3(-90, 0, kCrossZ + 2.2), Mathf.PI * 0.5);
        } else if (room == Room.cars) {
            // His own one, and the next that he could have.
            let next = this.ride < 5 ? this.ride + 1 : 4;
            this.car(gfx, 2, next, v3(2.35, 0.13, -2.5), -0.75);
            if (this.ride > 0) {
                this.car(gfx, 1, this.ride, v3(-2.35, 0.13, -2.5), 0.75);
            }
        }
        this.joy = this.glad ? 1 : 0.3;
    }

    private car(gfx: Gfx, i: i32, kind: i32, at: Vector, facing: f32): void {
        let p = this.put(gfx, i, this.mesh("car", (m: Mesh, k: i32): void => { buildCar(m, k); }, kind), at, facing);
        p.palette = [0, kRides[kind], 0, 0x22242E, 0xB9C2CC, 0, 0, 0xFFF1C4, 0, 0, 0, 0, 0, 0];
    }

    // Traffic: a car on the other road now and then, a train over the street.
    private traffic(): void {
        let t = this.time;
        let car = this.props[2];
        let x = (t * 8.5) % 110 - 55;
        car.at = v3(x, 0, car.at.z);
        car.wheels = t * 8.5 / 0.33;
        car.axles = kCarAxles;
        this.props[0].at = v3((t * 11 + 60) % 260 - 130, 8.5, -69);
    }

    private frameLife(dt: f32): void {
        let me = this.people[0];
        let room = <Room>this.shot;
        let t = this.time;
        if (room == Room.press) {
            me.m.stand(atDesk(t));
        } else if (this.glad) {
            me.m.stand(<i32>(this.age / 3) % 2 == 0 ? waving(t) : clapping(t));
        } else {
            me.m.stand(resting(t));
        }
        this.stay(me.m, dt);
        let c = this.camera;
        let wide = c.width > c.height;
        if (room == Room.city) {
            this.traffic();
        }
        // A wide view of a town or a shop, or a long one of him alone.
        let out = room == Room.city || room >= Room.mamak && room <= Room.cars || room == Room.flat;
        let half: f32 = room == Room.city ? 0.52 : room == Room.flat ? 0.44 : out ? 0.48 : 0.36;
        let span: f32 = room == Room.city ? (this.ride > 1 ? 3.2 : 2.7) : room == Room.cars ? 3.5 : room == Room.mamak ? 2.7 : room == Room.boots ? 2.4 : 2.0;
        let far: f32 = out ? span / half : room == Room.cups || room == Room.hall ? 7.4 : room == Room.pitch && this.near ? 3.5 : 4.6;
        let a = 0.10 * Mathf.sin(t * 0.32) + (room == Room.pitch ? this.spin : 0);
        let at = this.lifeAt;
        let mid: f32 = room == Room.press ? 1.18 : room == Room.cups || room == Room.hall ? 1.10 : 1.36;
        let eye = at + v3(Mathf.sin(a) * far, room == Room.city ? 0.80 : out ? 1.15 : mid + 0.18, Mathf.cos(a) * far);
        // He stands above the paper, or beside it.
        let side = v3(Mathf.cos(a), 0, -Mathf.sin(a));
        let to = wide ? at + v3(0, out ? <f32>1.0 : mid - 0.25, 0) - side * (far * 0.36 * half * c.width / c.height) : at + v3(0, out ? 1.86 - 0.76 * span : mid - far * 0.19, 0);
        if (out && !wide) { // a little to the right, so that the place is seen
            to -= side * (room == Room.cars ? 0 : room == Room.city && this.ride < 2 ? span * 0.16 : span * 0.18);
        }
        this.blur = out ? 0.10 : 0.3;
        this.aim(eye, to, half);
        if (this.glad && this.fx != null && this.age - dt < 0.4 && this.age >= 0.4) {
            this.fx!.shower(at);
        }
    }

    private beginDeal(gfx: Gfx, shot: Deal, fresh: bool): void {
        let club = this.club;
        let number = <i32>this.cast.me.number;
        let g = kGrounds[club];
        for (let i = 0; i < this.people.length; i++) {
            this.people[i].a.slot = i + 1;
        }
        let sound = this.sound!;
        this.bare = shot <= Deal.contract;
        if (this.bare) {
            this.camera.reach(0.3, 90);
        }
        if (shot == Deal.locker) {
            gfx.stand(lockerRoom(this.from));
            this.shirtProp(gfx, 0, this.from, number, v3(0.42, 0.74, -0.62), Mathf.PI);
            this.shadow = v3(0, 0, 0);
        } else if (shot <= Deal.again) {
            if (fresh || shot == Deal.arrive) {
                gfx.stand(airport(club));
                sound.cheer();
            }
            this.joy = 0.14; // arms down: their faces are near
            if (shot <= Deal.walk) {
                let z: f32 = shot == Deal.arrive ? -10.6 : -5.4;
                this.hero(gfx, 0, 0, z, 0);
                this.steward(gfx, 1, 0, -0.95, z - 1.3, 0);
                this.steward(gfx, 2, 1, 0.55, z - 1.9, 0);
                let e = this.enterMan(gfx, 3, this.someone(1), 0.98, z - 1.0, 0);
                this.outfit(e.a, 11, kKits[club].shirt, kKits[club].trim, 0x23263A, 0xF6F3EA);
                this.face(e.a, null, 2);
                e.a.number = <f32>club;
                e.m.stand(pushing());
                let p = this.put(gfx, 0, this.mesh("trolley", (m: Mesh, k: i32): void => { buildTrolley(m); }), v3(0.98, 0, z), 0);
                p.palette = [0, 0x8E1F4B, 0x7A5230, 0x22242E, 0xB9C2CC, 0, 0, 0xF2B632, 0, 0, 0, 0, 0, 0];
                this.shadow = v3(0, 0, z + 2);
            } else {
                let z: f32 = shot == Deal.sign ? 0.2 : 4.0;
                let s: f32 = shot == Deal.sign ? 1 : -1;
                this.hero(gfx, 0, s * 0.78, z, s * Mathf.PI * 0.5);
                this.shirtProp(gfx, 0, club, number, v3(s * 1.30, 0.16, z + 0.02), s * 2.45);
                let e = this.enterMan(gfx, 1, this.someone(2), s * 1.72, z - 0.42, s * -0.72);
                this.outfit(e.a, 2, kKits[club].shirt, kKits[club].trim, 0x33507E, 0xF6F3EA);
                this.face(e.a, null, shot == Deal.sign ? 1 : 2);
                this.steward(gfx, 2, 0, s * 0.2, z - 2.2, 0);
                this.shadow = v3(0, 0, z);
                sound.play("ketik", 0.6);
            }
        } else if (shot <= Deal.contract) {
            if (fresh) {
                gfx.stand(pressRoom(club));
                sound.clap();
            }
            this.hero(gfx, 1, 0, -0.28, 0);
            this.boss(gfx, 1, club, -0.86, -0.30, 0.10);
            let e = this.enterMan(gfx, 2, this.someone(0), 0.86, -0.30, -0.10);
            this.outfit(e.a, 9, 0x23263A, kKits[club].shirt, 0x23263A, 0x16161C);
            this.face(e.a, null, 0);
            this.shadow = v3(0, 0, 0);
        } else {
            if (fresh) {
                gfx.stand(null);
            }
            let turn = outward(g);
            if (shot == Deal.tunnel) {
                let p = mouth(g, 3.6);
                this.hero(gfx, 2, p.x + Mathf.cos(turn) * 0.5, p.z - Mathf.sin(turn) * 0.5, turn);
                this.boss(gfx, 1, club, p.x - Mathf.cos(turn) * 0.5, p.z + Mathf.sin(turn) * 0.5, turn);
                this.shadow = p;
                this.joy = 0.2;
            } else if (shot == Deal.wave) {
                let p = mouth(g, -1.5);
                this.hero(gfx, 2, p.x, p.z, turn);
                this.shadow = p;
                this.joy = 1;
                sound.goal(true);
            } else if (shot == Deal.tifo) {
                this.hero(gfx, 2, 0.55, 5.2, Mathf.PI);
                let p = this.shirtProp(gfx, 0, club, number, v3(-1.6, -0.6, -4.9), Mathf.PI, 9);
                p.lean = -0.70;
                this.shadow = v3(0, 0, 8);
                this.joy = 1;
            } else {
                this.hero(gfx, 2, 0, 36, 0);
                this.stand(gfx, 0, true, v3(0, 0, 36));
                this.shadow = v3(0, 0, 36);
                this.joy = 1;
                if (shot == Deal.above) {
                    this.fx!.shower(v3(0, 0, 36));
                }
            }
        }
    }

    // ---- Every frame ----

    private frame(dt: f32): void {
        if (this.reel == Reel.hub) {
            this.frameHub(dt);
        } else if (this.reel == Reel.day) {
            this.frameDay(dt);
        } else if (this.reel == Reel.life) {
            this.frameLife(dt);
        } else if (this.reel == Reel.deal) {
            this.frameDeal(dt);
        }
    }

    private stay(m: Mover, dt: f32): void {
        m.advance(dt, m.a.x, m.a.z, m.a.facing);
    }

    private frameHub(dt: f32): void {
        let v = this.game.view;
        for (let i = 0; i < 22; i++) {
            v.seen[i] = true;
            this.stay(v.movers[i], dt);
        }
        let sway = Mathf.sin(this.time * 0.35);
        // Lower down on a wide screen, where the badges go to the sides.
        let c = this.camera;
        let tall = clampf((c.height / c.width - 0.7) / 1.0, 0, 1);
        this.aim(v3(0.35 * sway, 1.9 + 1.15 * tall, 48.6 + 3.2 * tall), v3(0.06 * sway, 1.05 + 0.60 * tall, 40.4), 0.3247);
    }

    private frameDay(dt: f32): void {
        let t = this.age;
        let u = t / kDay[this.shot];
        let v = this.game.view;
        if (this.shot <= Day.low) {
            let speed: f32 = this.shot == Day.inside ? 4.2 : 5.2;
            this.bus -= speed * dt;
            let z = this.bus;
            let coach = this.props[0];
            let bump = 0.012 * Mathf.sin(this.time * 9) + 0.008 * Mathf.sin(this.time * 14.3);
            coach.at = v3(0, bump, z);
            coach.roll = 0.004 * Mathf.sin(this.time * 5);
            coach.wheels += speed * dt / 0.5;
            this.shadow = v3(0, 0, z + (this.shot == Day.front ? <f32>-10 : 0));
            if (this.shot == Day.behind) {
                this.aim(v3(0.9, 7.4 - 1.2 * u, z + 17.5), v3(0, 3.6 + 1.6 * u, z - 14), 0.42);
            } else if (this.shot == Day.front) {
                for (let i = 1; i < 3; i++) {
                    let p = this.props[i];
                    p.at = v3(i == 1 ? <f32>-0.5 : 0.6, 0.004 * Mathf.sin(this.time * 17 + <f32>i), z - 4.5 - <f32>i * 6.2);
                    p.wheels += speed * dt / 0.33;
                }
                this.aim(v3(2.6 - 1.4 * u, 6.8, z - 29), v3(0, 1.2, z - 9), 0.38);
            } else if (this.shot == Day.low) {
                this.aim(v3(-2.7, 1.5 + 0.7 * u, z + 13.5), v3(-0.2, 3.4 + 1.2 * u, z - 6), 0.44);
            } else {
                for (let i = 0; i < 22; i++) {
                    v.seen[i] = false;
                }
                for (let i = 0; i < 6; i++) {
                    let n = this.riders[i];
                    let m = v.movers[n];
                    v.seen[n] = true;
                    let s: f32 = i % 2 == 0 ? 1 : -1;
                    let row = <f32>(i / 2);
                    this.hold = seated(0.03 * Mathf.sin(this.time * 1.7 + <f32>i * 2));
                    this.hold.v[P.headYaw] = -s * (0.10 + 0.45 * soft(Mathf.sin(this.time * 0.9 + <f32>i * 1.9)));
                    m.a.lift = 1.14;
                    m.stand(this.hold);
                    m.advance(dt, s * -0.76, z - 2.70 + row * 0.98, Mathf.PI);
                }
                this.aim(v3(0.62 - 0.16 * u, 2.30, z - 5.1 + 0.4 * u), v3(-0.52, 2.02, z - 2.2), 0.42);
            }
            return;
        }
        if (this.shot == Day.title) {
            let a = 0.62 - 0.80 * u;
            let away = 112 - 26 * soft(u);
            this.aim(v3(Mathf.sin(a) * away, 58 - 14 * u, 36 + Mathf.cos(a) * away), v3(0, 6, 36), 0.42);
            return;
        }
        if (this.shot == Day.tunnel) {
            this.walkOut(dt);
            let g = this.ground;
            let turn = outward(g);
            let p = mouth(g, -0.4);
            let ahead = v3(Mathf.sin(turn), 0, Mathf.cos(turn));
            let left = v3(ahead.z, 0, -ahead.x);
            let e = mouth(g, 0) + ahead * (8.6 + 1.6 * u) + left * (1.7 - 1.0 * u) + v3(0, 1.35, 0);
            this.aim(e, p + ahead * (1.2 * u) + v3(0, 1.35, 0), 0.30);
            return;
        }
        // The team sheets.
        let both = this.shot == Day.both;
        let side = this.shot == Day.theirs ? 1 : 0;
        let to: f32 = side == 0 ? 1 : -1;
        for (let i = 0; i < 22; i++) {
            let mine = both || i / 11 == side;
            v.seen[i] = mine;
            let m = v.movers[i];
            let come = clampf((t - 0.25 - <f32>(i % 11) * 0.09) / 0.32, 0, 1);
            // A little too big first, and then right.
            m.a.size = both ? 1.75 : 1.75 * (soft(come) + 0.16 * Mathf.sin(come * Mathf.PI));
            if (!both && come <= 0) {
                v.seen[i] = false;
            }
            m.a.lift = 0.05;
            this.stay(m, dt);
        }
        let boss = this.people[0];
        if (!both) {
            let x = to * (-7 + 5.2 * soft(t / 2.4));
            boss.a.size = 1.75;
            boss.m.advance(dt, x, boss.a.z, t < 2.0 ? to * Mathf.PI * 0.5 : side == 0 ? <f32>0 : Mathf.PI);
            let c = this.boardAt[side];
            this.aim(v3(to * (1.4 - 1.4 * soft(u)), 40, c + to * 28.5), v3(0, 0, c - to * 1.2), 0.33);
        } else {
            this.aim(v3(0, 66, 36 + 40), v3(0, 0, 31.4), 0.375);
        }
    }

    private frameDeal(dt: f32): void {
        let t = this.age;
        let long = kDeal[this.shot];
        let u: f32 = long > 0 ? t / long : 0;
        let me = this.people[0];
        let g = kGrounds[this.club];
        switch (this.shot) {
            case Deal.locker: {
                this.props[0].roll = 0.035 * Mathf.sin(this.time * 1.3);
                this.aim(v3(0.55 - 0.45 * soft(u), 1.55, 4.9 - 0.7 * soft(u)), v3(0.06, 1.12, -0.7), 0.36);
                break;
            }
            case Deal.arrive:
            case Deal.walk: {
                let z = (this.shot == Deal.arrive ? <f32>-10.6 : -5.4) + 1.35 * t;
                me.m.advance(dt, 0, z, 0);
                this.people[1].m.advance(dt, -0.95, z - 1.3, 0);
                this.people[2].m.advance(dt, 0.42, z - 1.9, 0);
                this.people[3].m.advance(dt, 0.98, z - 1.02, 0);
                this.props[0].at = v3(0.98, 0, z - 0.08);
                if (this.shot == Deal.arrive) {
                    this.aim(v3(0.3, 1.70, 4.2), v3(0, 1.95, z), 0.46);
                } else {
                    this.aim(v3(-0.55 + 0.5 * u, 1.45, z + 5.2), v3(0.10, 1.22, z), 0.40);
                }
                break;
            }
            case Deal.sign:
            case Deal.again: {
                let s: f32 = this.shot == Deal.sign ? 1 : -1;
                me.m.stand(writing(t, 0.14));
                this.stay(me.m, dt);
                this.people[1].m.stand(holding(this.time));
                this.stay(this.people[1].m, dt);
                this.stay(this.people[2].m, dt);
                let z = me.a.z;
                this.aim(v3(s * (0.55 + 0.12 * u), 1.50, z + 3.9 - 0.3 * u), v3(s * 1.02, 1.20, z), 0.33);
                break;
            }
            case Deal.press:
            case Deal.contract: {
                for (let i = 0; i < 3; i++) {
                    this.people[i].m.stand(atDesk(this.time + <f32>i * 2.4));
                    this.stay(this.people[i].m, dt);
                }
                let k = this.shot == Deal.press ? soft(u) : <f32>1;
                this.aim(v3(0.30 - 0.30 * k, 1.60, 6.3 - 0.9 * k), v3(0, 1.62, -0.4), 0.42);
                break;
            }
            case Deal.tunnel: {
                let turn = outward(g);
                let p = mouth(g, 3.6 - 1.35 * t);
                let cos = Mathf.cos(turn);
                let sin = Mathf.sin(turn);
                me.m.advance(dt, p.x + cos * 0.5, p.z - sin * 0.5, turn);
                this.people[1].m.advance(dt, p.x - cos * 0.5, p.z + sin * 0.5, turn);
                let e = mouth(g, -7.4) + v3(cos * (1.6 - 2.0 * u), 1.5, -sin * (1.6 - 2.0 * u));
                this.aim(e, mouth(g, 0.6 - 1.6 * u) + v3(0, 1.40, 0), 0.33);
                break;
            }
            case Deal.wave: {
                me.m.stand(waving(this.time));
                this.stay(me.m, dt);
                let turn = outward(g);
                let e = mouth(g, -7.6 - 0.8 * u) + v3(Mathf.cos(turn) * (0.9 - 0.7 * u), 1.0, -Mathf.sin(turn) * (0.9 - 0.7 * u));
                this.aim(e, v3(me.a.x, 1.45 + 0.4 * u, me.a.z), 0.36);
                break;
            }
            case Deal.above:
            case Deal.cups: {
                me.m.stand(this.shot == Deal.above || t < 2.4 ? waving(this.time) : clapping(this.time));
                this.stay(me.m, dt);
                if (this.shot == Deal.above) {
                    let a = 0.5 - 0.5 * u;
                    this.aim(v3(Mathf.sin(a) * 26, 15 - 7 * soft(u), 36 + Mathf.cos(a) * 26), v3(0, 2.4, 34), 0.40);
                } else {
                    let a = 0.62 - 1.15 * soft(u);
                    this.aim(v3(Mathf.sin(a) * 6.6, 1.35, 36 + Mathf.cos(a) * 6.6), v3(0, 1.30, 35.6), 0.27);
                }
                break;
            }
            case Deal.tifo: {
                me.m.stand(t < 3 ? clapping(this.time) : waving(this.time));
                this.stay(me.m, dt);
                let k = soft(t / 5);
                this.props[0].roll = 0.02 * Mathf.sin(this.time * 0.9);
                this.aim(v3(1.2 - 0.6 * k, 1.9, 11.4 + 0.8 * k), v3(-0.35, 3.3, -3), 0.40);
                break;
            }
            default: break;
        }
    }

    // ---- To the screen ----

    write(gfx: Gfx): void {
        gfx.filming = true;
        gfx.bare = this.bare;
        gfx.whole = this.whole;
        gfx.shadowX = this.shadow.x;
        gfx.shadowZ = this.shadow.z;
        let bits = this.ball.pos.z > -100 ? 1 : 0;
        if (this.team) {
            let v = this.game.view;
            for (let i = 0; i < 22; i++) {
                if (v.seen[i]) {
                    v.actors[i].write(gfx.actors);
                    bits |= 1 << (i + 1);
                }
            }
        }
        for (let i = 0; i < this.who.length; i++) {
            let a = this.people[this.who[i]].a;
            a.write(gfx.actors);
            bits |= 1 << a.slot;
        }
        for (let i = 0; i < this.things.length; i++) {
            let p = this.props[this.things[i]];
            p.write(gfx.actors);
            bits |= 1 << p.slot;
        }
        gfx.shown = bits;
        this.smoke(gfx);
        this.lights(gfx);
    }

    // Flares in the street, in the club's colour.
    private smoke(gfx: Gfx): void {
        if (this.reel != Reel.day || this.shot > Day.low) {
            return;
        }
        let kit = kKits[this.riding];
        let c = kit.shirt;
        let tint = (c & 255) << 16 | (c & 0xFF00) | (c >> 16 & 255);
        for (let i = 0; i < 9; i++) {
            let s: f32 = i % 2 == 0 ? 1 : -1;
            let z = 131 + <f32>i * 9.6;
            let ahead = v3(s * 6.4, 2, z) - this.camera.eye;
            if (ahead.dot(this.camera.forward) < 5) {
                continue;
            }
            for (let j = 0; j < 12; j++) {
                let t = this.time * 0.28 + <f32>j / 12 + <f32>i * 0.37;
                t -= Mathf.floor(t);
                let p = v3(s * (6.4 + <f32>(i % 3) * 0.6) + Mathf.sin(<f32>j * 2.1 + t * 3) * 0.5 * t, 2.1 + t * 5.0, z + t * 1.6 + Mathf.cos(<f32>j * 1.7) * 0.6 * t);
                let a = <u32>(70 * Mathf.sin(t * Mathf.PI));
                gfx.spark(p, 0.30 + 0.65 * t, a << 24 | (j % 3 == 0 ? 0xFFFFFF : tint));
            }
        }
    }

    // Cameras flash at him.
    private lights(gfx: Gfx): void {
        if (this.reel != Reel.deal || this.shot < Deal.arrive || this.shot > Deal.press) {
            return;
        }
        for (let i = 0; i < 9; i++) {
            let beat = this.time * 1.7 + <f32>i * 0.618;
            let n = Mathf.floor(beat);
            let t = beat - n;
            if (t > 0.07) {
                continue;
            }
            let h = Mathf.sin(n * 12.9 + <f32>i * 78.2) * 43758.5;
            h -= Mathf.floor(h);
            let s: f32 = i % 2 == 0 ? 1 : -1;
            let p = this.shot == Deal.press ? v3(s * (0.9 + h), 1.0 + 0.3 * h, 2.6) : v3(s * (2.3 + h * 1.4), 1.55 + 0.25 * h, this.people[0].a.z - 4 + 7 * h);
            gfx.spark(p, 2.35, 0xF0FFFFFF);
        }
    }
}

