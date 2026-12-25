// What a match looks like: twenty-two bodies that follow match.as, the camera
// over the play and the film of a goal.
import { Vector } from "rive/vector";
import { Actor } from "./actor";
import { inView } from "./arena";
import { kHips } from "./body";
import { Camera } from "./camera";
import { Cast, Mood } from "./cast";
import { Cine } from "./cine";
import { Flow, ease } from "./clip";
import { Mover, wrap } from "./gait";
import { Hair, kHairColors, kHairLights } from "./hair";
import { Kit, kAway, kKeeperKit, kKits } from "./kit";
import { RefView, kFirstRef } from "./refview";
import { Player, playerOf } from "./roster";
import { Card, Deed, Man, Match, Restart, Stage, kLong, kMen, kNumbers, kWide, up } from "./match";
import { fall, mirrored, skillFlows, stumble, tackleFlows } from "./moves";
import { clampf, kBallRadius } from "./physics";
import { P, Pose } from "./pose";

// Bodies shared by the twenty-two: a haircut and a way to dress each.
export const kBodies: i32 = 10;
const kSkins: Array<u32> = [0xD8996B, 0xB9784E, 0xF0BC93, 0x8B5638, 0xE2A778, 0xEBB288, 0x6E4631, 0xC98A5C];
const kBoots: Array<u32> = [0xF0593A, 0xFFC93C, 0xF6F3EA, 0x2B2F52, 0x1F9E98, 0xFAF8F2];
// The keepers of the two sides must not look like either team.
const kOtherKeeper: Kit = new Kit("Keeper", 3, 0x5CC46A, 0x5CC46A, 0x23402E, 0x23402E, 0x5CC46A, 0x23402E, 0x23402E, 0xFAF8F2, 0xFFF6DF);

// How far apart two shirts look.
function apart(a: u32, b: u32): i32 {
    let far = 0;
    for (let s = 0; s < 24; s += 8) {
        far += abs(<i32>(a >> s & 255) - <i32>(b >> s & 255));
    }
    return far;
}

export function alike(a: i32, b: i32): bool { return apart(kKits[a].shirt, kKits[b].shirt) <= 270; }

// The next club that cannot be mistaken for `kit`.
export function rival(kit: i32, after: i32): i32 {
    for (let i = 1; i < kKits.length; i++) {
        let k = (after + i) % kKits.length;
        if (k != kit && (k != 0 || kit == 0) && apart(kKits[k].shirt, kKits[kit].shirt) > 270) {
            return k;
        }
    }
    return kit == 0 ? 5 : 0;
}

function low(pitch: f32): Pose {
    return new Pose().hips(0, pitch).chest(0.12).head(-0.15);
}

function done(f: Flow): Flow {
    f.finish();
    return f;
}

function passing(): Flow { // the inside of the right foot, at 0.13
    return done(new Flow()
        .key(0, new Pose().hips(0, 0.08, -0.25).chest(0.10, 0.10).head(0.28).armL(0.20, 0.60, 0.5).armR(-0.35, 0.50, 0.7).legL(0.30, 0.06, 0.45).legR(-0.62, 0.12, 0.85, -0.1))
        .key(0.13, new Pose().hips(0, 0.06, -0.42).chest(0.14, 0.10).head(0.30).armL(-0.05, 0.85, 0.4).armR(-0.20, 0.70, 0.5).legL(0.08, 0.06, 0.34).legR(0.42, 0.26, 0.24, 0.10))
        .key(0.28, new Pose().hips(0, 0.06, -0.12).chest(0.12, 0.18).head(0.10).armL(-0.45, 0.75, 0.6).armR(0.25, 0.55, 0.6).legL(-0.16, 0.05, 0.24).legR(0.84, 0.10, 0.22, 0.08))
        .key(0.50, new Pose().hips(0, 0.10).chest(0.10).head(-0.02).armL(-0.10, 0.35, 0.7).armR(0.10, 0.35, 0.7).legL(-0.10, 0.08, 0.36).legR(0.45, 0.08, 0.50)));
}

