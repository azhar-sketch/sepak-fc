// Set pieces on the pitch of the match: a penalty for you, a penalty against
// you, a corner to be headed in, and a shoot-out. match.as still moves the men
// and the ball; this says where they stand, what the finger does, and when the
// keeper goes.
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Deed, Ending, Man, Match, Restart, Stage, What, kLong, kMen, kSpotOut, kWide } from "./match";
import { Ball, Shot, clampf, kGoalHalf, kGoalHeight } from "./physics";

export enum Kind { penalty = 0, corner = 1, save = 2 }
export enum Step { aim = 0, run = 1, fly = 2, over = 3 }

// The four ways to bring a corner in.
export class Cross {
    constructor(public name: string, public time: f32, public spin: f32, public wild: f32) {}
}
export const kCrosses: Array<Cross> = [
    new Cross("In-swing", 1.36, -95, 0.45), new Cross("Out-swing", 1.40, 95, 0.40), new Cross("Driven", 1.08, -18, 0.75), new Cross("Floated", 1.85, 10, 0.20)];
const kRing: f32 = 1.0;      // seconds the ring takes to close
const kGood: f32 = 0.34;     // seconds off the mark a header still counts

// Five each, then one each until one side is ahead.
export class Shootout {
    ours: Array<bool> = [];
    theirs: Array<bool> = [];

    get mine(): bool { return this.ours.length <= this.theirs.length; } // whose turn it is
    add(scored: bool): void {
        if (this.mine) {
            this.ours.push(scored);
        } else {
            this.theirs.push(scored);
        }
    }

    static count(list: Array<bool>): i32 {
        let n = 0;
        for (let i = 0; i < list.length; i++) {
            n += list[i] ? 1 : 0;
        }
        return n;
    }

    // 1 when you have won, -1 when they have, 0 while it goes on.
    get winner(): i32 {
        let a = Shootout.count(this.ours);
        let b = Shootout.count(this.theirs);
        let na = this.ours.length;
        let nb = this.theirs.length;
        if (na <= 5 && nb <= 5) {
            // Nobody can catch up any more.
            return a > b + (5 - nb) ? 1 : b > a + (5 - na) ? -1 : 0;
        }
        return na == nb && a != b ? (a > b ? 1 : -1) : 0;
    }
}

export class Piece {
    on: bool = false;
    kind: Kind = Kind.penalty;
    step: Step = Step.aim;
    age: f32 = 0;
    pace: f32 = 1;
    end: Ending = Ending.lost;
    word: string = "";       // for the big title, once
    detail: string = "";
    camera: Camera = new Camera();
    // The corner.
    cross: i32 = 0;
    markX: f32 = 0;          // where the ball should come down
    markZ: f32 = 5.5;
    due: f32 = 1;            // seconds until it is at his head
    fate: Vector = Vector.xyz(0, 0, 0);
    held: bool = false;      // the finger is down, to head on letting go
    goalX: f32 = 0;          // where the header, or the dive, goes
    goalY: f32 = 1.0;
    quality: f32 = -1;       // of the header, below 0 when there was none
    early: bool = false;     // he went up too soon
    side: f32 = 1;           // which corner, as the sign of x
    // The penalty against you.
    dived: bool = false;
    private diveAt: f32 = 0; // seconds after the strike, below 0 before it
    private headed: bool = false;
    private struck: bool = false;
    private hero: i32 = 9;
    private taker: i32 = 7;
    private marker: i32 = 13;
    private power: f32 = 0.3;
    private shot: Shot = Shot.power;
    private rightFoot: bool = true;
    private aimX: f32 = 0;
    private eye: Vector = Vector.xyz(0, 3, 20);
    private aim: Vector = Vector.xyz(0, 1, 0);
    private half: f32 = 0.5;
    private fresh: bool = true;
    private probe: Ball = new Ball();
    private clock: f32 = 0;

    constructor(public match: Match) {
        this.camera.reach(0.6, 130);
    }

    get man(): Man { return this.match.men[this.hero]; }
    get kicker(): Man { return this.match.men[this.taker]; }
    get done(): bool { return this.on && this.step == Step.over && this.age > 1.7; }
    // Until the ball is at his head; the ring closes with it.
    get left(): f32 { return this.due - this.match.flown; }
    get ring(): bool { return this.kind == Kind.corner && this.step == Step.fly && !this.headed && this.left < kRing; }

