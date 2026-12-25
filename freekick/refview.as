// What the officials look like: black kit, the referee's card and whistle, the
// assistants' flags, and the way each signal is given.
import { Vector } from "rive/vector";
import { Actor } from "./actor";
import { inView } from "./arena";
import { Bone, buildBody } from "./body";
import { Camera } from "./camera";
import { Flow } from "./clip";
import { Mover } from "./gait";
import { Gfx, MeshBuffers } from "./gfx";
import { Hair, kHairColors, kHairLights } from "./hair";
import { Kit, Look, Sleeve } from "./kit";
import { Card, Match } from "./match";
import { Mesh, pack } from "./mesh";
import { Crew, Sign } from "./officials";
import { Pose } from "./pose";

export const kFirstRef: i32 = 23; // their slots, after the ball and the players
const kBlack: Kit = new Kit("Referee", 2, 0x2B2B36, 0x2B2B36, 0xF6D23C, 0x22222C, 0x2B2B36, 0xF6D23C, 0xE8402E, 0x16161C, 0xF6D23C);
const kYellowCard: u32 = 0xFFD21F;
const kRedCard: u32 = 0xE21F2B;
const sPaint: i32 = 16;  // the card, or the red of a flag: the palette's inner sleeve
const sGold: i32 = 9;    // the yellow of a flag: the shirt number's colour
const sWhite: i32 = 17;

// A thin board in the plane of x and y, or of z and y.
function slab(m: Mesh, a: Vector, b: Vector, skin: u32, data: u32): void {
    let p: Array<Vector> = [];
    for (let i = 0; i < 8; i++) {
        p.push(Vector.xyz((i & 1) != 0 ? b.x : a.x, (i & 2) != 0 ? b.y : a.y, (i & 4) != 0 ? b.z : a.z));
    }
    m.quad(p[4], p[5], p[7], p[6], skin, data);
    m.quad(p[1], p[0], p[2], p[3], skin, data);
    m.quad(p[5], p[1], p[3], p[7], skin, data);
    m.quad(p[0], p[4], p[6], p[2], skin, data);
    m.quad(p[6], p[7], p[3], p[2], skin, data);
    m.quad(p[0], p[1], p[5], p[4], skin, data);
}

// The stick goes on where the arm ends; the cloth has four fields.
function flag(m: Mesh, side: i32): void {
    let x: f32 = side == 0 ? 0.182 : -0.182;
    let hand = side == 0 ? Bone.handL : Bone.handR;
    let skin = pack(hand, hand, 255, 0);
    m.bar(Vector.xyz(x, 0.84, 0.02), Vector.xyz(x, 0.12, 0.02), 0.014, 6, skin, pack(sWhite, 13, 0, 0));
    for (let i = 0; i < 4; i++) {
        let y = 0.13 + <f32><i32>(i / 2) * 0.17;
        let z = 0.03 + <f32>(i % 2) * 0.21;
        let loose = pack(hand, hand, 255, i % 2 == 0 ? 20 : 90);
        slab(m, Vector.xyz(x - 0.006, y, z), Vector.xyz(x + 0.006, y + 0.17, z + 0.21), loose, pack((i + i / 2) % 2 == 0 ? sPaint : sGold, 14, 0, 0));
    }
}

function whistling(): Flow {
    let on = new Pose().hips(0, 0.02).chest(-0.06, 0.10).head(-0.10).handL(0.02, 0.40, 0.21)
        .armR(0.10, 0.24, 0.50).legL(0.16, 0.12, 0.22).legR(-0.08, 0.12, 0.16);
    return done(new Flow().key(0, new Pose().hips(0, 0.06).chest(0.02).handL(0.12, 0.20, 0.30).armR(0.05, 0.22, 0.5).legL(0.14, 0.12, 0.24).legR(-0.06, 0.12, 0.2))
        .key(0.16, on).key(1, on));
}

function raise(arm: Pose): Flow {
    return done(new Flow().key(0, new Pose().hips(0, 0.06).chest(0.03).armL(0.05, 0.20, 0.4).armR(0.7, 0.3, 1.0).legL(0.12, 0.12, 0.22).legR(-0.05, 0.12, 0.18))
        .key(0.24, arm).key(1, arm));
}

function done(f: Flow): Flow {
    f.finish();
    return f;
}

function still(): Pose {
    return new Pose().hips(0, 0.02).chest(-0.02).head(-0.02).armL(0.04, 0.18, 0.30).legL(0.10, 0.12, 0.16).legR(-0.05, 0.12, 0.12);
}

export class RefView {
    crew: Crew = new Crew();
    actors: Array<Actor> = [];
    movers: Array<Mover> = [];
    seen: StaticArray<bool> = [false, false, false];
    private flows: Array<Flow>;    // of Sign, given with the right hand
    private left: Array<Flow>;
    private was: StaticArray<i32> = [0, 0, 0];
    private hand: StaticArray<i32> = [1, 1, 1]; // which hand has the flag
    private plain: MeshBuffers? = null;
    private carded: MeshBuffers? = null;
    private flags: Array<MeshBuffers> = [];     // left and right, for each assistant