function shooting(): Flow { // at 0.20
    return done(new Flow()
        .key(0, new Pose().hips(0, 0.02, -0.30).chest(0.02, -0.10).head(0.30).armL(0.40, 0.90, 0.5).armR(-0.55, 0.50, 0.7).legL(0.55, 0.05, 0.40).legR(-0.80, 0.10, 1.10, -0.6))
        .key(0.10, new Pose().hips(0, -0.06, -0.55).set(P.roll, 0.20).chest(-0.02, -0.26).head(0.42, 0.2).armL(0.50, 1.40, 0.35).armR(-0.70, 0.75, 0.6).legL(0.40, 0.05, 0.36).legR(-1.00, 0.12, 1.75, -0.8))
        .key(0.20, new Pose().hips(0, 0.02, -0.18).set(P.roll, 0.24).chest(0.22, 0.02).head(0.42).armL(-0.08, 1.35, 0.40).armR(-0.18, 0.95, 0.5).legL(0.08, 0.05, 0.34).legR(0.48, 0.06, 0.32, -0.5))
        .key(0.34, new Pose().hips(0, 0.02, 0.22).set(P.roll, 0.14).chest(0.26, 0.26).head(0.14).armL(-0.58, 0.95, 0.65).armR(0.42, 0.85, 0.55).legL(-0.18, 0.05, 0.18, -0.3).legR(1.35, -0.12, 0.20, -0.3))
        .key(0.52, new Pose().hips(0, 0.08, 0.14).chest(0.18, 0.14).head(-0.04).armL(-0.32, 0.62, 0.80).armR(0.24, 0.60, 0.75).legL(-0.22, 0.05, 0.30, -0.2).legR(0.72, 0.00, 0.60))
        .key(0.75, low(0.14).armL(0.05, 0.40, 0.8).armR(0, 0.40, 0.8).legL(0.10, 0.10, 0.36).legR(0.12, 0.10, 0.34)));
}

function heading(): Flow {
    return done(new Flow()
        .key(0, new Pose().hips(0, -0.14).chest(-0.34).head(-0.20).armL(0.55, 0.80, 1.1).armR(0.55, 0.80, 1.1).legL(-0.20, 0.10, 0.80, -0.4).legR(-0.30, 0.10, 0.95, -0.4))
        .key(0.10, new Pose().hips(0, 0.20).chest(0.42).head(0.30).armL(-0.60, 0.70, 1.0).armR(-0.60, 0.70, 1.0).legL(0.30, 0.10, 0.50, -0.4).legR(0.15, 0.10, 0.60, -0.4))
        .key(0.55, low(0.22).armL(0.10, 0.45, 0.8).armR(0.10, 0.45, 0.8).legL(0.40, 0.14, 0.70).legR(0.34, 0.14, 0.62)));
}

function tossing(): Flow { // both hands over the head, gone at 0.26
    return done(new Flow()
        .key(0, new Pose().hips(0, -0.04).chest(-0.10).head(-0.08).armL(2.7, 0.10, 0.75, -0.3).armR(2.7, 0.10, 0.75, -0.3).legL(0.30, 0.08, 0.30).legR(-0.25, 0.08, 0.40, -0.3))
        .key(0.14, new Pose().hips(0, -0.16).chest(-0.32).head(-0.16).armL(3.0, 0.10, 1.35, -0.3).armR(3.0, 0.10, 1.35, -0.3).legL(0.36, 0.08, 0.42).legR(-0.35, 0.08, 0.55, -0.4))
        .key(0.27, new Pose().hips(0, 0.12).chest(0.30).head(0.02).armL(2.1, 0.10, 0.20, -0.2).armR(2.1, 0.10, 0.20, -0.2).legL(0.42, 0.08, 0.50).legR(-0.42, 0.08, 0.30, -0.5))
        .key(0.62, low(0.10).armL(0.30, 0.30, 0.5).armR(0.30, 0.30, 0.5).legL(0.24, 0.10, 0.36).legR(-0.08, 0.10, 0.26)));
}

function flat(): Pose { // the keeper in the air, his left side underneath
    return new Pose().hips(0, 0.05, 0.12).chest(-0.05).head(-0.10)
        .armL(2.9, 0.12, 0.05).armR(2.8, 0.05, 0.15).legL(0.30, 0.10, 0.85, -0.5).legR(-0.12, 0.28, 0.20, -0.5);
}