    // ---- Who stands where ----

    begin(kind: Kind, star: i32): void {
        let m = this.match;
        this.on = true;
        this.kind = kind;
        this.step = Step.aim;
        this.age = 0;
        this.pace = 1;
        this.word = "";
        this.detail = "";
        this.dived = false;
        this.headed = false;
        this.held = false;
        this.struck = false;
        this.quality = -1;
        this.early = false;
        this.goalX = 0;
        this.goalY = 1.0;
        this.fresh = true;
        m.staged = true;
        m.loose = false;
        m.guess = kind != Kind.corner;
        if (kind == Kind.corner) {
            this.side = m.dueX == 0 ? (m.random() < 0.5 ? <f32>-1 : 1) : m.dueX > 0 ? <f32>1 : -1;
            this.corner(star);
        } else {
            this.spot(star);
        }
        for (let i = 0; i < kMen; i++) {
            let a = m.men[i];
            a.deed = Deed.none;
            a.air = 0;
            a.vx = 0;
            a.vz = 0;
            a.runFor = 0;
            a.toX = a.x;
            a.toZ = a.z;
            a.pace = 0;
        }
        let t = this.kicker;
        m.stage = Stage.play;
        m.age = 0;
        m.restart = kind == Kind.corner ? Restart.corner : Restart.penalty;
        m.dueSide = 0;
        m.taker = t.id;
        m.owner = t;
        m.last = t;
        m.hands = false;
        m.shotOn = false;
        m.inside = false;
        m.aim = null;
        this.look(0);
    }

    private stand(i: i32, x: f32, z: f32, look: f32): void {
        let a = this.match.men[i];
        if (!a.out) {
            a.x = x;
            a.z = z;
            a.look = look;
        }
    }

    // For a save the sides have changed places: side 0 is theirs, see game.as.
    private spot(star: i32): void {
        let m = this.match;
        let t = !m.men[star].out ? m.men[star] : m.fit(0, 9);
        this.taker = t.id;
        this.hero = t.id;
        let away: f32 = Mathf.PI; // towards the goal
        let n = 0;
        for (let i = 0; i < kMen; i++) {
            if (i == t.id || i % 11 == 0) {
                continue;
            }
            // In two bunches behind the line of the box, the backs of the other side further off.
            let s: f32 = n % 2 == 0 ? 1 : -1;
            let deep = 14 + <f32>(n % 5) * 0.9 + (i < 5 ? <f32>16 : 0);
            this.stand(i, s * (5.4 + <f32><i32>(n / 2) * 0.85), deep, away - s * 0.3);
            n++;
        }
        this.stand(t.id, -1.0, kSpotOut + 3.3, away + 0.25);
        this.stand(11, 0, 0.3, 0);
        this.stand(0, 0, kLong - 12, away);
        m.ball.place(0, kSpotOut);
    }

    private corner(star: i32): void {
        let m = this.match;
        let s = this.side;
        this.hero = m.men[star].out ? m.fit(0, 9).id : star;
        let t = m.fit(0, this.hero == 6 ? 8 : 6);
        if (t.id == this.hero) {
            t = m.fit(0, 5);
        }
        this.taker = t.id;
        let at: Array<f32> = [-4.2, 9, 2.2, 7.4, 0.4, 13, -6.8, 11.6, 6, 17, -9, 19];
        let n = 0;
        for (let k = 10; k > 0; k--) {
            let a = m.men[k];
            if (a.id == this.hero || a.id == t.id || a.out) {
                continue;
            }
            if (n < 6) {
                this.stand(k, s * at[n * 2], at[n * 2 + 1], 0);
            } else {
                this.stand(k, (<f32>n - 6.5) * 9, 34, Mathf.PI);
            }
            n++;
        }
        this.stand(this.hero, -s * 1.8, 12.2, Mathf.PI);
        let by: Array<f32> = [-3.7, 8.2, 1.7, 6.5, 0, 12, -6.1, 10.8, -1.2, 11.2, 3.2, 1.0, -3.3, 1.2, -1, 3.6, 5.4, 15, -4, 22];
        for (let k = 1; k < 11; k++) {
            this.stand(11 + k, s * by[k * 2 - 2], by[k * 2 - 1], 0);
        }
        this.stand(11, 0, 0.6, 0);
        let bx = s * (kWide - 0.25);
        m.ball.place(bx, 0.25);
        this.stand(t.id, bx + s * 1.3, 0.25 - 1.6, -s * 0.9);
        this.markX = -s * 0.9;
        this.markZ = 5.6;
        this.goalX = -s * 2.2;
        this.goalY = 1.1;
    }

