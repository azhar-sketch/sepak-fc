// A whole match on the screen: match.as plays it, matchview.as shows it,
// pilot.as takes the finger, matchhud.as writes on top.
import { Vector } from "rive/vector";
import { kBodies, kCutOf, MatchView } from "./matchview";
import { buildBody } from "./body";
import { Camera } from "./camera";
import { Cast } from "./cast";
import { Fx } from "./fx";
import { Ghosts } from "./ghost";
import { Gfx, MeshBuffers } from "./gfx";
import { Hud, kCoral, kTeal } from "./hud";
import { Look, Sleeve, Socks, Wrap, kKits } from "./kit";
import { Card, Chance, Deed, Match, Stage, What, kLong, turnRound, up } from "./match";
import { rival } from "./matchview";
import { Mesh } from "./mesh";
import { Net } from "./net";
import { Pilot } from "./pilot";
import { kRosters } from "./roster";
import { Sound } from "./sound";
import { Ball, Shot, clampf } from "./physics";

const kGold: u32 = 0xFFF2A21E;
const kHalfTime: f32 = 4.5; // seconds of rest

export class Game {
    match: Match;
    view: MatchView;
    pilot: Pilot;
    net: Net = new Net();      // of the goal you defend; the other one is the scene's
    paused: bool = false;
    fresh: bool = true;        // nothing has been played yet
    flash: f32 = 0;            // for the scene to take
    burst: bool = false;
    shotAt: Vector = Vector.xyz(0, 0, 0);
    shot: i32 = 0;
    tracing: bool = false;     // the ball leaves a streak
    sound: Sound? = null;
    private shooter: i32 = -1; // the side whose shot is still in the air
    papered: bool = false;
    private next: bool = false; // the wipe hides what comes next
    private other: i32 = 4;
    private built: bool = false;
    private shared: Array<MeshBuffers?> = [null]; // for a team without real players
    private real: Array<MeshBuffers?> = [];       // eleven for each of kKits
    private mirror: Ball = new Ball();
    private follow: i32 = -1;   // whose shapes stay behind
    private games: u32 = 0;

    constructor(public cast: Cast) {
        this.match = new Match(1);
        this.view = new MatchView(this.match, cast);
        this.pilot = new Pilot(this.match);
    }

    get camera(): Camera { return this.view.cine.camera; }
    get playing(): bool { return !this.paused && this.match.stage != Stage.ready; }

    resize(width: f32, height: f32): void {
        this.view.camera.resize(width, height);
        this.view.cine.camera.resize(width, height);
        this.pilot.k = clampf(Mathf.min(width / 390, height / 700), 0.7, 1.35);
    }

    // The bodies they share, made when a match is first shown.
    private build(gfx: Gfx): void {
        if (this.built) {
            return;
        }
        this.built = true;
        gfx.farNet = this.net;
        let looks: Array<Look> = [
            new Look(), new Look(Sleeve.long), new Look(Sleeve.short, Wrap.left, Socks.medium), new Look(Sleeve.short, Wrap.none, Socks.short),
            new Look(Sleeve.inner), new Look(Sleeve.long), new Look(Sleeve.short, Wrap.both), new Look(Sleeve.inner, Wrap.none, Socks.medium),
            new Look(Sleeve.long, Wrap.right), new Look()];
        let shared = this.shared;
        for (let b = 1; b < kBodies; b++) {
            let m = new Mesh();
            buildBody(m, kCutOf[b], b == 5, looks[b]);
            shared.push(new MeshBuffers(m));
        }
        this.view.refs.build();
        for (let i = 0; i < kRosters.length * 11; i++) {
            this.real.push(null);
        }
    }

    // The body of a real player, made the first time his club comes on.
    private bodyOf(club: i32, n: i32): MeshBuffers {
        let at = club * 11 + n;
        let have = this.real[at];
        if (have != null) {
            return have;
        }
        let p = kRosters[club][n];
        let m = new Mesh();
        buildBody(m, p.cut, n == 0, n == 0 ? new Look(Sleeve.long) : p.look, p.shape);
        let made = new MeshBuffers(m);
        this.real[at] = made;
        return made;
    }