function leaping(): Flow { // up for a header, met at 0.34
    return done(new Flow()
        .key(0, new Pose().hips(0, 0.16, -0.05).chest(0.16).head(-0.30).armL(-0.55, 0.40, 0.7).armR(-0.55, 0.40, 0.7).legL(0.42, 0.10, 0.80).legR(0.30, 0.10, 0.72))
        .key(0.12, new Pose().hips(0, 0.00).chest(-0.10).head(-0.34).armL(0.75, 0.70, 0.9).armR(0.75, 0.70, 0.9).legL(0.05, 0.08, 0.25, -0.5).legR(0.40, 0.10, 0.85, -0.4))
        .key(0.27, new Pose().hips(0, -0.18).chest(-0.40).head(-0.30).armL(0.45, 1.05, 1.0).armR(0.45, 1.05, 1.0).legL(-0.25, 0.10, 0.85, -0.5).legR(-0.35, 0.12, 1.05, -0.5))
        .key(0.36, new Pose().hips(0, 0.22).chest(0.40).head(0.34).armL(-0.55, 0.85, 1.0).armR(-0.55, 0.85, 1.0).legL(0.30, 0.10, 0.50, -0.5).legR(0.16, 0.12, 0.60, -0.5))
        .key(0.52, new Pose().hips(0, 0.20).chest(0.28).head(0.05).armL(-0.10, 0.75, 0.7).armR(-0.10, 0.75, 0.7).legL(0.25, 0.10, 0.40, -0.2).legR(0.18, 0.12, 0.45, -0.2))
        .key(0.70, low(0.20).armL(0.10, 0.50, 0.7).armR(0.10, 0.50, 0.7).legL(0.52, 0.12, 0.95).legR(0.46, 0.12, 0.88))
        .key(1.0, low(0.10).armL(0.05, 0.30, 0.6).armR(0.05, 0.30, 0.6).legL(0.16, 0.10, 0.30).legR(0.10, 0.10, 0.26)));
}

export class MatchView {
    swapped: bool = false;     // the sides have changed places: yours is side 1
    fixed: Camera? = null;     // a set piece has a camera of its own
    stareX: f32 = 0;           // and looks there
    stareZ: f32 = 0;
    match: Match;
    cast: Cast;
    actors: Array<Actor> = [];
    movers: Array<Mover> = [];
    camera: Camera = new Camera();
    cine: Cine = new Cine();
    kits: StaticArray<i32> = [0, 5];
    away: i32 = -1;            // the club in its other shirt, if one is
    seen: StaticArray<bool> = new StaticArray<bool>(kMen);
    party: i32 = -1;           // seconds into the film of a goal, below 0 for none
    filming: bool = false;
    zoom: f32 = 0;             // 0 to 1: nearer for the best moments
    refs: RefView = new RefView();
    close: f32 = 0;            // 0 to 1: down on the grass with an official
    private closeX: f32 = 0;
    private closeZ: f32 = 0;
    private was: StaticArray<i32> = new StaticArray<i32>(kMen);
    private wasAge: StaticArray<f32> = new StaticArray<f32>(kMen);
    private pass: Array<Flow>;
    private shot: Array<Flow>;
    private nod: Flow = heading();
    private leap: Flow = leaping();
    private toss: Flow = tossing();
    private slide: Array<Flow>;
    private poke: Array<Flow>;
    private trip: Array<Flow>;
    private drop: Array<Flow>;
    private skills: Array<Array<Flow>>;
    private dive: Pose = flat();
    private mix: Pose = new Pose();
    private aimX: f32 = 0;
    private aimZ: f32 = kLong * 0.5;
    private fresh: bool = true;

    constructor(match: Match, cast: Cast) {
        this.match = match;
        this.cast = cast;
        this.camera.reach(4, 130);
        this.cine.camera.reach(1.2, 130);
        this.pass = pair(passing());
        this.shot = pair(shooting());
        let tackles = tackleFlows();
        this.slide = pair(tackles[5]);
        this.poke = pair(tackles[1]);
        this.trip = pair(stumble());
        this.drop = pair(fall());
        let skills = skillFlows();
        this.skills = [skills, mirrored(skills)];
        for (let i = 0; i < kMen; i++) {
            let a = new Actor(i + 1);
            this.actors.push(a);
            let m = new Mover(a, <f32>i * 0.37);
            m.stretch = 0.75;
            this.movers.push(m);
        }
    }