    constructor() {
        let point = raise(still().chest(0, 0.18).armR(1.62, 0.42, 0.06));
        this.flows = [
            whistling(), whistling(), point,
            raise(still().chest(-0.08).head(-0.06).armR(2.92, 0.10, 0.08)),
            raise(still().chest(-0.04).armR(3.02, 0.06, 0.04)),
            raise(still().chest(0, 0, -0.10).armR(0.10, 2.25, 0.04)),
            raise(still().chest(0.02).armR(1.58, 0.05, 0.04)),
            raise(still().chest(0.12).head(0.12).armR(0.78, 0.16, 0.04))];
        this.left = [];
        for (let i = 0; i < this.flows.length; i++) {
            this.left.push(this.flows[i].mirror());
        }
        let skins: Array<u32> = [0xC98A5C, 0xF0BC93, 0x8B5638];
        for (let i = 0; i < 3; i++) {
            let a = new Actor(kFirstRef + i);
            let p = a.palette;
            p[0] = skins[i];
            p[7] = skins[i];
            p[8] = skins[i];
            let hair = i * 2 % kHairColors.length;
            p[6] = kHairColors[hair];
            p[10] = kHairLights[hair];
            kBlack.dress(p);
            a.pattern = <f32>kBlack.pattern;
            a.face = <f32>i;
            this.actors.push(a);
            let m = new Mover(a, <f32>i * 0.9);
            m.stretch = 0.6;
            this.movers.push(m);
        }
    }

    build(): void {
        let cuts: Array<Hair> = [Hair.fade, Hair.curtains, Hair.fade];
        let look = new Look(Sleeve.short);
        let body = new Mesh();
        buildBody(body, cuts[0], false, look);
        whistle(body);
        this.plain = new MeshBuffers(body);
        let hand = pack(Bone.handR, Bone.handR, 255, 0);
        slab(body, Vector.xyz(-0.292, 0.50, 0.020), Vector.xyz(-0.072, 0.80, 0.030), hand, pack(sPaint, 14, 0, 0));
        this.carded = new MeshBuffers(body);
        for (let i = 1; i < 3; i++) {
            for (let side = 0; side < 2; side++) {
                let m = new Mesh();
                buildBody(m, cuts[i], false, look);
                flag(m, side);
                this.flags.push(new MeshBuffers(m));
            }
        }
    }

    cut(m: Match): void {
        this.crew.place(m);
        for (let i = 0; i < 3; i++) {
            this.seen[i] = false;
        }
    }

    advance(dt: f32, m: Match, c: Camera): void {
        this.crew.advance(dt, m);
        for (let i = 0; i < 3; i++) {
            let o = this.crew.men[i];
            let v = this.movers[i];
            if (!inView(c, Vector.xyz(o.x, 0.9, o.z), 2.4)) {
                this.seen[i] = false;
                continue;
            }
            if (!this.seen[i]) {
                this.seen[i] = true;
                this.was[i] = 0;
                v.place(o.x, o.z, o.look, 0);
            }
            if (dt <= 0) {
                continue;
            }
            let sign = <i32>o.sign;
            if (sign != this.was[i]) {
                if (i > 0 && (sign == Sign.out || sign == Sign.up)) {
                    // The flag is in the hand on the side the ball will go.
                    this.hand[i] = (m.dueSide == 0) == (i == 1) ? 1 : 0;
                }
                v.play(sign == 0 ? null : (this.hand[i] == 1 ? this.flows : this.left)[sign], o.age);
                this.was[i] = sign;
            }
            if (i == 0 && m.card != Card.none) {
                // A second yellow is shown first, then the red.
                let red = m.card == Card.red || (m.card == Card.second && m.age > m.cardAt + 0.55);
                this.actors[0].palette[12] = red ? kRedCard : kYellowCard;
            }
            v.advance(dt, o.x, o.z, o.look);
        }
    }

    idle(dt: f32): void {
        for (let i = 0; i < 3; i++) {
            let o = this.crew.men[i];
            if (this.seen[i]) {
                this.movers[i].advance(dt, o.x, o.z, o.look);
            }
        }
    }

    // Which body each has now, and their bones; `bits` says who is drawn.
    write(gfx: Gfx, bits: u32): void {
        gfx.crew[kFirstRef] = this.crew.men[0].sign == Sign.card ? this.carded : this.plain;
        for (let i = 0; i < 3; i++) {
            if (i > 0) {
                gfx.crew[kFirstRef + i] = this.flags[(i - 1) * 2 + this.hand[i]];
            }
            if ((bits >> <u32>(kFirstRef + i) & 1) != 0) {
                this.actors[i].write(gfx.actors);
            }
        }
    }
}

// In his left hand.
function whistle(m: Mesh): void {
    let hand = pack(Bone.handL, Bone.handL, 255, 0);
    m.egg(Vector.xyz(0.166, 0.752, 0.050), 0.022, 0.026, 0.026, 8, 6, hand, pack(sGold, 13, 0, 0));
}