    // ---- The finger ----

    // A pull has been let go: x, -1 to 1 beside straight ahead, is worked out by the caller.
    shoot(dx: f32, dz: f32, power: f32, shot: Shot, right: bool): void {
        if (this.step != Step.aim || this.kind != Kind.penalty) {
            return;
        }
        let b = this.match.ball.pos;
        this.aimX = b.x + dx / Mathf.max(-dz, 0.05) * b.z;
        this.power = power;
        this.shot = shot;
        this.rightFoot = right;
        this.go();
    }

    drive(): void { // the corner is taken
        if (this.step == Step.aim && this.kind == Kind.corner) {
            this.go();
        }
    }

    // They walk up to it.
    come(): void {
        if (this.step != Step.aim || this.kind != Kind.save) {
            return;
        }
        let m = this.match;
        this.aimX = (m.random() < 0.5 ? <f32>-1 : 1) * (1.2 + 2.1 * m.random());
        if (m.random() < 0.12) {
            this.aimX *= 0.15;
        }
        this.power = 0.05 + 0.55 * m.random();
        this.shot = m.random() < 0.5 ? Shot.power : Shot.curve;
        this.rightFoot = m.random() < 0.8;
        this.go();
    }

    private go(): void {
        this.step = Step.run;
        this.age = 0;
        this.clock = 0;
        this.match.tell(What.start, -1);
    }

    // Where the ray through a point on the screen meets a goal.
    onGoal(p: Vector): Vector {
        let c = this.camera;
        let k = 1 / (c.lens * c.height * 0.5);
        let ray = c.forward + c.right * ((p.x - c.width * 0.5) * k) - c.up * ((p.y - c.height * 0.5) * k);
        let t = (0 - c.eye.z) / (Mathf.abs(ray.z) < 0.001 ? <f32>0.001 : ray.z);
        let q = c.eye + ray * Mathf.max(t, 0);
        return Vector.xyz(clampf(q.x, -kGoalHalf - 0.6, kGoalHalf + 0.6), clampf(q.y, 0.15, kGoalHeight + 0.4), 0);
    }

    // The keeper goes there, now.
    dive(p: Vector): void {
        if (this.dived || this.kind != Kind.save || (this.step != Step.run && this.step != Step.fly)) {
            return;
        }
        let q = this.onGoal(p);
        this.dived = true;
        this.goalX = clampf(q.x, -3.4, 3.4);
        this.goalY = clampf(q.y, 0.2, 2.3);
        let m = this.match;
        let k = m.men[11];
        this.diveAt = this.struck ? m.flown : -this.before;
        if (!this.struck && this.before > 0.34 && m.random() < 0.8) {
            // He has seen it, and shoots the other way.
            this.aimX = (this.goalX > 0 ? <f32>-1 : 1) * (1.6 + 1.4 * m.random());
            this.kicker.aimX = this.aimX;
        }
        if (this.struck) {
            this.meet(k);
        } else {
            m.plan(k, this.goalX, this.goalY, 0.42, false);
        }
    }

    // Seconds until he strikes, more or less.
    private get before(): f32 {
        let t = this.kicker;
        if (t.deed == Deed.shoot) {
            return Mathf.max(0.20 - t.age, 0);
        }
        return 0.2 + Mathf.max(t.gap(this.match.ball.pos.x, this.match.ball.pos.z) - 0.7, 0) / 5;
    }