    // Comes to this scene, or back to it from the locker.
    enter(gfx: Gfx, kit: i32): void {
        this.build(gfx);
        gfx.raise(kit);
        gfx.crew[0] = gfx.meshes[0];
        this.other = rival(kit, this.other - 1);
        if (this.match.stage == Stage.over || this.fresh) {
            this.anew();
        } else {
            this.paused = true;
        }
        this.view.release();
        this.wear(gfx, kit);
        this.view.advance(0);
    }

    // The next club you can play against.
    against(gfx: Gfx, kit: i32): void {
        this.other = rival(kit, this.other);
        this.wear(gfx, kit);
    }

    // Shirts, and your own number ten as he left the locker.
    wear(gfx: Gfx, kit: i32): void {
        let v = this.view;
        v.dress(kit, this.other);
        gfx.raise(kit);
        gfx.guests = kKits[this.other].shirt;
        for (let i = 0; i < 22; i++) {
            if (i == v.mine) {
                gfx.crew[i + 1] = gfx.meshes[1];
            } else {
                gfx.crew[i + 1] = v.player(i) != null ? this.bodyOf(v.kits[i / 11], i % 11) : this.shared[v.body(i)];
            }
        }
    }

    private anew(): void {
        this.games++;
        this.match = new Match(this.games * 77 + <u32>(Math.random() * 100000));
        this.match.scenes = true;
        this.view.match = this.match;
        this.pilot.match = this.match;
        this.pilot.clear();
        this.fresh = true;
        this.paused = false;
        this.next = false;
        this.tracing = false;
        this.view.cut();
    }

    // A tap while nothing moves. False when there was nothing to start.
    start(gfx: Gfx, kit: i32): void {
        let m = this.match;
        if (m.stage == Stage.over) {
            this.other = rival(kit, this.other);
            this.anew();
            this.wear(gfx, kit);
            this.view.advance(0);
            return;
        }
        this.fresh = false;
        this.paused = false;
        if (m.stage == Stage.half) {
            this.pilot.clear();
            return;
        }
        m.begin();
        this.pilot.clear();
        this.pilot.since = 0;
    }

    // From a scene of its own, straight on with the play.
    back(): void {
        this.paused = false;
        this.next = false;
        this.papered = false;
        this.tracing = false;
        this.shooter = -1;
        this.pilot.clear();
        this.pilot.since = 0;
        this.view.release();
        this.view.cut();
        this.view.advance(0);
    }

    pause(): void {
        this.paused = true;
        this.pilot.cancel();
    }

    // Past the film of a goal, or the rest at half-time.
    skip(hud: Hud): bool {
        let m = this.match;
        if ((m.stage == Stage.goal && m.age > 1.2) || (m.stage == Stage.half && m.age > 0.6)) {
            if (hud.wipe <= 0) {
                hud.wipe = 2;
                this.next = true;
            }
            return true;
        }
        return m.stage == Stage.goal || m.stage == Stage.half;
    }

    // Returns the seconds that went by on the pitch.
    advance(real: f32, hud: Hud, fx: Fx, near: Net, ghosts: Ghosts): f32 {
        let m = this.match;
        if (this.paused || m.stage == Stage.ready || m.stage == Stage.over) {
            this.view.idle(real);
            return 0;
        }
        if (m.chance != Chance.none) {
            this.hear(hud, fx); // everything holds its breath
            return 0;
        }
        this.pilot.advance(real, this.view.camera);
        let dt = real * this.pilot.pace * (this.view.filming ? this.cast.pace : 1);
        if (m.stage == Stage.half) {
            m.age += dt;
            this.view.idle(real);
        } else {
            m.advance(dt);
        }
        this.hear(hud, fx);
        if (this.next && hud.wipe <= 1) {
            this.next = false;
            this.view.release();
            hud.result = "";
            hud.move = "";
            this.papered = false;
            m.resume();
            this.view.cut();
        }
        if (m.stage != Stage.half) {
            this.view.advance(dt);
        }
        // When to go on by itself.
        if (!this.next && hud.wipe <= 0) {
            let late = m.stage == Stage.goal && (this.view.filming ? this.cast.partyAge > this.cast.party.long - 0.24 : m.age > 2.8);
            if (late || (m.stage == Stage.half && m.age > kHalfTime)) {
                hud.wipe = 2;
                this.next = true;
            }
        }
        // Each net sees the ball as if it were at its own end.
        let b = m.ball;
        near.advance(dt, b.pos, m.inside && b.pos.z < 10);
        this.mirror.pos = b.pos;
        turnRound(this.mirror);
        this.net.advance(dt, this.mirror.pos, m.inside && b.pos.z > kLong - 10);
        this.leave(dt, ghosts);
        if (m.owner != null || m.age > 3 && m.stage == Stage.goal) {
            this.tracing = false;
        }
        return dt;
    }