    // The real player he is, if his team has any.
    player(i: i32): Player? {
        let self = this.cast.self;
        return self != null && i == this.mine ? self : playerOf(this.kits[i / 11], i % 11);
    }

    // What a side has on.
    kit(side: i32): Kit {
        let k = this.kits[side];
        return k == this.away ? kAway[k] : kKits[k];
    }

    nameOf(i: i32): string {
        let p = this.player(i);
        return p != null ? p.name : "";
    }

    // The one you dressed in the locker.
    get mine(): i32 { return this.cast.star + (this.swapped ? 11 : 0); }

    // Which body a man has, for a team without real players. Your number ten
    // looks like the kicker you dressed.
    body(i: i32): i32 {
        let n = i % 11;
        if (n == 0) {
            return 5;
        }
        if (i == this.mine) {
            return 0;
        }
        if (this.swapped) {
            i = (i + 11) % 22;
        }
        let k = (i * 3 + i / 11) % 8;
        return k < 4 ? k + 1 : k + 2;
    }

    dress(kit: i32, other: i32): void {
        this.kits[0] = kit;
        this.kits[1] = other;
        for (let i = 0; i < kMen; i++) {
            let a = this.actors[i];
            let p = a.palette;
            let b = this.body(i);
            let skin = kSkins[(i * 5 + 2) % kSkins.length];
            a.size = 1;
            if (i == this.mine) {
                for (let c = 0; c < p.length; c++) {
                    p[c] = this.cast.me.palette[c];
                }
                a.face = 1;
            } else {
                p[0] = skin;
                p[7] = skin;
                p[8] = skin;
                let hair = (i * 7 + 3) % kHairColors.length;
                hair = i % 3 == 0 ? hair : <i32>kCutOf[b];
                p[6] = kHairColors[hair];
                p[10] = kHairLights[hair];
                a.face = <f32>((i * 3 + 1) % 4);
            }
            let k = i % 11 == 0 ? ((i == 0) != this.swapped ? kKeeperKit : kOtherKeeper) : this.kit(i / 11);
            k.dress(p);
            a.pattern = <f32>k.pattern;
            if (i % 11 == 0) {
                p[7] = 0xF6F3EA;
            } else {
                p[5] = kBoots[(i * 5 + 1) % kBoots.length];
            }
            // Your own man keeps his number, and who had it takes his.
            let ten = this.cast.me.number;
            let plain = <f32>kNumbers[i % 11];
            a.number = i == this.mine ? ten : (i < 11) != this.swapped && plain == ten ? <f32>kNumbers[this.mine % 11] : plain;
            let real = this.player(i);
            if (real != null) {
                real.paint(a);
                if (i % 11 == 0) {
                    p[7] = 0xF6F3EA; // gloves
                }
            }
        }
    }

    // Everybody jumps to where he is now.
    cut(): void {
        for (let i = 0; i < kMen; i++) {
            let m = this.match.men[i];
            this.movers[i].place(m.x, m.z, m.look, 0);
            this.was[i] = 0;
            this.seen[i] = true;
        }
        this.fresh = true;
        this.filming = false;
        this.close = 0;
        this.refs.cut(this.match);
        this.cast.held = false;
        this.cine.advance(0.01, -1, this.cast.party, Vector.xyz(0, 0, 0), this.camera);
    }

    advance(dt: f32): void {
        let m = this.match;
        this.follow(dt);
        for (let i = 0; i < kMen; i++) {
            if (this.filming && i == m.scorer) {
                continue;
            }
            let man = m.men[i];
            let near = inView(this.filming ? this.cine.camera : this.camera, Vector.xyz(man.x, 0.9, man.z), 2.2);
            if (!near || man.gone) {
                this.seen[i] = false;
                continue;
            }
            if (!this.seen[i]) {
                this.seen[i] = true;
                this.was[i] = 0;
                this.movers[i].place(man.x, man.z, man.look, 0);
            }
            if (dt > 0) {
                this.body2(i, man, dt);
            }
        }
        this.refs.advance(dt, m, this.filming ? this.cine.camera : this.camera);
        this.film(dt);
    }