    // Does the dive get to the ball?
    private meet(k: Man): void {
        let m = this.match;
        let time = m.foresee(k);
        let late = Mathf.max(this.diveAt - 0.16, 0);
        let dx = Mathf.abs(m.passX - this.goalX);
        let dy = Mathf.abs(m.passY - this.goalY);
        let on = Mathf.abs(m.passX) < kGoalHalf + 0.2 && m.passY < kGoalHeight + 0.2;
        let saves = on && dx < 1.25 - late * 2.2 && dy < 1.15 - late * 1.5;
        m.plan(k, saves ? m.passX : this.goalX, saves ? m.passY : this.goalY, time, saves);
    }

    // The finger came down, moved, or left, while a corner is in the air.
    head(p: Vector, up1: bool): void {
        if (this.kind != Kind.corner || this.step != Step.fly || this.headed) {
            return;
        }
        let q = this.onGoal(p);
        this.goalX = clampf(q.x, -3.9, 3.9);
        this.goalY = clampf(q.y, 0.2, 2.7);
        this.held = !up1;
        if (up1 && this.left < kRing) {
            this.quality = 1 - Mathf.abs(this.left) / kGood;
            this.early = this.left > 0;
            this.headed = true;
            let h = this.man;
            if (h.deed != Deed.head) {
                h.start(Deed.head, 1.0);
                h.air = Mathf.max(this.left, 0.05);
            }
            this.word = "";
        }
    }

    // Moves the ring on the grass, by where the finger was and is.
    drag(from: Vector, to: Vector): void {
        if (this.kind != Kind.corner || this.step != Step.aim) {
            return;
        }
        let a = this.camera.floorAt(from.x, from.y, 0);
        let b = this.camera.floorAt(to.x, to.y, 0);
        this.markX = clampf(this.markX + b.x - a.x, -8, 8);
        this.markZ = clampf(this.markZ + b.z - a.z, 2.0, 12);
    }

    // ---- Time ----

    // Before match.advance(); `dt` has the pace in it.
    advance(dt: f32): void {
        if (!this.on) {
            return;
        }
        let m = this.match;
        this.age += dt;
        this.clock += dt;
        if (this.kind == Kind.corner) {
            this.playCorner(dt);
        } else {
            this.playSpot(dt);
        }
        if (this.step == Step.fly) {
            this.judge();
        }
        this.look(dt);
        if (this.step == Step.over) {
            this.pace += (1 - this.pace) * Mathf.min(1, dt * 5);
            // He may walk now.
            m.guess = false;
        }
    }

    private playSpot(dt: f32): void {
        let m = this.match;
        let t = this.kicker;
        let b = m.ball.pos;
        if (this.step == Step.run) {
            if (t.deed == Deed.none) {
                // A short run, slower at first, and a stutter for some.
                t.toX = b.x - 0.12;
                t.toZ = b.z + 0.30;
                t.pace = this.clock < 0.35 ? 1.6 : 5.2;
                if (t.gap(b.x, b.z) < 0.98) {
                    m.shoot(t, this.aimX, this.power, this.shot, false);
                    t.right = this.rightFoot;
                }
            }
            if (this.kind == Kind.save) {
                this.pace = t.deed == Deed.shoot ? 0.55 : 1;
            }
            if (m.owner == null) {
                this.step = Step.fly;
                this.age = 0;
                this.struck = true;
                let k = m.men[11];
                if (this.kind == Kind.save) {
                    this.pace = 0.34;
                    if (this.dived) {
                        this.meet(k);
                    }
                } else {
                    this.pace = 0.62;
                    this.readIt(k);
                }
            }
        }
    }

    // The keeper of the other side guesses.
    private readIt(k: Man): void {
        let m = this.match;
        let time = m.foresee(k);
        let x = m.passX;
        let y = m.passY;
        let to: f32 = x > 0 ? 1 : -1;
        let far = Mathf.abs(x);
        let wide = far > kGoalHalf + 0.15 || y > kGoalHeight + 0.15;
        let luck = m.random();
        if (far < 0.9) {
            // Down the middle: mostly he has gone already.
            if (luck < 0.24) {
                m.plan(k, x, y, time, y < 2.2);
            } else {
                m.plan(k, (luck < 0.62 ? <f32>-1 : 1) * 2.0, 0.6, time, false);
            }
            return;
        }
        if (luck < 0.46) {
            let hold = 0.94 - 0.62 * clampf((far - 1.3) / 1.9, 0, 1) - (y > 1.6 ? <f32>0.22 : 0) - Mathf.max(m.ball.vel.length() - 28, 0) * 0.03;
            let saves = !wide && m.random() < hold;
            m.plan(k, saves ? x : to * Mathf.max(far - 1.0, 1.4), saves ? y : clampf(y + (y > 1.2 ? <f32>-0.7 : 0.7), 0.3, 2.0), time, saves);
        } else {
            m.plan(k, -to * (1.6 + 1.2 * m.random()), 0.3 + 1.2 * m.random(), time, false);
        }
    }