    // The shapes behind a shot or a trick.
    private leave(dt: f32, ghosts: Ghosts): void {
        let m = this.match;
        let man = m.owner ?? m.last;
        if (man != null && (man.deed == Deed.skill || man.deed == Deed.shoot) && this.view.seen[man.id]) {
            let a = this.view.actors[man.id];
            if (this.follow != man.id) {
                this.follow = man.id;
                ghosts.clear(a);
            }
            ghosts.advance(dt, a, man.deed == Deed.shoot ? man.age - 0.20 : -100, this.shot);
        } else if (this.follow >= 0) {
            ghosts.fade(dt, this.view.actors[this.follow]);
        }
    }

    get shadow(): i32 { return this.follow; }

    // How loud the crowd should be: more as the ball nears a goal.
    get heat(): f32 {
        let m = this.match;
        if (this.paused || m.stage == Stage.ready || m.stage == Stage.over) {
            return 0.10;
        }
        if (m.stage == Stage.goal) {
            return m.scored == 0 ? 1 : 0.25;
        }
        let u = this.high;
        return m.stage != Stage.play ? 0.22 : u > kLong - 26 ? 0.45 + 0.40 * clampf((u - kLong + 26) / 18, 0, 1) : u < 18 ? 0.50 : 0.24;
    }

    private play(what: What, man: i32, v: f32): void {
        let s = this.sound;
        let m = this.match;
        if (s == null) {
            return;
        }
        let side = man >= 0 ? man / 11 : -1;
        switch (what) {
            case What.kick: s.kick(v * 0.8); this.shooter = -1; break;
            case What.shot: s.kick(26); this.shooter = side; break;
            case What.bounce: s.play("rumput", clampf(v / 40, 0.10, 0.5), 0.2); break;
            case What.trick: s.play("rumput", 0.35); break;
            case What.won: s.play("badan2", 0.6); s.play("rumput", 0.5); if (side == 0) { s.clap(); } break;
            case What.post: s.play("tiang", 1, 0.4); s.groan(); break;
            case What.save:
                s.play("tangkap", 1, 0.3);
                if (side == 0) {
                    s.clap();
                } else {
                    s.groan();
                }
                this.shooter = -1;
                break;
            case What.out:
                if (this.shooter == 0) {
                    s.groan();
                } else if (this.shooter == 1) {
                    s.relief();
                }
                this.shooter = -1;
                break;
            case What.foul:
                s.play("badan", 0.8);
                s.whistle(2, 0.18);
                if (side == 1) {
                    s.boo();
                }
                break;
            case What.offside: s.whistle(1, 0.42); if (side == 0) { s.groan(); } break;
            case What.yellow: if (side == 0) { s.boo(); } else { s.cheer(); } break;
            case What.red: if (side == 0) { s.boo(); } else { s.cheer(); s.clap(); } break;
            case What.goal: s.goal(m.scored == 0); s.whistle(1, 0.75); this.shooter = -1; break;
            case What.start: s.whistle(1); break;
            case What.chance:
                if (m.chance == Chance.freeKick) {
                    s.whistle(1);
                    s.clap();
                } else {
                    s.play("rumput", 0.6);
                    if (m.chance < Chance.defendOne) { s.cheer(); } else { s.groan(); }
                }
                break;
            case What.whistle: s.whistle(m.stage == Stage.half ? 2 : m.stage == Stage.over ? 3 : 1); if (m.stage == Stage.over) { s.cheer(); } break;
            default: break;
        }
    }