    private body2(i: i32, man: Man, dt: f32): void {
        let v = this.movers[i];
        let a = this.actors[i];
        let deed = <i32>man.deed;
        if (deed != this.was[i] || man.age < this.wasAge[i]) {
            this.act(i, man, v);
        }
        this.was[i] = deed;
        this.wasAge[i] = man.age;
        let f = man.right ? 0 : 1;
        a.reach = 0;
        a.lift = 0;
        if (man.deed == Deed.dive) {
            this.fly(man, a, dt);
            return;
        }
        if (!a.grounded) {
            v.place(man.x, man.z, man.look, 1);
        }
        if (man.deed == Deed.skill) {
            v.seek(Mathf.min(man.age / man.long, 1));
        } else if (man.deed == Deed.head) {
            if (man.air > 0) {
                // Off the ground before the ball is there, highest when it is.
                let u = clampf((man.age - 0.08) / 0.56, 0, 1);
                a.lift = 0.56 * 4 * u * (1 - u);
            } else {
                let u = clampf(man.age / 0.42, 0, 1);
                a.lift = 0.34 * Mathf.sin((0.35 + 0.65 * u) * Mathf.PI);
            }
        }
        let m = this.match;
        // Hands on the ball: at the chest, or over the head for a throw-in.
        if (m.hands && man === m.owner) {
            let throwing = m.restart == Restart.throwIn;
            let sin = Mathf.sin(a.facing);
            let cos = Mathf.cos(a.facing);
            if (man.deed == Deed.none || man.deed == Deed.take) {
                a.reach = 1;
                a.reachAt = throwing ? Vector.xyz(man.x + sin * 0.05, 1.98, man.z + cos * 0.05) : Vector.xyz(man.x + sin * 0.30, 1.10, man.z + cos * 0.30);
                a.reachGap = 0.115;
            }
            m.ball.pos = throwing || man.deed == Deed.toss ? Vector.xyz(man.x + sin * 0.10, 2.0, man.z + cos * 0.10) : Vector.xyz(man.x + sin * 0.34, 1.10, man.z + cos * 0.34);
        } else if (man.keeper && m.stage == Stage.play && man.deed == Deed.none && !m.hands) {
            // He gets ready when they come near, and reaches for a ball at him.
            let b = m.ball.pos;
            let gap = (b - Vector.xyz(man.x, 1, man.z)).length();
            if (m.owner == null && gap < 2.2 && m.last !== man) {
                a.reach = ease((2.2 - gap) / 1.2);
                a.reachAt = Vector.xyz(b.x, Mathf.max(b.y, 0.15), b.z);
                a.reachGap = 0.10;
            }
        }
        let foe = m.owner;
        let close = foe != null && foe.side != man.side && m.restart == Restart.none ? foe.gap(man.x, man.z) : 99;
        v.guard = man.deed == Deed.none && (man.keeper ? up(man.side, m.ball.pos.z) < 30 && !m.hands : close < 3.4) ? 1 : 0;
        v.groove = man === m.owner && !m.hands && man.deed == Deed.none && man.speed < 2.6 && m.restart == Restart.none ? 1 : 0;
        v.advance(dt, man.x, man.z, man.look);
        if (f < 0) {
            return;
        }
    }

    // Starts the movement that goes with what he does.
    private act(i: i32, man: Man, v: Mover): void {
        let f = man.right ? 0 : 1;
        switch (man.deed) {
            case Deed.pass: v.play(this.pass[f]); break;
            case Deed.loft:
            case Deed.shoot: v.play(this.shot[f]); break;
            case Deed.head: v.play(man.air > 0 ? this.leap : this.nod); break;
            case Deed.toss: v.play(this.toss); break;
            case Deed.slide: v.play(this.slide[f]); break;
            case Deed.tackle: v.play(this.poke[f]); break;
            case Deed.stumble: v.play(this.trip[f]); break;
            case Deed.fall: v.play(this.drop[f]); break;
            case Deed.skill: v.play(this.skills[f][<i32>man.skill]); break;
            default: v.play(null); break;
        }
    }