    // ---- The corner ----

    private go2(i: i32, x: f32, z: f32, v: f32): void {
        let a = this.match.men[i];
        if (a.out || a.busy) {
            return;
        }
        a.toX = x;
        a.toZ = z;
        a.pace = clampf(a.gap(x, z) * 2, 0, v);
    }

    private playCorner(dt: f32): void {
        let m = this.match;
        let t = this.kicker;
        let h = this.man;
        let b = m.ball.pos;
        let s = this.side;
        if (this.step < Step.fly) {
            // They push and shove, everybody close to his man.
            for (let k = 1; k < 11; k++) {
                let a = m.men[k];
                if (a.id != t.id && a.z < 25) {
                    let f = <f32>k;
                    a.toX = a.x + Mathf.sin(this.clock * 1.3 + f) * 0.25;
                    a.toZ = a.z + Mathf.cos(this.clock * 1.1 + f * 2) * 0.2;
                    a.pace = 0.6;
                }
            }
        }
        if (this.step == Step.run && t.deed == Deed.none) {
            t.toX = b.x + s * 0.30;
            t.toZ = b.z - 0.30;
            t.pace = 4.6;
            if (t.gap(b.x, b.z) < 0.75 || this.clock > 1.6) {
                t.start(Deed.loft, 0.72);
                t.aimX = this.markX;
                t.aimZ = this.markZ;
                t.right = s > 0 ? this.cross == 1 : this.cross != 1;
                t.done = true; // the ball is sent from here, not by match.as
            }
        }
        if (this.step == Step.run && t.deed == Deed.loft && t.age >= 0.20) {
            this.send();
        }
        if (this.step != Step.fly) {
            return;
        }
        let left = this.left;
        let f = this.fate;
        if (!this.headed || this.quality >= 0) {
            // He gets there a moment early, and jumps.
            let pace = clampf(h.gap(f.x, f.z + 0.12) / Mathf.max(left - 0.30, 0.10), 0, 7.8);
            if (h.deed == Deed.none && left > 0.30) {
                h.toX = f.x;
                h.toZ = f.z + 0.12;
                h.pace = pace;
            }
        }
        if (left < 0.36 && h.deed == Deed.none && !this.struck) {
            h.start(Deed.head, 1.0);
            h.air = 0.34;
        }
        if (h.deed == Deed.head && !this.struck && left > 0) {
            // In the air he drifts under the ball.
            h.x += (f.x - h.x) * Mathf.min(1, dt * 6);
            h.z += (f.z + 0.16 - h.z) * Mathf.min(1, dt * 6);
            h.look = Mathf.atan2(b.x - h.x, b.z - h.z - 0.6);
        }
        let d = m.men[this.marker];
        if (left < 0.34 && left > 0 && d.deed == Deed.none && d.gap(f.x, f.z) < 2.5) {
            d.start(Deed.head, 1.0);
            d.air = 0.30;
        }
        // Slower and slower for the header.
        this.pace = this.struck ? <f32>0.8 : left < kRing ? <f32>0.62 : 1;
        if (!this.struck && left <= (this.quality >= 0 ? <f32>0.02 : -0.10)) {
            this.contact();
        }
    }