    private hear(hud: Hud, fx: Fx): void {
        let m = this.match;
        for (let i = 0; i < m.events.length; i++) {
            let e = m.events[i];
            let away = Vector.xyz(m.ball.vel.x, 0, m.ball.vel.z);
            let v = away.length();
            let along = v > 0.1 ? away * (1 / v) : Vector.xyz(0, 0, -1);
            this.play(e.what, e.man, v);
            switch (e.what) {
                case What.shot:
                    fx.turf(e.at, along, 22);
                    this.shotAt = e.at;
                    this.shot = m.ball.spin.length() > 60 ? <i32>Shot.curve : <i32>Shot.power;
                    this.burst = true;
                    this.tracing = true;
                    break;
                case What.kick: fx.turf(e.at, along, 5); break;
                case What.trick: fx.turf(e.at, along, 8); break;
                case What.won: fx.knock(e.at); fx.turf(e.at, along, 12); break;
                case What.foul: fx.turf(e.at, along, 14); break;
                case What.post: fx.knock(e.at); m.announce("Off the post"); break;
                case What.save: fx.knock(e.at); this.tracing = false; this.call("Saved by ", e.man); break;
                case What.chance: this.title(hud); break;
                case What.offside: this.call("Offside: ", e.man); break;
                case What.yellow: this.call("Yellow: ", e.man); break;
                case What.red: this.call(m.card == Card.second ? "Second yellow: " : "Red: ", e.man); break;
                case What.goal: {
                    fx.goal(e.at);
                    this.flash = 0.45;
                    this.papered = false;
                    console.log("goal " + m.goals[0].toString() + "-" + m.goals[1].toString() + " " + m.minute.toString());
                    let by = kKits[this.view.kits[m.scored]].name;
                    let real = m.scorer >= 0 ? this.view.player(m.scorer) : null;
                    if (real != null) {
                        by = real.name + " " + (<i32>m.minute).toString() + "'";
                        if (m.scored == 0) {
                            hud.ten.set(real.number.toString());
                        }
                    }
                    hud.show("GOAL", m.ownGoal ? "Own goal" : by, m.scored == 0 ? kTeal : kCoral);
                    break;
                }
                default: break;
            }
        }
        m.events = [];
    }

    // Over the picture that stands still, before it goes to a scene of its own.
    private title(hud: Hud): void {
        let m = this.match;
        let v = this.view;
        let free = m.chance == Chance.freeKick;
        let me = v.nameOf(free && !m.men[v.mine].out ? v.mine : m.hero);
        let him = v.nameOf(m.foes.length > 0 ? m.foes[0] : 11);
        let many = m.chance == Chance.attackThree || m.chance == Chance.defendThree;
        let against = m.chance >= Chance.defendOne;
        let detail = free ? (me.length > 0 ? me + " takes it" : "Your kick") : many ? (against ? "Three come at " + (me.length > 0 ? me : "you") : (me.length > 0 ? me + " against three" : "Three to beat"))
            : me.length > 0 && him.length > 0 ? me + " v " + him : against ? "Stop him" : "Go past him";
        hud.show(free ? "FREE KICK" : many ? "1 V 3" : "1 V 1", detail, against ? kCoral : kTeal);
    }

    // What the referee says, with the name of the man if he has one.
    private call(before: string, man: i32): void {
        let name = man >= 0 ? this.view.nameOf(man) : "";
        if (name.length > 0) {
            this.match.announce(before + name);
        }
    }

    // The result for the card at the end.
    get verdict(): string {
        let d = this.match.goals[0] - this.match.goals[1];
        return d > 0 ? "You win" : d < 0 ? "You lose" : "Draw";
    }

    get gold(): u32 { return kGold; }
    get high(): f32 { return up(0, this.match.ball.pos.z); }
}