    // The keeper off his feet: up and across, down on his side, and up again.
    private fly(man: Man, a: Actor, dt: f32): void {
        let m = this.match;
        let t = man.age;
        let side: f32 = man.aimX > man.x || (man.done && a.tilt > 0) ? 1 : -1;
        if (man.done && a.tilt != 0) {
            side = a.tilt > 0 ? 1 : -1;
        }
        let high = clampf((man.aimY - 0.2) / 2.0, 0, 1);
        let lean = 1.50 - 0.72 * high;
        let hip = clampf(man.aimY - Mathf.cos(lean) * 0.9, 0.28, 1.25);
        let air: f32 = 0.40;
        let up1 = ease(t / 0.24);
        let y: f32 = 0.74;
        if (t < air) {
            y = 0.74 + (hip - 0.74) * ease(t / air);
        } else {
            y = Mathf.max(hip - 4.5 * (t - air) * (t - air), 0.19);
        }
        let rise = ease((t - 1.15) / 0.55);
        let down = ease((t - air) / 0.22);
        // His own left is under him when he goes that way.
        this.mix.copy(this.dive);
        let left = (side > 0) == (Mathf.cos(man.look) > 0);
        if (!left) {
            this.mix.mirror();
        }
        let v = this.mix.v;
        v[P.kneeL] += 0.25 * down;
        v[P.kneeR] += 0.25 * down;
        if (rise > 0) {
            this.mix.blend(kUp, rise);
        }
        a.pose.blend(this.mix, Mathf.min(1, 0.2 + t * 6));
        a.grounded = false;
        a.x = man.x;
        a.z = man.z;
        a.facing += wrap(man.look - a.facing) * Mathf.min(1, dt * 14);
        let over = lean + (1.52 - lean) * down;
        a.tilt = side * (0.25 + (over - 0.25) * up1) * (1 - rise);
        a.lift = (y - kHips) * (1 - rise) + rise * -0.10;
        let b = m.ball.pos;
        let mine = m.hands && m.owner === man;
        if (mine) {
            a.reach = 1;
            let head = Vector.xyz(a.x + side * Mathf.sin(over) * 0.75 * (1 - rise), Mathf.max(kHips + a.lift + Mathf.cos(over) * 0.6 * (1 - rise) + rise * 0.25, 0.14), a.z + Mathf.cos(man.look) * 0.30);
            a.reachAt = t < air + 0.1 ? b : Vector.lerp(a.reachAt, head, Mathf.min(1, dt * 8));
            a.reachGap = 0.11;
        } else if (!man.done || t < air + 0.1) {
            let near = clampf(1 - (b - Vector.xyz(man.aimX, man.aimY, man.z)).length() / 5, 0, 1);
            a.reach = ease(t / 0.2);
            a.reachAt = Vector.xyz(man.aimX + (b.x - man.aimX) * near * 0.8, Mathf.max(man.aimY + (b.y - man.aimY) * near * 0.8, 0.12), man.z + Mathf.cos(man.look) * 0.08);
            a.reachGap = 0.09;
        }
        a.solve(dt);
        if (mine) {
            let mid = (a.palm(0) + a.palm(1)) * 0.5;
            m.ball.pos = Vector.xyz(mid.x, Mathf.max(mid.y, kBallRadius), mid.z + Mathf.cos(man.look) * 0.05);
        }
    }

    // ---- The camera ----