    // The ball leaves the corner: works out how, to be at a head when due.
    private send(): void {
        let m = this.match;
        let c = kCrosses[this.cross];
        this.step = Step.fly;
        this.age = 0;
        let wild = c.wild;
        let f = Vector.xyz(this.markX + m.spread() * wild, 1.98, this.markZ + m.spread() * wild);
        let far = Mathf.abs(m.ball.pos.x - f.x) / 23;
        this.due = c.time * clampf(far, 0.75, 1.25);
        let from = m.ball.pos;
        let spin = Vector.xyz(0, c.spin * this.side, 0);
        let v = (f - from) * (1 / this.due) + Vector.xyz(0, 4.905 * this.due, 0);
        let p = this.probe;
        for (let i = 0; i < 10; i++) {
            p.pos = from;
            p.vel = v;
            p.spin = spin;
            p.wobble = 0;
            for (let t: f32 = 0; t < this.due - 0.005; t += 0.01) {
                p.fly(0.01);
            }
            v = v + (f - p.pos) * (0.9 / this.due);
        }
        this.fate = f;
        let b = m.ball;
        b.vel = v;
        b.spin = spin;
        b.wobble = 0;
        b.time = 0;
        b.touched = false;
        m.owner = null;
        m.last = this.kicker;
        m.flown = 0;
        m.restart = Restart.none;
        m.tell(What.kick, this.taker);
        // Who goes with it: the nearest of theirs to the ball, the others to their men.
        let best: f32 = 99;
        for (let k = 1; k < 11; k++) {
            let d = m.men[11 + k];
            let gap = d.gap(f.x, f.z);
            if (!d.out && gap < best) {
                best = gap;
                this.marker = d.id;
            }
        }
        for (let i = 1; i < kMen; i++) {
            let a = m.men[i];
            if (i == this.hero || i == this.taker || i == 11 || a.z > 25) {
                continue;
            }
            if (i == this.marker) {
                this.go2(i, f.x - (f.x > 0 ? <f32>0.55 : -0.55), f.z - 0.35, 5.5);
            } else {
                this.go2(i, a.x + (f.x - a.x) * 0.35 + m.spread() * 1.5, clampf(a.z + (f.z - a.z) * 0.35 + m.spread() * 1.5, 1, 15), 3.6);
            }
            a.pace = i == this.marker ? 5.0 : 3.0;
            if (i != this.marker && a.toZ > f.z + 0.8 && Mathf.abs(a.toX - f.x) < 3) {
                // Not between him and the eye behind him.
                a.toX = f.x + (a.toX > f.x ? <f32>3.4 : -3.4);
                a.pace = 5.5;
            }
        }
    }

    // Boot, head and gloves: who gets it.
    private contact(): void {
        let m = this.match;
        let b = m.ball;
        let h = this.man;
        let f = this.fate;
        this.struck = true;
        this.headed = true;
        m.loose = true;
        let q = Mathf.max(this.quality, 0);
        let there = h.gap(b.pos.x, b.pos.z) < 1.35;
        let d = m.men[this.marker];
        let near = d.gap(b.pos.x, b.pos.z) < 1.7;
        if (f.z < 3.2 && Mathf.abs(f.x) < 4 && m.random() < 0.55 - 0.2 * q) {
            // Too near the goal: the keeper comes and takes it.
            m.men[11].x = b.pos.x;
            m.men[11].z = Mathf.max(b.pos.z - 0.4, 0.4);
            m.take(m.men[11]);
            m.tell(What.save, 11);
            this.finish(Ending.saved, "SAVED", "The keeper comes out");
            return;
        }
        if (near && m.random() < (q > 0 ? 0.05 + (1 - q) * 0.34 : <f32>0.62)) {
            b.vel = Vector.xyz(m.spread() * 5, 4.5 + 2 * m.random(), 8 + 3 * m.random());
            b.spin = Vector.xyz(0, 0, 0);
            m.last = d;
            m.flown = 0;
            m.stale = 9;
            m.tell(What.won, d.id);
            this.finish(Ending.lost, "CLEARED", q > 0 ? "He won it in the air" : "Let go when the ring closes");
            return;
        }
        if (q > 0 && there) {
            let wild = 1 - q;
            m.nod(h, this.goalX + m.spread() * wild * 2.6, clampf(this.goalY + m.spread() * wild * 1.6, 0.15, 3.3), 11 + 6 * q);
            this.age = 0;
            return;
        }
        // Past everybody.
        this.finish(Ending.lost, "MISSED", this.early ? "Too early" : "Too late");
    }

    // ---- The end of it ----

    private finish(end: Ending, word: string, detail: string): void {
        this.step = Step.over;
        this.age = 0;
        this.end = end;
        this.word = word;
        this.detail = detail;
        this.match.loose = end != Ending.lost || this.kind == Kind.corner;
    }

    private judge(): void {
        let m = this.match;
        if (this.kind == Kind.corner && !this.struck) {
            return;
        }
        if (m.stage == Stage.goal) {
            this.finish(Ending.goal, "", ""); // game.as says so
            return;
        }
        if (m.owner != null) {
            this.finish(Ending.saved, "SAVED", this.kind == Kind.save ? "What a save" : m.owner!.keeper ? "Safe hands" : "Blocked");
            return;
        }
        let last = m.last;
        if (last != null && last.keeper && last.side == 1) {
            this.finish(Ending.saved, "SAVED", "Pushed away");
            return;
        }
        if (m.stage == Stage.dead) {
            let x = Mathf.abs(m.ball.pos.x);
            this.finish(Ending.wide, "MISSED", x > kGoalHalf ? "Wide" : "Over the bar");
            return;
        }
        let b = m.ball;
        let away = b.vel.z > -1;
        if (this.age > 0.12 && away) {
            this.finish(Ending.wide, "MISSED", "Off the frame");
        } else if (this.age > 3) {
            this.finish(Ending.lost, "MISSED", "");
        }
    }

    // Back to the match as it stands.
    leave(): void {
        this.on = false;
        this.pace = 1;
        let m = this.match;
        m.staged = false;
        m.loose = true;
        m.guess = false;
    }

    // ---- The camera ----

    private look(dt: f32): void {
        let m = this.match;
        let b = m.ball.pos;
        let c = this.camera;
        let tall = Mathf.max(1, 0.462 / (c.width / c.height));
        let eye: Vector;
        let at: Vector;
        let half: f32 = 0.46;
        let quick: f32 = 5;
        if (this.kind != Kind.corner) {
            let near = this.step >= Step.fly ? <f32>1 : 0;
            eye = Vector.xyz(1.1, 2.7 - 0.3 * near, 20.5 - 1.5 * near);
            at = Vector.xyz(0, 0.55, 0);
            half = 0.47;
            quick = 2;
        } else {
            let s = this.side;
            if (this.step < Step.fly) {
                let way = (Vector.xyz(-s * 1, 0, 5.6) - Vector.xyz(b.x, 0, b.z)).normalized();
                eye = Vector.xyz(b.x, 0, b.z) - way * 7.6 + Vector.xyz(0, 4.6, 2.2);
                at = Vector.xyz(b.x, 0, b.z) + way * 12 + Vector.xyz(0, -0.6, 0);
                half = 0.42;
                quick = 6;
            } else if (!this.struck && this.left > kRing + 0.25) {
                let v = Vector.xyz(m.ball.vel.x, 0, m.ball.vel.z).normalized();
                eye = b - v * 4.6 + Vector.xyz(0, 1.3, 0);
                eye = Vector.xyz(eye.x, Mathf.max(eye.y, 2.2), eye.z + 0.8);
                at = Vector.lerp(b, Vector.xyz(this.fate.x, 1.2, this.fate.z), 0.5);
                half = 0.46;
                quick = 7;
            } else {
                // Behind him, over his shoulder at the goal.
                let h = this.man;
                let x = this.struck ? h.x : this.fate.x;
                let z = this.struck ? h.z : this.fate.z;
                let g = Vector.xyz(-x * 0.6, 0, -z).normalized();
                eye = Vector.xyz(x, 2.7, z) - g * 7.4 + Vector.xyz(s * 1.2, 0, 0);
                at = Vector.xyz(x * 0.55, 1.25, z * 0.35);
                half = 0.43;
                quick = 5.5;
            }
        }
        let k: f32 = this.fresh ? <f32>1 : 1 - Mathf.exp(-dt / Mathf.max(this.pace, 0.2) * quick);
        this.fresh = false;
        this.eye = Vector.lerp(this.eye, eye, k);
        this.aim = Vector.lerp(this.aim, at, k);
        this.half += (half - this.half) * k;
        c.view(this.eye, (this.aim - this.eye).normalized(), this.half * tall);
    }

    get stare(): Vector { return this.aim; }
}