    // High over your own side, looking up the pitch.
    private follow(dt: f32): void {
        let own = this.fixed;
        if (own != null) {
            this.camera.view(own.eye, own.forward, 1 / own.lens);
            this.aimX = this.stareX;
            this.aimZ = this.stareZ;
            this.close = 0;
            this.zoom = 0;
            this.fresh = true;
            return;
        }
        let m = this.match;
        let b = m.ball.pos;
        let o = m.owner;
        let x = clampf(b.x, -kWide - 1, kWide + 1);
        let z = clampf(b.z, 0, kLong);
        if (o != null && m.restart == Restart.none) {
            x = o.x + o.vx * 0.35;
            z = o.z + o.vz * 0.45;
        } else if (o == null) {
            x += clampf(m.ball.vel.x * 0.16, -4, 4);
            z += clampf(m.ball.vel.z * 0.16, -4, 4);
        }
        if (m.stage == Stage.dead && m.age > 0.6) {
            x = m.dueX;
            z = m.dueZ;
        }
        z = clampf(z, 1, kLong - 4);
        // Near the goal you attack it comes closer, but not out on the wings,
        // where it turns towards the middle instead.
        let near = clampf(1 - (z - 6) / 16, 0, 1);
        x -= clampf(x * 0.22, -3, 3) * near;
        near *= clampf(1.5 - Mathf.abs(x) / 8, 0, 1);
        let k: f32 = this.fresh ? <f32>1 : 1 - Mathf.exp(-dt * 3.4);
        this.fresh = false;
        this.aimX += (x - this.aimX) * k;
        this.aimZ += (z - this.aimZ) * k;
        this.zoom += (near - this.zoom) * k * 0.7;
        // Down to the assistant with his flag up, or to the referee with a card.
        let call = m.stage == Stage.dead;
        let flag = call && m.offside && m.age > 0.30 && m.age < 1.95;
        let card = call && m.card != Card.none && m.age > m.cardAt - 0.9 && m.age < m.cardAt + 1.45;
        if (flag || card) {
            let who = this.refs.crew.men[card ? 0 : m.dueSide == 1 ? 1 : 2];
            let cx = card ? m.meetX - m.meetSide * 0.6 : who.x - (who.x > 0 ? <f32>0.35 : -0.35);
            let cz = card ? who.z + 0.4 : who.z;
            if (this.close < 0.02) {
                this.closeX = cx;
                this.closeZ = cz;
            }
            let q = 1 - Mathf.exp(-dt * 6);
            this.closeX += (cx - this.closeX) * q;
            this.closeZ += (cz - this.closeZ) * q;
        }
        this.close = clampf(this.close + (flag || card ? dt * 2.6 : -dt * 2.2), 0, 1);
        let c = this.camera;
        let aspect = c.width / c.height;
        let half = 0.43 * Mathf.max(1, Mathf.pow(0.462 / aspect, 0.4));
        let back = 18.6 - 3.4 * this.zoom;
        let tall = 15.8 - 4.4 * this.zoom;
        let eye = Vector.xyz(this.aimX * 0.80, tall, this.aimZ + back);
        let aim = Vector.xyz(this.aimX * 0.94, 0.4, this.aimZ - 3.0 - 1.0 * this.zoom);
        if (this.close > 0) {
            let n = ease(this.close);
            // The assistant is seen from the grass, not from the stands.
            let to = Vector.xyz(this.closeX, 1.45, this.closeZ);
            let by = Vector.xyz(this.closeX - (m.offside ? (this.closeX > 0 ? <f32>3.4 : -3.4) : 0), 2.6, this.closeZ + (m.offside ? <f32>6.4 : 7.2));
            eye = Vector.lerp(eye, by, n);
            aim = Vector.lerp(aim, to, n);
            half += (0.40 * Mathf.max(1, Mathf.pow(0.462 / aspect, 0.4)) - half) * n;
        }
        c.view(eye, (aim - eye).normalized(), half);
    }

    // How clearly the offside line is drawn.
    get line(): f32 {
        let m = this.match;
        return m.offside && m.stage == Stage.dead ? clampf(m.age * 1.4, 0, 1) * clampf((m.hold - 0.1 - m.age) * 2, 0, 1) : 0;
    }

    // The film of a goal; the scorer is handed to the cast for it.
    private film(dt: f32): void {
        let m = this.match;
        let cast = this.cast;
        if (m.stage == Stage.goal && m.age > 0.55 && !this.filming && m.scorer >= 0 && m.scored == 0 && !m.ownGoal && !this.swapped) {
            this.filming = true;
            let a = this.actors[m.scorer];
            a.reach = 0;
            a.tilt = 0;
            a.lift = 0;
            a.grounded = true;
            if (!this.seen[m.scorer]) {
                this.movers[m.scorer].place(a.x, a.z, a.facing, 0);
                this.seen[m.scorer] = true;
            }
            cast.reset(false);
            cast.kicker = a;
            cast.open = true;
            cast.since = -100;
            a.springy = 24;
            cast.feel(Mood.goal);
        }
        if (!this.filming) {
            this.cine.advance(dt, -1, cast.party, Vector.xyz(this.aimX, 0, this.aimZ), this.camera);
            return;
        }
        let k = this.actors[m.scorer];
        cast.advance(dt, true, m.ball, 0);
        // His friends follow him where the dance takes him.
        m.men[m.scorer].x = k.x;
        m.men[m.scorer].z = k.z;
        this.cine.advance(dt, cast.partyAge, cast.party, Vector.xyz(k.x, k.lift, k.z), this.camera);
    }

    // The film is over.
    get filmed(): bool {
        return this.filming && this.cast.partyAge > this.cast.party.long;
    }

    // Everybody breathes and nothing moves on.
    idle(dt: f32): void {
        this.refs.idle(dt);
        for (let i = 0; i < kMen; i++) {
            let man = this.match.men[i];
            if (this.seen[i] && !man.busy) {
                let a = this.actors[i];
                a.reach = 0;
                this.movers[i].groove = 0;
                this.movers[i].advance(dt, man.x, man.z, man.look);
            }
        }
    }

    // Which of them to draw, a bit for each slot; nobody right at the lens.
    get shown(): u32 {
        let c = this.cine.camera;
        let bits: u32 = 1;
        let s = this.match.scorer;
        let hero = this.filming ? (Vector.xyz(this.actors[s].x, 1.2, this.actors[s].z) - c.eye).dot(c.forward) : 0;
        for (let i = 0; i < kMen; i++) {
            let a = this.actors[i];
            let d = Vector.xyz(a.x, 1.2, a.z) - c.eye;
            if (this.filming && i != s) {
                // The scorer has the film to himself; his friends stay behind him.
                let mate = i / 11 == s / 11 && i % 11 != 0;
                if (d.dot(c.forward) < hero + 1.2 || (!mate && Mathf.abs(a.x - this.actors[s].x) + Mathf.abs(a.z - this.actors[s].z) < 7)) {
                    continue;
                }
            }
            if (this.seen[i] && (d.length() > 3 || i == this.match.scorer) && inView(c, Vector.xyz(a.x, 0.9, a.z), 1.6)) {
                bits |= <u32>1 << <u32>(i + 1);
            }
        }
        for (let i = 0; i < 3; i++) {
            let a = this.refs.actors[i];
            let d = Vector.xyz(a.x, 1.2, a.z) - c.eye;
            if (this.refs.seen[i] && d.length() > (this.fixed != null ? <f32>16 : 3) && inView(c, Vector.xyz(a.x, 0.9, a.z), 1.8) && (!this.filming || d.dot(c.forward) > hero + 7)) {
                bits |= <u32>1 << <u32>(kFirstRef + i);
            }
        }
        return bits;
    }

    // Where the shadows are needed.
    get focusX(): f32 {
        let x = clampf(this.aimX * 0.9, -14, 14);
        return this.filming ? this.actors[this.match.scorer].x : x + (this.closeX - x) * ease(this.close);
    }

    get focusZ(): f32 {
        return this.filming ? this.actors[this.match.scorer].z : this.aimZ - 5 + (this.closeZ - this.aimZ + 3) * ease(this.close);
    }

    get focus(): f32 {
        let far = (Vector.xyz(this.aimX, 0, this.aimZ) - this.camera.eye).length() + 9;
        return this.filming ? this.cine.focus : far + (11 - far) * ease(this.close);
    }

    // Leaves the cast as the other scenes want it.
    release(): void {
        this.filming = false;
        this.cast.kicker = this.cast.me;
    }
}

const kUp: Pose = new Pose().hips(0, 0.34).chest(0.18).head(-0.30)
    .armL(0.55, 0.62, 0.95, 0.35).armR(0.55, 0.62, 0.95, 0.35).legL(0.72, 0.30, 0.95).legR(0.72, 0.30, 0.95);
// The cuts of the shared bodies, the kicker's own first.
export const kCutOf: Array<Hair> = [
    Hair.fade, Hair.afro, Hair.curtains, Hair.hawk, Hair.locs, Hair.tail, Hair.fade, <Hair>6, <Hair>7, <Hair>9];

function pair(f: Flow): Array<Flow> {
    return [f, f.mirror()];
}
