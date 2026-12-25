// A whole match, eleven against eleven: where everybody runs, who has the ball,
// passes, shots, tackles, restarts and the clock. No drawing here, so
// `rive --test` can play one. Metres and seconds. Side 0 is yours: it attacks
// the goal at z = 0 and defends the one at z = kLong. The pitch is a small one,
// so that the men look big on a phone. officials.as has the referee; the rules
// he goes by, offside and the cards, are here.
import { Vector } from "rive/vector";
import { Way, travel, Skill } from "./moves";
import { wrap } from "./gait";
import {
    Ball, Shot, clampf, kBallRadius, kGoalHalf, kGoalHeight, kHitPost, kStep, kick, smooth01,
} from "./physics";

export const kLong: f32 = 72;
export const kWide: f32 = 23;       // from the middle to a touchline
export const kBoxHalf: f32 = 13.5;
export const kBoxDeep: f32 = 11.5;
export const kSpotOut: f32 = 8;
export const kMen: i32 = 22;
const kTeam: i32 = 11;
const kPerSecond: f32 = 90.0 / 150.0; // minutes of the match in a second
const kGravity: f32 = 9.81;
const kSeen: i32 = 28;              // looks ahead along the ball's way, 0.1 s apart

export enum Stage { ready = 0, play = 1, dead = 2, goal = 3, half = 4, over = 5 }
export enum Restart { none = 0, kickOff = 1, throwIn = 2, corner = 3, goalKick = 4, freeKick = 5, penalty = 6 }
export enum Deed {
    none = 0, pass = 1, loft = 2, shoot = 3, head = 4, toss = 5, slide = 6, tackle = 7, stumble = 8, fall = 9, skill = 10,
    dive = 11, take = 12,
}
// What the picture and the sound have to know of, once each.
export enum What {
    kick = 0, shot = 1, post = 2, won = 3, foul = 4, save = 5, goal = 6, whistle = 7, trick = 8, bounce = 9, start = 10,
    offside = 11, yellow = 12, red = 13, out = 14, chance = 15,
}
export enum Card { none = 0, yellow = 1, second = 2, red = 3 } // a second yellow is a red as well

export class Event {
    constructor(public what: What, public man: i32, public at: Vector) {}
}

// x from -1 to 1, and how far up the pitch from 0 to 1, at rest.
export const kShape: Array<f32> = [
    0, 0.02, -0.74, 0.22, -0.26, 0.17, 0.26, 0.17, 0.74, 0.22, -0.50, 0.40, 0, 0.35, 0.50, 0.40, -0.66, 0.60, 0, 0.64, 0.66, 0.60,
];
export const kNumbers: Array<i32> = [1, 2, 5, 4, 3, 8, 6, 7, 11, 10, 9];

export class Man {
    x: f32 = 0;
    z: f32 = 0;
    vx: f32 = 0;
    vz: f32 = 0;
    look: f32 = 0;     // the way he faces, as Actor.facing
    toX: f32 = 0;      // where he wants to be, and how fast
    toZ: f32 = 0;
    pace: f32 = 0;
    quick: f32 = 1;
    deed: Deed = Deed.none;
    age: f32 = 0;      // of the deed
    long: f32 = 0;
    done: bool = false; // its main moment has passed
    right: bool = true; // the foot, or the side he dives or falls to
    skill: Skill = Skill.burst;
    aimX: f32 = 0;      // of a pass, a dive or a slide
    aimZ: f32 = 0;
    aimY: f32 = 0;
    runFor: f32 = 0;    // seconds left of a run into space
    runX: f32 = 0;
    runZ: f32 = 0;
    early: f32 = 0;     // metres he starts too soon, past the line
    free: f32 = 0;      // seconds nobody can take the ball off him
    cool: f32 = 0;      // seconds before he goes in again
    burst: f32 = 0;     // seconds of sprint left
    marks: i32 = -1;
    yellow: bool = false; // booked
    out: bool = false;    // sent off
    gone: bool = false;   // and out of sight
    fouls: i32 = 0;
    air: f32 = 0;       // seconds a header began before the ball comes, 0 for one on the spot

    constructor(public id: i32) {
        this.quick = 0.95 + 0.10 * <f32>((id * 7) % 11) / 10;
    }

    get side(): i32 { return this.id / kTeam; }
    get n(): i32 { return this.id % kTeam; }
    get keeper(): bool { return this.id % kTeam == 0; }
    get speed(): f32 { return Mathf.sqrt(this.vx * this.vx + this.vz * this.vz); }
    // He cannot do anything else now.
    get busy(): bool { return this.out || this.deed != Deed.none; }
    get down(): bool { return this.out || this.deed == Deed.slide || this.deed == Deed.stumble || this.deed == Deed.fall || this.deed == Deed.dive; }

    gap(x: f32, z: f32): f32 {
        let dx = x - this.x;
        let dz = z - this.z;
        return Mathf.sqrt(dx * dx + dz * dz);
    }

    start(deed: Deed, long: f32): void {
        this.deed = deed;
        this.age = 0;
        this.long = long;
        this.done = false;
    }
}

// How far up the pitch `z` is for a side, from its own goal; and back again.
export function up(side: i32, z: f32): f32 {
    return side == 0 ? kLong - z : z;
}

// The same place or movement, seen from the other end.
export function turnRound(b: Ball): void {
    b.pos = Vector.xyz(-b.pos.x, b.pos.y, kLong - b.pos.z);
    b.vel = Vector.xyz(-b.vel.x, b.vel.y, -b.vel.z);
    b.spin = Vector.xyz(-b.spin.x, b.spin.y, -b.spin.z);
}

// A moment that is played in a scene of its own, see spot(); and how it ended.
export enum Chance {
    none = 0, freeKick = 1, attackOne = 2, attackThree = 3, defendOne = 4, defendThree = 5,
    penalty = 6, corner = 7, save = 8, // these three on the same pitch, see piece.as
}
// Is it their chance, and not yours?
export function theirs(c: Chance): bool {
    return c == Chance.defendOne || c == Chance.defendThree || c == Chance.save;
}

export enum Ending { goal, saved, wide, lost }
const kLull: f32 = 17;   // seconds of play between two duels
const kDirect: f32 = 34; // metres to the goal from which a free kick is a shot

export class Match {
    men: Array<Man> = [];
    ball: Ball = new Ball();
    owner: Man? = null;
    hands: bool = false;      // he has it in his hands
    held: f32 = 0;            // seconds he has had it
    last: Man? = null;        // who touched it last
    aim: Man? = null;         // whom a pass is for
    stage: Stage = Stage.ready;
    age: f32 = 0;             // of the stage
    restart: Restart = Restart.none; // until the ball is back in play
    taker: i32 = -1;
    dueSide: i32 = 0;
    dueX: f32 = 0;
    dueZ: f32 = 0;
    minute: f32 = 0;
    second: bool = false;     // half
    goals: StaticArray<i32> = [0, 0];
    shots: StaticArray<i32> = [0, 0];
    aimed: StaticArray<i32> = [0, 0];   // on target
    passes: StaticArray<i32> = [0, 0];
    reached: StaticArray<i32> = [0, 0];
    corners: StaticArray<i32> = [0, 0];
    fouls: StaticArray<i32> = [0, 0];
    kept: StaticArray<f32> = [1, 1];    // seconds on the ball
    offsides: StaticArray<i32> = [0, 0];
    yellows: StaticArray<i32> = [0, 0];
    reds: StaticArray<i32> = [0, 0];
    // What the referee has stopped play for.
    offside: bool = false;
    offLine: f32 = 0;         // z of the last but one defender when the ball was played
    card: Card = Card.none;   // for `booked`, once `cardAt` seconds have gone
    cardAt: f32 = 2.1;
    booked: i32 = -1;         // who fouled, or was offside
    hold: f32 = 1.5;          // seconds before the ball may be played
    meetX: f32 = 0;           // where he shows the card
    meetZ: f32 = 0;
    meetSide: f32 = 1;        // which side of the man the referee is, in x
    scorer: i32 = -1;
    by: StaticArray<i32> = new StaticArray<i32>(22); // goals of each man, but own goals
    ownGoal: bool = false;
    scored: i32 = 0;          // which side
    inside: bool = false;     // the ball is in a net
    events: Array<Event> = [];
    say: string = "";         // for the strip under the score
    sayAge: f32 = 9;

    // Moments for the scenes. Nothing moves from when one is found until settle().
    scenes: bool = false;     // look for them at all
    chance: Chance = Chance.none;
    hero: i32 = 0;            // your man in it, or the man on the ball
    foes: Array<i32> = [];    // the others, nearest first; in defence the man on the ball leads
    lull: f32 = 9;            // seconds until the next duel may come
    // piece.as tells everybody where to go; the clock stands still.
    staged: bool = false;
    loose: bool = true;       // while it does: a ball without an owner can be taken

    // Orders from a finger; pilot.as gives them.
    human: bool = false;      // someone is playing side 0
    goX: f32 = 0;
    goZ: f32 = 0;
    goFor: f32 = 0;           // seconds the order still holds, 0 for none
    helper: i32 = -1;         // the defender under orders
    hunt: i32 = 0;            // 0 run there, 1 tackle, 2 slide
    huntX: f32 = 0;
    huntZ: f32 = 0;
    huntFor: f32 = 0;

    private flags: u32 = 0;     // who stood offside when the ball was last played, a bit each
    private think: f32 = 0;
    private runs: f32 = 1;
    private rest: f32 = 0;
    flown: f32 = 0;     // seconds since the last touch
    shotOn: bool = false;
    planned: bool = false;
    saves: bool = false;
    react: f32 = 0.2;
    meet: f32 = 0;      // when the shot reaches the keeper
    private stale: f32 = 9;
    private seenX: StaticArray<f32> = new StaticArray<f32>(kSeen);
    private seenY: StaticArray<f32> = new StaticArray<f32>(kSeen);
    private seenZ: StaticArray<f32> = new StaticArray<f32>(kSeen);
    chaser: StaticArray<i32> = [-1, -1];
    private chaseX: StaticArray<f32> = [0, 0];
    private chaseZ: StaticArray<f32> = [0, 0];
    private chaseT: StaticArray<f32> = [9, 9];
    shot: Shot = Shot.power;
    shotPower: f32 = 0.3;
    private press: f32 = 0;     // how long a man has been at the owner's feet
    private trickX: f32 = 0;
    private trickZ: f32 = 0;
    private trickGap: f32 = 2;
    private trickDir: f32 = 1;
    private trickOk: bool = true;
    private trickFoe: i32 = -1;
    passX: f32 = 0;
    passY: f32 = 0;
    guess: bool = false;       // a penalty: he goes where piece.as sends him
    private way: Way = new Way();
    private probe: Ball = new Ball();
    private steps: f32 = 0;
    private dice: u32 = 1;

    constructor(seed: u32 = 1) {
        this.dice = seed * 2654435761 + 12345;
        for (let i = 0; i < kMen; i++) {
            this.men.push(new Man(i));
        }
        this.lineUp(0);
    }

    // ---- Chance ----

    random(): f32 {
        this.dice = this.dice * 1664525 + 1013904223;
        return <f32>((this.dice >> 8) & 0xFFFF) / 65536;
    }

    spread(): f32 { // most often near 0, never past 1 either way
        return this.random() + this.random() - 1;
    }

    tell(what: What, man: i32): void {
        this.events.push(new Event(what, man, this.ball.pos));
    }

    announce(text: string): void {
        this.say = text;
        this.sayAge = 0;
    }

    // ---- Starting and stopping ----

    // Everybody in his own half, the ball on the spot; `side` kicks off.
    lineUp(side: i32): void {
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            if (m.out) {
                continue;
            }
            let u = 2 + kShape[m.n * 2 + 1] * kLong * 0.80;
            u = Mathf.min(u, kLong * 0.5 - (m.side == side ? <f32>1.2 : 7.5));
            m.x = kShape[m.n * 2] * kWide * (m.side == 0 ? 1 : -1) * 0.92;
            m.z = m.side == 0 ? kLong - u : u;
            m.vx = 0;
            m.vz = 0;
            m.look = m.side == 0 ? Mathf.PI : 0;
            m.deed = Deed.none;
            m.runFor = 0;
            m.free = 0;
            m.cool = 0;
            m.burst = 0;
            m.toX = m.x;
            m.toZ = m.z;
        }
        let s: f32 = side == 0 ? 1 : -1;
        let nine = this.fit(side, 9);
        nine.x = 0;
        nine.z = kLong * 0.5 + s * 0.55;
        let ten = this.fit(side, 6);
        ten.x = s * 2.0;
        ten.z = kLong * 0.5 + s * 7;
        this.ball.place(0, kLong * 0.5);
        this.owner = nine;
        this.hands = false;
        this.held = 0;
        this.last = nine;
        this.aim = null;
        this.inside = false;
        this.shotOn = false;
        this.restart = Restart.kickOff;
        this.taker = nine.id;
        this.dueSide = side;
        this.dueX = 0;
        this.dueZ = kLong * 0.5;
        this.goFor = 0;
        this.huntFor = 0;
        this.think = 0.8;
        this.stale = 9;
        this.flags = 0;
        this.offside = false;
        this.card = Card.none;
    }

    // Shirt place `n` of a side, or who takes over when he was sent off.
    fit(side: i32, n: i32): Man {
        for (let k = 0; k < kTeam; k++) {
            let m = this.men[side * kTeam + 1 + (n - 1 + k) % (kTeam - 1)];
            if (!m.out) {
                return m;
            }
        }
        return this.men[side * kTeam];
    }

    begin(): void {
        if (this.stage == Stage.ready || this.stage == Stage.half) {
            this.enter(Stage.play);
            this.tell(What.whistle, -1);
        }
    }

    // After a goal has been enjoyed.
    resume(): void {
        if (this.stage == Stage.goal) {
            this.lineUp(1 - this.scored);
            this.enter(Stage.play);
            this.tell(What.start, -1);
        } else if (this.stage == Stage.half) {
            this.second = true;
            this.lineUp(1);
            this.enter(Stage.play);
            this.tell(What.start, -1);
        }
    }

    private enter(stage: Stage): void {
        this.stage = stage;
        this.age = 0;
    }

    advance(dt: f32): void {
        this.sayAge += dt;
        if (this.chance != Chance.none || this.stage == Stage.ready || this.stage == Stage.half || this.stage == Stage.over || dt <= 0) {
            return;
        }
        this.age += dt;
        if (this.stage == Stage.play) {
            this.minute += this.staged ? 0 : dt * kPerSecond;
            let o = this.owner;
            if (o != null) {
                this.kept[o.side] += dt;
                this.held += dt;
            }
            // The whistle waits until an attack is over.
            let near = Mathf.min(this.ball.pos.z, kLong - this.ball.pos.z) < 18;
            let end: f32 = this.second ? 90 : 45;
            if (this.minute >= end && (!near || this.minute > end + 3)) {
                this.minute = end;
                this.enter(this.second ? Stage.over : Stage.half);
                this.tell(What.whistle, -1);
                return;
            }
        }
        if (this.staged) {
            this.steps += dt;
            this.move(dt);
            this.carry(dt);
            this.keep(dt);
            return;
        }
        this.look(dt);
        this.place(dt);
        this.lead(dt);
        this.move(dt);
        this.carry(dt);
        this.keep(dt);
        this.lull = Mathf.max(0, this.lull - dt);
        if (this.scenes && this.stage == Stage.play && this.lull <= 0) {
            this.spot();
        }
        if (this.stage == Stage.dead) {
            if (this.card != Card.none && this.age - dt < this.cardAt && this.age >= this.cardAt) {
                this.show(this.men[this.booked]);
            }
            this.wait();
        }
    }

    // ---- Seeing ahead ----

    // Where the ball will be, and who gets there first.
    private look(dt: f32): void {
        this.stale += dt;
        if (this.owner != null) {
            this.chaser[0] = -1;
            this.chaser[1] = -1;
            return;
        }
        if (this.stale > 0.12) {
            this.stale = 0;
            let p = this.probe;
            p.pos = this.ball.pos;
            p.vel = this.ball.vel;
            p.spin = this.ball.spin;
            p.wobble = 0;
            for (let i = 0; i < kSeen; i++) {
                this.seenX[i] = p.pos.x;
                this.seenY[i] = p.pos.y;
                this.seenZ[i] = p.pos.z;
                for (let n = 0; n < 5; n++) {
                    p.fly(0.02);
                    if (p.pos.y < kBallRadius) {
                        p.pos = Vector.xyz(p.pos.x, kBallRadius, p.pos.z);
                        p.vel = Vector.xyz(p.vel.x * 0.983, p.vel.y < -0.9 ? -p.vel.y * 0.58 : 0, p.vel.z * 0.983);
                    }
                }
            }
        }
        for (let s = 0; s < 2; s++) {
            let best: f32 = 99;
            this.chaser[s] = -1;
            for (let k = 0; k < kTeam; k++) {
                let m = this.men[s * kTeam + k];
                if (m.down || (m === this.last && this.flown < 0.5)) {
                    continue;
                }
                if (this.flagged(m) && m !== this.aim) {
                    continue; // he knows, and leaves it
                }
                let v = 6.8 * m.quick;
                // The other side has to see it first.
                let slow = 0.12 + (s != this.holding ? Mathf.max(0.38 - this.flown, 0) : 0);
                for (let i = 0; i < kSeen; i++) {
                    let x = this.seenX[i];
                    let z = this.seenZ[i];
                    if (Mathf.abs(x) > kWide || z < 0 || z > kLong) {
                        break;
                    }
                    if (m.keeper && (!this.inBox(s, x, z) || up(s, z) > 9)) {
                        continue;
                    }
                    let t = <f32>i * 0.1 + this.stale * -1;
                    let need = Mathf.max(m.gap(x, z) - 0.5, 0) / v + slow;
                    let end = i == kSeen - 1;
                    if (this.seenY[i] < (m.keeper ? <f32>2.3 : 1.2) && need <= t || end) {
                        t = Mathf.max(t, need) - (m === this.aim ? <f32>0.35 : 0);
                        if (t < best) {
                            best = t;
                            this.chaser[s] = m.id;
                            this.chaseX[s] = x;
                            this.chaseZ[s] = z;
                        }
                        break;
                    }
                }
            }
            this.chaseT[s] = best;
        }
    }

    // In the penalty area that `side` defends.
    inBox(side: i32, x: f32, z: f32): bool {
        return Mathf.abs(x) < kBoxHalf && up(side, z) < kBoxDeep;
    }

    // Which side is on the attack: who has the ball or is about to.
    get holding(): i32 {
        let o = this.owner;
        if (o != null) {
            return o.side;
        }
        let a = this.aim;
        if (a != null) {
            return a.side;
        }
        let l = this.last;
        return l != null ? l.side : 0;
    }

    nearest(side: i32, x: f32, z: f32, keepers: bool = false): Man? {
        let best: Man? = null;
        let gap: f32 = 1000;
        for (let k = keepers ? 0 : 1; k < kTeam; k++) {
            let m = this.men[side * kTeam + k];
            let d = m.gap(x, z);
            if (d < gap && !m.down) {
                gap = d;
                best = m;
            }
        }
        return best;
    }

    // How far up the pitch the last but one defender against `side` stands.
    line(side: i32): f32 {
        let first: f32 = 0;
        let next: f32 = 0;
        for (let k = 0; k < kTeam; k++) {
            let m = this.men[(1 - side) * kTeam + k];
            let u = up(side, m.z);
            if (m.out) {
                continue;
            }
            if (u > first) {
                next = first;
                first = u;
            } else if (u > next) {
                next = u;
            }
        }
        return Mathf.max(Mathf.max(next, up(side, this.ball.pos.z)), kLong * 0.5);
    }

    // How far a man is beyond the line now; a pass to him is offside above 0.
    // The first inches count for him.
    beyond(m: Man): f32 {
        return up(m.side, m.z) - this.line(m.side) - 0.3;
    }

    // Nobody is offside from a throw-in, a corner or a goal kick.
    get lawful(): bool {
        return this.restart == Restart.throwIn || this.restart == Restart.corner || this.restart == Restart.goalKick;
    }

    // Remembers who stands offside as `by` plays the ball.
    private spy(by: Man): void {
        this.flags = 0;
        if (this.lawful) {
            return;
        }
        this.offLine = up(by.side, this.line(by.side));
        for (let k = 0; k < kTeam; k++) {
            let m = this.men[by.side * kTeam + k];
            if (m !== by && !m.out && this.beyond(m) > 0) {
                this.flags |= <u32>1 << <u32>m.id;
            }
        }
    }

    private flagged(m: Man): bool {
        return (this.flags >> <u32>m.id & 1) != 0;
    }

    // The room a ball along the grass would have between two places.
    lane(side: i32, x0: f32, z0: f32, x1: f32, z1: f32): f32 {
        let dx = x1 - x0;
        let dz = z1 - z0;
        let d2 = Mathf.max(dx * dx + dz * dz, 0.01);
        let d = Mathf.sqrt(d2);
        let room: f32 = 9;
        for (let k = 0; k < kTeam; k++) {
            let m = this.men[(1 - side) * kTeam + k];
            let u = ((m.x - x0) * dx + (m.z - z0) * dz) / d2;
            if (u < 0.06 || u > 1.05 || m.down) {
                continue;
            }
            let off = Mathf.abs((m.x - x0) * dz - (m.z - z0) * dx) / d;
            // He has longer to step across the further the ball has to come.
            room = Mathf.min(room, off - u * d * 0.13);
        }
        return room;
    }

    // ---- Where the men without the ball go ----

    private place(dt: f32): void {
        let attack = this.holding;
        let b = this.ball.pos;
        let dead = this.stage == Stage.dead || this.stage == Stage.goal;
        this.runs -= dt;
        if (this.runs < 0 && this.stage == Stage.play && this.owner != null) {
            this.runs = 0.5 + this.random() * 0.8;
            this.sendRunner(attack);
        }
        for (let s = 0; s < 2; s++) {
            let on = s == attack;
            let bu = up(s, b.z);
            let mirror: f32 = s == 0 ? 1 : -1;
            let back = clampf(bu - (on ? <f32>13 : 15), on ? 9 : 7, on ? 42 : 34);
            let mid = clampf(bu + (on ? <f32>1 : -5), on ? 18 : 13, on ? 58 : 46);
            let front = clampf(bu + (on ? <f32>13 : 9), 34, on ? 66 : 50);
            let limit = this.line(s) - 0.6;
            for (let k = 1; k < kTeam; k++) {
                let m = this.men[s * kTeam + k];
                let base = kShape[k * 2] * kWide * mirror;
                let x = base * (on ? <f32>1.0 : <f32>0.74) + b.x * (on ? <f32>0.16 : <f32>0.34);
                let u: f32 = 0;
                if (k < 5) {
                    // Full backs come up more than the two in the middle.
                    u = back + (on && Mathf.abs(base) > 10 ? <f32>6 : 0);
                } else if (k < 8) {
                    u = mid + (k == 6 ? <f32>-4 : 1.5);
                } else {
                    u = front + (k == 9 ? <f32>1.5 : -1);
                    if (on) {
                        u = Mathf.min(u, limit);
                    }
                }
                if (on && bu > kLong - 20) {
                    // Into the box for the cross.
                    if (k == 9) {
                        x = b.x > 0 ? <f32>-1.5 : 1.5;
                        u = Mathf.min(kLong - 6.5, limit);
                    } else if ((k == 8 || k == 10) && x * b.x < 0) {
                        x = clampf(x, -5.5, 5.5);
                        u = Mathf.min(kLong - 7.5, limit);
                    } else if (k == 5 || k == 7) {
                        u = kLong - 15;
                        x *= 0.65;
                    }
                }
                // Nobody stands on a string.
                let own = this.steps + <f32>m.id * 1.9;
                x += Mathf.sin(own * 0.7) * 0.9;
                u += Mathf.sin(own * 0.53 + 2) * 0.8;
                m.toX = clampf(x, -kWide + 0.8, kWide - 0.8);
                m.toZ = up(s, u);
                let far = m.gap(m.toX, m.toZ);
                m.pace = clampf(far * 0.9, 0, 5.4) + (on ? <f32>0 : 0.3);
                if (m.runFor > 0) {
                    m.runFor -= dt;
                    m.toX = m.runX;
                    m.toZ = up(s, Mathf.min(up(s, m.runZ), Mathf.max(limit + m.early, up(s, m.z) - 1)));
                    m.pace = 6.9;
                }
            }
            if (!on && !dead) {
                this.defend(s);
            }
        }
        this.steps += dt;
        for (let i = 0; i < kMen; i++) {
            if (this.men[i].out) {
                this.leave(this.men[i]);
            }
        }
        if (this.stage == Stage.goal) {
            this.enjoy();
            return;
        }
        if (this.restart != Restart.none) {
            this.keepAway();
        }
        if (this.stage == Stage.dead && this.card != Card.none && !this.men[this.booked].out) {
            this.beCalled();
        }
        if (this.owner == null && this.stage == Stage.play) {
            for (let s = 0; s < 2; s++) {
                let c = this.chaser[s];
                if (c >= 0) {
                    let m = this.men[c];
                    m.toX = this.chaseX[s];
                    m.toZ = this.chaseZ[s];
                    m.pace = 7.2;
                    m.runFor = 0;
                }
            }
        }
        this.obey(dt);
    }

    // Off by the nearest side and round to the far end, where nobody looks.
    private leave(m: Man): void {
        let s: f32 = m.x > 0 ? 1 : -1;
        m.runFor = 0;
        m.toX = s * (kWide + 2.2);
        m.toZ = Mathf.abs(m.x) > kWide + 1.4 ? kLong + 3.4 : m.z;
        m.pace = m.gone ? 0 : 4.6;
        m.gone = m.gone || m.z > kLong + 2.6;
    }

    // Two go for the ball, the others stand goal side of somebody.
    private defend(s: i32): void {
        let o = this.owner;
        let b = this.ball.pos;
        let goalZ: f32 = s == 0 ? kLong : 0;
        for (let k = 0; k < kTeam; k++) {
            this.men[s * kTeam + k].marks = -1;
        }
        // The nearest free man to each of theirs who is a danger.
        for (let j = 1; j < kTeam; j++) {
            let a = this.men[(1 - s) * kTeam + j];
            let au = up(s, a.z);
            if (a === o || au > 34 || a.out) {
                continue;
            }
            let best: Man? = null;
            let gap: f32 = 9;
            for (let k = 1; k < 8; k++) {
                let m = this.men[s * kTeam + k];
                let d = m.gap(a.x, a.z) + Mathf.abs(m.toX - a.x) * 0.4;
                if (m.marks < 0 && d < gap && !m.out) {
                    gap = d;
                    best = m;
                }
            }
            if (best != null) {
                best.marks = a.id;
                let dx = 0 - a.x;
                let dz = goalZ - a.z;
                let d = Mathf.max(Mathf.sqrt(dx * dx + dz * dz), 0.1);
                let off = clampf(d * 0.13, 1.1, 3.2);
                best.toX = a.x + dx / d * off;
                best.toZ = a.z + dz / d * off;
                best.pace = clampf(best.gap(best.toX, best.toZ) * 1.7, 0, 5.8);
            }
        }
        if (o == null || this.hands || this.restart != Restart.none) {
            return;
        }
        // One at him, one behind that one.
        let first: Man? = null;
        let second: Man? = null;
        let d1: f32 = 99;
        let d2: f32 = 99;
        for (let k = 1; k < kTeam; k++) {
            let m = this.men[s * kTeam + k];
            if (m.down) {
                continue;
            }
            // Men on the wrong side of the ball count as further away.
            let d = m.gap(b.x, b.z) + (up(s, m.z) > up(s, b.z) + 1 ? <f32>3 : 0);
            if (d < d1) {
                d2 = d1;
                second = first;
                d1 = d;
                first = m;
            } else if (d < d2) {
                d2 = d;
                second = m;
            }
        }
        let gx = 0 - o.x;
        let gz = goalZ - o.z;
        let g = Mathf.max(Mathf.sqrt(gx * gx + gz * gz), 0.1);
        if (first != null) {
            let ahead = clampf(d1 * 0.16, 0, 0.8);
            let off = clampf(d1 * 0.35, 0.55, 1.6);
            first.toX = o.x + o.vx * ahead + gx / g * off;
            first.toZ = o.z + o.vz * ahead + gz / g * off;
            first.pace = s == 0 && this.human ? 5.4 : 5.9;
            first.marks = o.id;
        }
        if (second != null && d2 < 14) {
            second.toX = o.x + gx / g * 4.2;
            second.toZ = o.z + gz / g * 4.2;
            second.pace = 5.2;
        }
    }

    // Someone with room in front of him goes for it.
    private sendRunner(s: i32): void {
        let on = 0;
        for (let k = 1; k < kTeam; k++) {
            on += this.men[s * kTeam + k].runFor > 0 ? 1 : 0;
        }
        if (on >= 3) {
            return;
        }
        let best: Man? = null;
        let top: f32 = 0;
        for (let k = 1; k < kTeam; k++) {
            let m = this.men[s * kTeam + k];
            if (m === this.owner || (k > 1 && k < 4) || m.busy) {
                continue;
            }
            let u = up(s, m.z);
            let score = (k >= 8 ? <f32>3 : k >= 5 ? <f32>1.8 : <f32>1.0) + this.random() * 3 - (u > kLong - 10 ? <f32>4 : <f32>0);
            if (score > top) {
                top = score;
                best = m;
            }
        }
        if (best != null) {
            let u = up(s, best.z);
            best.runX = clampf(best.x * 0.8 + this.spread() * 7, -kWide + 1.5, kWide - 1.5);
            best.runZ = up(s, Mathf.min(u + 9 + this.random() * 6, kLong - 4));
            best.runFor = 1.5 + this.random();
            best.early = this.random() < 0.65 ? <f32>1.0 + this.random() * 1.8 : 0;
        }
    }

    // Before a restart the other side keeps its distance, and the box is empty
    // for a penalty.
    private keepAway(): void {
        let room: f32 = this.restart == Restart.throwIn ? <f32>2.5 : this.restart == Restart.goalKick ? <f32>13 : <f32>6.5;
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            if (m.out) {
                continue;
            }
            if (this.restart == Restart.kickOff) {
                let edge: f32 = m.side == this.dueSide ? 0.6 : 0.8;
                m.toZ = up(m.side, Mathf.min(up(m.side, m.toZ), kLong * 0.5 - edge));
            }
            if (this.restart == Restart.penalty && !m.keeper && i != this.taker) {
                let u = up(this.dueSide, m.toZ);
                m.toZ = up(this.dueSide, Mathf.min(u, kLong - kBoxDeep - 1.5));
            }
            if (m.side != this.dueSide && !m.keeper) {
                let dx = m.toX - this.dueX;
                let dz = m.toZ - this.dueZ;
                let d = Mathf.sqrt(dx * dx + dz * dz);
                if (d < room) {
                    let k = room / Mathf.max(d, 0.3);
                    m.toX = this.dueX + dx * k;
                    m.toZ = this.dueZ + dz * k;
                    if (Mathf.abs(m.toX) > kWide - 0.5 || m.toZ < 0.6 || m.toZ > kLong - 0.6) {
                        // No room on that side: straight towards the middle.
                        m.toX = this.dueX * (1 - room / Mathf.max(Mathf.abs(this.dueX), room));
                        m.toZ = this.dueZ + (kLong * 0.5 - this.dueZ) * 0.12;
                    }
                }
            }
            if (this.stage == Stage.dead) {
                m.pace = clampf(m.gap(m.toX, m.toZ) * 1.2, 0, 6.6);
            }
        }
        if (this.stage == Stage.dead && this.taker >= 0) {
            let t = this.men[this.taker];
            let s: f32 = this.dueSide == 0 ? 1 : -1;
            // Behind the ball, on the outside at a corner.
            t.toX = this.dueX + (this.restart == Restart.corner ? (this.dueX > 0 ? <f32>0.5 : <f32>-0.5) : <f32>0);
            t.toZ = this.dueZ + (this.restart == Restart.throwIn ? <f32>0 : s * (this.restart == Restart.corner ? <f32>-0.1 : <f32>0.6));
            t.pace = 7.4;
        }
    }

    // The man who gets the card comes to the referee, the rest leave them room.
    private beCalled(): void {
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            if (i == this.booked) {
                m.toX = this.meetX - this.meetSide * 1.15;
                m.toZ = this.meetZ + 0.55;
                m.pace = clampf(m.gap(m.toX, m.toZ) * 1.6, 0, 4.4);
                continue;
            }
            let dx = m.toX - this.meetX;
            let dz = m.toZ - this.meetZ;
            let d = Mathf.sqrt(dx * dx + dz * dz);
            if (d < 4 && !m.out && !m.keeper) {
                m.toX = this.meetX + dx / Mathf.max(d, 0.2) * 4;
                m.toZ = this.meetZ + dz / Mathf.max(d, 0.2) * 4;
                dx = m.toX - this.meetX;
                dz = m.toZ - this.meetZ;
            }
            // The picture is taken from this side.
            if (dz > 0 && dz < 9 && Mathf.abs(dx) < 4 && !m.out && !m.keeper) {
                m.toX = this.meetX + (dx > 0 ? <f32>4.5 : -4.5);
            }
        }
    }

    // The scorer's friends run to him, the others walk.
    private enjoy(): void {
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            if (m.out) {
                continue;
            }
            if (this.scorer < 0) {
                m.pace = 0;
                continue;
            }
            let hero = this.men[this.scorer];
            if (m === hero || m.keeper) {
                m.pace = 0;
            } else if (m.side == this.scored) {
                let a = <f32>m.n * 0.9;
                m.toX = hero.x + Mathf.sin(a) * 3.4;
                m.toZ = hero.z - 1.5 - Mathf.abs(Mathf.cos(a)) * 3;
                m.pace = clampf(m.gap(m.toX, m.toZ) * 1.1 - 0.4, 0, 4.6);
            } else {
                m.toZ = up(m.side, Mathf.min(up(m.side, m.z) + 3, 34));
                m.toX = m.x * 0.97;
                m.pace = 1.1;
            }
        }
    }

    // What the finger wants from the men without the ball.
    private obey(dt: f32): void {
        if (this.huntFor <= 0) {
            return;
        }
        this.huntFor -= dt;
        let o = this.owner;
        if (this.helper < 0 || this.stage != Stage.play || (o != null && o.side == 0)) {
            this.huntFor = 0;
            return;
        }
        let m = this.men[this.helper];
        if (m.busy) {
            return;
        }
        if (this.hunt > 0 && o != null) {
            this.huntX = o.x + o.vx * 0.2;
            this.huntZ = o.z + o.vz * 0.2;
        }
        m.toX = this.huntX;
        m.toZ = this.huntZ;
        m.pace = Mathf.min(7.2, m.gap(m.toX, m.toZ) * 5);
        if (this.hunt > 0 && o != null && !o.keeper && m.gap(this.ball.pos.x, this.ball.pos.z) < (this.hunt == 2 ? <f32>2.6 : 1.35)) {
            this.huntFor = 0;
            this.goIn(m, o, this.hunt == 2, this.hunt == 2 ? 0.46 : 0.54);
        }
    }

    // ---- The man on the ball ----

    private lead(dt: f32): void {
        let o = this.owner;
        this.think -= dt;
        if (o == null || this.stage != Stage.play || o.busy) {
            return;
        }
        let mine = o.side == 0 && this.human;
        if (this.restart != Restart.none || this.hands) {
            // Standing over it. A person gets longer than the machine.
            o.toX = o.x;
            o.toZ = o.z;
            o.pace = 0;
            if (this.held > (mine ? this.restart == Restart.kickOff ? <f32>4 : <f32>6 : this.restart == Restart.kickOff ? <f32>0.5 : <f32>1.0 + 0.4 * <f32>(o.id % 3))) {
                this.playIn(o);
            }
            return;
        }
        let s: f32 = o.side == 0 ? -1 : 1;
        let foe = this.nearest(1 - o.side, o.x, o.z);
        let close: f32 = foe != null ? foe.gap(o.x, o.z) : 99;
        if (mine && this.goFor > 0) {
            this.goFor -= dt;
            let d = o.gap(this.goX, this.goZ);
            o.toX = this.goX;
            o.toZ = this.goZ;
            o.pace = Mathf.min(o.burst > 0 ? <f32>7.4 : 6.1, d * 4);
            if (d < 0.6) {
                this.goFor = Mathf.min(this.goFor, 0.05);
            }
            return;
        }
        // Towards goal, and away from whoever is in front of him.
        let u = up(o.side, o.z);
        let wx = (0 - o.x) * (u > kLong - 26 ? <f32>0.08 : 0.012);
        let wz = s;
        if (u > kLong - 9 && Mathf.abs(o.x) > 6) {
            wx = o.x > 0 ? <f32>-1 : 1; // along the goal line
            wz *= 0.15;
        }
        for (let k = 0; k < kTeam; k++) {
            let m = this.men[(1 - o.side) * kTeam + k];
            let dx = o.x - m.x;
            let dz = o.z - m.z;
            let d = Mathf.sqrt(dx * dx + dz * dz);
            if (d < 5 && d > 0.05 && !m.down) {
                let w = (5 - d) / 5;
                let ahead = -dz * s > 0 ? <f32>1 : 0.35;
                wx += (dx >= 0 ? <f32>1 : -1) * w * 1.5 * ahead;
                wz += dz / d * w * 0.7 * ahead;
            }
        }
        if (Mathf.abs(o.x) > kWide - 3) {
            wx -= (o.x > 0 ? <f32>1 : -1) * (Mathf.abs(o.x) - kWide + 3) * 0.7;
        }
        let w = Mathf.max(Mathf.sqrt(wx * wx + wz * wz), 0.01);
        o.toX = clampf(o.x + wx / w * 5, -kWide + 0.6, kWide - 0.6);
        o.toZ = clampf(o.z + wz / w * 5, 0.8, kLong - 0.8);
        o.pace = o.burst > 0 ? <f32>7.2 : mine ? <f32>4.0 : close > 4 ? <f32>6.0 : <f32>5.3;
        if (mine || this.think > 0) {
            return;
        }
        this.think = 0.35 + this.random() * 0.55;
        this.decide(o, close, foe);
    }

    // Shoot, pass, take him on, or carry on.
    private decide(o: Man, close: f32, foe: Man?): void {
        let s = o.side;
        let u = up(s, o.z);
        let goalZ = up(s, kLong);
        let dist = o.gap(0, goalZ);
        let wide = Mathf.abs(o.x) > (kLong - u) * 1.15 + 3;
        if (dist < 25 && !wide) {
            let open = this.lane(s, o.x, o.z, 0, goalZ) > 0.2 || this.lane(s, o.x, o.z, o.x > 0 ? <f32>-2.6 : 2.6, goalZ) > 0.2;
            let want: f32 = dist < 13 ? <f32>0.97 : dist < 18 ? <f32>0.92 : dist < 21 ? <f32>0.75 : <f32>0.42;
            if (this.random() < want * (open ? <f32>1 : 0.5)) {
                this.shootAt(o, close);
                return;
            }
        }
        let best: Man? = null;
        let top: f32 = close < 2.2 ? <f32>1 : close < 4 ? <f32>5.0 : <f32>8.5;
        let high = false;
        for (let k = 0; k < kTeam; k++) {
            let m = this.men[s * kTeam + k];
            if (m === o || m.down || (k == 0 && u > 22)) {
                continue;
            }
            let d = m.gap(o.x, o.z);
            if (d < 4.5 || d > 34) {
                continue;
            }
            let ahead = up(s, m.z) - u;
            let lead = d * 0.055;
            let x = m.x + m.vx * lead;
            let z = m.z + m.vz * lead;
            let near = this.nearest(1 - s, x, z);
            let room = near != null ? Mathf.min(near.gap(x, z), 8) : 8;
            // He sees who is offside, but not always how much.
            if (this.beyond(m) > this.random() * 3.2) {
                continue;
            }
            let lane = this.lane(s, o.x, o.z, x, z);
            let score = clampf(ahead, -12, 16) * 0.40 + room * 1.1 + Mathf.min(lane, 2.5) * 2.4 - d * 0.10 + this.random() * 2.5 + (m.runFor > 0.3 ? <f32>4.5 : 0);
            let loft = lane < 0.5;
            if (loft) {
                if (d < 11) {
                    continue;
                }
                score -= room > 4 ? <f32>1.5 : 6;
            }
            if (Mathf.abs(o.x) > 12 && u > kLong - 18 && Mathf.abs(m.x) < 8 && up(s, m.z) > kLong - 13) {
                score += 7; // a cross
                loft = true;
            }
            if (k == 0) {
                score -= 5;
            }
            if (score > top) {
                top = score;
                best = m;
                high = loft;
            }
        }
        if (best != null) {
            this.passTo(o, best, high, best.runFor > 0.3 && up(s, best.z) > u ? <f32>3.5 : 0);
            return;
        }
        if (foe != null && close < 2.6 && close > 1.0 && this.random() < 0.22) {
            this.trick(o, foe, this.random() < 0.5);
        }
    }

    // A restart that nobody has taken yet.
    private playIn(o: Man): void {
        let s = o.side;
        if (this.restart == Restart.penalty) {
            this.shootAt(o, 9);
            return;
        }
        if (this.restart == Restart.corner) {
            let x = (o.x > 0 ? <f32>1 : -1) * (-2 + this.random() * 6);
            let to = this.nearest(s, x, up(s, kLong - 6));
            if (to != null) {
                this.passTo(o, to, true, 0);
                return;
            }
        }
        if (this.restart == Restart.freeKick && o.gap(0, up(s, kLong)) < 25 && Mathf.abs(o.x) < 13) {
            this.shootAt(o, 5);
            return;
        }
        let best: Man? = null;
        let top: f32 = -99;
        for (let k = 1; k < kTeam; k++) {
            let m = this.men[s * kTeam + k];
            let d = m.gap(o.x, o.z);
            if (m === o || m.out || d < 3.5 || d > (this.restart == Restart.throwIn ? <f32>14 : 40)) {
                continue;
            }
            if (!this.lawful && this.beyond(m) > 0) {
                continue;
            }
            let near = this.nearest(1 - s, m.x, m.z);
            let room = near != null ? Mathf.min(near.gap(m.x, m.z), 8) : 8;
            let score = room * 1.4 - d * 0.12 + this.random() * 4 + (up(s, m.z) - up(s, o.z)) * (this.restart == Restart.kickOff ? <f32>-0.4 : 0.1)
                + Mathf.min(this.lane(s, o.x, o.z, m.x, m.z), 1.5) * 1.5;
            if (score > top) {
                top = score;
                best = m;
            }
        }
        if (best == null) {
            best = this.fit(s, o.n == 6 ? 5 : 6);
        }
        let d = best.gap(o.x, o.z);
        this.passTo(o, best, d > 20 || (d > 11 && this.lane(s, o.x, o.z, best.x, best.z) < 0.8), 0);
    }

    // ---- Kicks ----

    // To a man, `ahead` metres in front of him towards their goal.
    passTo(o: Man, to: Man, high: bool, ahead: f32): void {
        let d = to.gap(o.x, o.z);
        let lead = clampf(d * 0.055, 0.1, 1.3);
        let s: f32 = o.side == 0 ? -1 : 1;
        this.aim = to;
        this.passAt(o, to.x + to.vx * lead, to.z + to.vz * lead + s * ahead, high);
        if (ahead > 2) {
            to.runX = o.aimX;
            to.runZ = o.aimZ;
            to.runFor = 1.6;
        }
    }

    passAt(o: Man, x: f32, z: f32, high: bool): void {
        o.aimX = clampf(x, -kWide + 0.7, kWide - 0.7);
        o.aimZ = clampf(z, 1.5, kLong - 1.5);
        let toss = this.restart == Restart.throwIn || (this.hands && o.gap(x, z) < 20);
        o.start(toss ? Deed.toss : high || this.hands ? Deed.loft : Deed.pass, toss ? <f32>0.62 : high ? <f32>0.62 : <f32>0.48);
        this.strideInto(o);
    }

    // Which foot, and round to where the ball will go.
    private strideInto(o: Man): void {
        let dir = Mathf.atan2(o.aimX - o.x, o.aimZ - o.z);
        o.right = wrap(dir - o.look) > -0.9;
        if (o.speed < 2.5) {
            o.look = dir;
        }
        this.goFor = 0;
    }

    private shootAt(o: Man, close: f32): void {
        let s = o.side;
        let goalZ = up(s, kLong);
        let keeper = this.men[(1 - s) * kTeam];
        let dist = o.gap(0, goalZ);
        let side: f32 = keeper.x > 0.25 ? <f32>-1 : keeper.x < -0.25 ? <f32>1 : this.random() < 0.5 ? <f32>-1 : <f32>1;
        let x = side * (1.7 + this.random() * 1.7) + this.spread() * (0.4 + dist * 0.095 + (close < 2 ? <f32>0.9 : 0));
        let bend = dist > 13 && this.random() < 0.6 ? side : 0;
        let chip = keeper.gap(0, goalZ) > 5.5 && dist > 9 && this.random() < 0.6;
        this.shoot(o, x, 0.05 + this.random() * 0.45 + this.spread() * 0.12, chip ? Shot.chip : bend != 0 ? Shot.curve : Shot.power, bend < 0);
    }

    // At the goal, to cross its line at `x`. A curve goes out and comes back;
    // it bends to the left when `left`.
    shoot(o: Man, x: f32, power: f32, shot: Shot, left: bool): void {
        o.aimX = x;
        o.aimZ = up(o.side, kLong);
        o.start(Deed.shoot, 0.72);
        this.strideInto(o);
        if (shot == Shot.curve) {
            // The inside of the right foot bends it to his left.
            o.right = left == (o.side == 0);
        }
        this.shot = shot;
        this.shotPower = clampf(power, 0, 1);
        this.aim = null;
    }

    // The boot meets the ball.
    private release(o: Man): void {
        o.done = true;
        this.spy(o);
        let b = this.ball;
        let from = b.pos;
        if (this.hands) {
            from = Vector.xyz(o.x + Mathf.sin(o.look) * 0.5, o.deed == Deed.toss ? <f32>2.0 : 0.5, o.z + Mathf.cos(o.look) * 0.5);
        }
        b.pos = from;
        b.wobble = 0;
        b.time = 0;
        b.touched = false;
        this.shotOn = o.deed == Deed.shoot;
        this.planned = false;
        this.saves = false;
        this.react = 0.13 + this.random() * 0.12;
        if (o.deed == Deed.shoot) {
            let away = o.side == 1;
            b.pos = Vector.xyz(from.x, kBallRadius, from.z);
            if (away) {
                turnRound(b);
            }
            let dx = (away ? -o.aimX : o.aimX) - b.pos.x;
            let dz = 0 - b.pos.z;
            let d = Mathf.max(Mathf.sqrt(dx * dx + dz * dz), 0.1);
            kick(b, this.shot, o.right, this.shotPower, dx / d, dz / d, this.random() * 6);
            if (away) {
                turnRound(b);
            }
            this.shots[o.side]++;
            if (Mathf.abs(o.aimX) < kGoalHalf) {
                this.aimed[o.side]++;
            }
            this.tell(What.shot, o.id);
        } else {
            let to = this.aim;
            if (o.deed == Deed.pass) {
                this.roll(from, o.aimX, o.aimZ, to != null && to.runFor > 0 ? <f32>4.6 : 7.0);
            } else {
                this.lob(from, o.aimX, o.aimZ, o.deed == Deed.toss);
            }
            this.passes[o.side]++;
            this.tell(What.kick, o.id);
        }
        this.owner = null;
        this.hands = false;
        this.restart = Restart.none;
        this.last = o;
        this.flown = 0;
        this.stale = 9;
        this.press = 0;
    }

    // Along the grass, to get there with `left` metres a second.
    private roll(from: Vector, x: f32, z: f32, left: f32): void {
        let dx = x - from.x;
        let dz = z - from.z;
        let d = Mathf.max(Mathf.sqrt(dx * dx + dz * dz), 0.1);
        let k: f32 = 0.84 / 0.0125;
        let v = Mathf.min(Mathf.max((left + k) * Mathf.exp(0.0125 * d) - k, 8), 25);
        let b = this.ball;
        b.pos = Vector.xyz(from.x, kBallRadius, from.z);
        b.vel = Vector.xyz(dx / d * v, 0, dz / d * v);
        b.spin = Vector.xyz(b.vel.z / kBallRadius, 0, -b.vel.x / kBallRadius);
    }

    // Through the air, to come down there.
    private lob(from: Vector, x: f32, z: f32, thrown: bool): void {
        let dx = x - from.x;
        let dz = z - from.z;
        let d = Mathf.max(Mathf.sqrt(dx * dx + dz * dz), 0.1);
        let t = thrown ? 0.35 + d * 0.040 : 0.62 + d * 0.036;
        let want: f32 = 0.7;
        let vy = (want - from.y) / t + 0.5 * kGravity * t;
        let v = d / t;
        let p = this.probe;
        for (let i = 0; i < 4; i++) {
            p.pos = from;
            p.vel = Vector.xyz(v, vy, 0);
            p.spin = Vector.xyz(0, 0, 0);
            p.wobble = 0;
            let time: f32 = 0;
            while (time < t) {
                p.fly(0.02);
                time += 0.02;
            }
            let went = p.pos.x - from.x;
            v *= clampf(d / Mathf.max(went, 0.1), 0.7, 1.5);
            vy += (want - p.pos.y) / t;
        }
        let b = this.ball;
        b.pos = from;
        b.vel = Vector.xyz(dx / d * v, vy, dz / d * v);
        b.spin = Vector.xyz(0, 0, 0);
    }

    // ---- One against one ----

    // A trick past `foe`, or a sprint when nobody is near.
    trick(o: Man, foe: Man?, right: bool): void {
        let gap: f32 = foe != null ? foe.gap(o.x, o.z) : 99;
        if (foe == null || gap > 4.6 || foe.keeper) {
            o.burst = 1.4;
            return;
        }
        let dx = foe.x - o.x;
        let dz = foe.z - o.z;
        // Only a man in front of him can be sent the wrong way.
        let s: f32 = o.side == 0 ? -1 : 1;
        let ahead = dz * s > -0.5;
        if (!ahead) {
            o.burst = 1.4;
            return;
        }
        let skills: Array<Skill> = [
            Skill.stepRight, Skill.stepLeft, Skill.roulette, Skill.elastico, Skill.cruyff, Skill.nutmeg, Skill.rainbow];
        o.skill = skills[<i32>(this.random() * 6.99)];
        o.start(Deed.skill, 1.02);
        o.look = Mathf.atan2(dx, dz);
        this.trickDir = right ? 1 : -1;
        // Out of play is no way past.
        let rx = -Mathf.cos(o.look) * this.trickDir;
        if (Mathf.abs(o.x + rx * 2.4) > kWide - 0.6) {
            this.trickDir = -this.trickDir;
        }
        if (o.skill == Skill.stepRight) {
            this.trickDir = 1;
        } else if (o.skill == Skill.stepLeft) {
            this.trickDir = -1;
        }
        o.right = this.trickDir > 0;
        this.trickX = o.x;
        this.trickZ = o.z;
        this.trickGap = clampf(gap, 1.2, 2.6);
        this.trickFoe = foe.id;
        // Best with a little room: too close and he sees it, too far and he waits.
        let fit = 1 - clampf(Mathf.abs(gap - 2.2) / 2.4, 0, 1);
        this.trickOk = this.random() < (o.side == 0 && this.human ? 0.55 + 0.35 * fit : 0.35 + 0.25 * fit);
        o.free = 1.0;
        this.goFor = 0;
        this.tell(What.trick, o.id);
    }

    // Goes in on the man with the ball.
    goIn(m: Man, o: Man, slide: bool, chance: f32): void {
        m.start(slide ? Deed.slide : Deed.tackle, slide ? <f32>1.15 : <f32>0.55);
        m.look = Mathf.atan2(this.ball.pos.x - m.x, this.ball.pos.z - m.z);
        m.cool = 1.6;
        if (slide) {
            m.vx = Mathf.sin(m.look) * 6.4;
            m.vz = Mathf.cos(m.look) * 6.4;
        }
        if (o.free > 0) {
            chance *= 0.25;
        }
        // From behind it is more often the man than the ball.
        let behind = Mathf.cos(wrap(m.look - o.look)) > 0.4;
        let foul: f32 = (slide ? <f32>0.20 : <f32>0.075) + (behind ? <f32>0.10 : <f32>0);
        if (this.scenes && o.side == 0 && this.direct(o.x, o.z) && !this.inBox(m.side, o.x, o.z)) {
            foul += 0.40; // they would rather bring you down here than let you through
        }
        let luck = this.random();
        if (luck < foul) {
            this.foul(m, o, slide, behind);
            return;
        }
        if (luck < foul + chance) {
            this.flags = 0;
            this.tell(What.won, m.id);
            let b = this.ball;
            o.start(slide ? Deed.fall : Deed.stumble, slide ? <f32>1.5 : <f32>0.7);
            o.right = this.random() < 0.5;
            this.last = m;
            if (slide || this.random() < 0.4) {
                // Knocked away.
                let a = m.look + this.spread() * 0.9;
                let v: f32 = 4 + this.random() * 3;
                b.vel = Vector.xyz(Mathf.sin(a) * v, 0.6, Mathf.cos(a) * v);
                b.pos = Vector.xyz(b.pos.x, kBallRadius, b.pos.z);
                this.owner = null;
                this.aim = null;
                this.flown = slide ? 0 : 0.3;
                this.stale = 9;
                this.shotOn = false;
            } else {
                this.take(m);
                m.free = 0.8;
            }
        } else {
            o.free = 0.9;
            if (!slide) {
                m.long = 0.95; // off balance for a while
            }
        }
    }

    private foul(m: Man, o: Man, slide: bool, behind: bool): void {
        this.fouls[m.side]++;
        m.fouls++;
        o.start(Deed.fall, 1.9);
        o.right = this.random() < 0.5;
        this.tell(What.foul, m.id);
        let pen = this.inBox(m.side, o.x, o.z);
        this.stop(pen ? Restart.penalty : Restart.freeKick, o.side, pen ? <f32>0 : o.x, pen ? up(o.side, kLong - kSpotOut) : o.z);
        this.announce(pen ? "Penalty" : "Foul");
        // How bad was it? Worse from behind, off his feet, and again and again.
        let bad: f32 = slide ? (behind ? <f32>0.70 : 0.42) : (behind ? <f32>0.22 : 0.10);
        let luck = this.random();
        let card = luck < bad || m.fouls > 2 ? Card.yellow : Card.none;
        let clear = up(o.side, o.z) > kLong - 24 && Mathf.abs(o.x) < 10 && !this.covered(m, o);
        if ((clear && !pen && luck < 0.5) || (slide && behind && luck < 0.10)) {
            card = Card.red;
        }
        if (card == Card.yellow && m.yellow) {
            card = Card.second;
        }
        if (card > Card.yellow && this.reds[m.side] >= 4) {
            card = Card.none; // seven must be left to play
        }
        // The referee comes to where the man ends up, on the side away from the one he brought down.
        let x = clampf(m.x + m.vx * 0.4, -kWide + 2, kWide - 2);
        this.meetSide = o.x > x ? -1 : 1;
        this.meetX = x + this.meetSide * 1.15;
        this.meetZ = clampf(m.z + m.vz * 0.4 - 0.55, 3, kLong - 3);
        this.booked = m.id;
        this.cardAt = 2.1;
        this.card = card;
        this.hold = card != Card.none ? 4.3 : pen ? 2.6 : 1.9;
    }

    // Whether anyone but `m` and the keeper is between `o` and the goal.
    private covered(m: Man, o: Man): bool {
        for (let k = 1; k < kTeam; k++) {
            let d = this.men[m.side * kTeam + k];
            if (d !== m && !d.out && up(o.side, d.z) > up(o.side, o.z) - 1 && Mathf.abs(d.x - o.x * 0.6) < 13) {
                return true;
            }
        }
        return false;
    }

    // The card goes up.
    private show(m: Man): void {
        if (this.card == Card.yellow) {
            m.yellow = true;
            this.yellows[m.side]++;
            this.announce("Yellow card");
            this.tell(What.yellow, m.id);
            return;
        }
        if (this.card == Card.second) {
            this.yellows[m.side]++;
        }
        this.reds[m.side]++;
        this.announce(this.card == Card.second ? "Second yellow: off" : "Red card");
        this.tell(What.red, m.id);
    }

    // The ball came to a man who was offside when it was played.
    private stray(m: Man): void {
        this.offsides[m.side]++;
        this.tell(What.offside, m.id);
        this.stop(Restart.freeKick, 1 - m.side, clampf(m.x, -kWide + 1, kWide - 1), clampf(m.z, 1.5, kLong - 1.5));
        this.announce("Offside");
        this.offside = true;
        this.booked = m.id;
        this.hold = 3.2;
    }

    // ---- Out of play and back ----

    stop(kind: Restart, side: i32, x: f32, z: f32): void {
        this.enter(Stage.dead);
        this.restart = kind;
        this.dueSide = side;
        this.dueX = x;
        this.dueZ = z;
        this.owner = null;
        this.aim = null;
        this.hands = false;
        this.shotOn = false;
        this.goFor = 0;
        this.huntFor = 0;
        this.flags = 0;
        this.offside = false;
        this.card = Card.none;
        this.booked = -1;
        this.hold = 1.5;
        for (let i = 0; i < kMen; i++) {
            this.men[i].runFor = 0;
        }
        this.taker = side * kTeam;
        if (kind == Restart.penalty) {
            this.taker = this.fit(side, 9).id;
        } else if (kind != Restart.goalKick) {
            let best: f32 = 999;
            for (let k = 1; k < kTeam; k++) {
                let m = this.men[side * kTeam + k];
                let d = m.gap(x, z) + (m.busy ? <f32>6 : 0);
                if (d < best && !m.out) {
                    best = d;
                    this.taker = m.id;
                }
            }
        }
    }

    // Until the taker stands over the ball.
    private wait(): void {
        let t = this.men[this.taker];
        if (this.age > 0.9 && this.last != null) {
            // The ball comes back from wherever it went.
            this.ball.place(this.dueX, this.dueZ);
            this.last = null;
            this.inside = false;
        }
        // Sent off, he goes a moment after he has seen the card.
        if (this.card > Card.yellow && this.age > this.cardAt + 1.3 && !this.men[this.booked].out) {
            let m = this.men[this.booked];
            m.out = true;
            m.deed = Deed.none;
        }
        let ready = t.gap(t.toX, t.toZ) < 0.35 && !t.busy;
        if (this.age > this.hold && (ready || this.age > this.hold + 1.9)) {
            if (this.scenes && this.restart == Restart.freeKick && this.dueSide == 0 && this.direct(this.dueX, this.dueZ)) {
                this.hero = this.taker;
                this.foes = this.wallMen();
                this.found(Chance.freeKick);
                return;
            }
            let set = this.restart == Restart.penalty ? (this.dueSide == 0 ? Chance.penalty : Chance.save)
                : this.restart == Restart.corner && this.dueSide == 0 ? Chance.corner : Chance.none;
            if (this.scenes && set != Chance.none) {
                this.hero = this.dueSide == 0 ? this.taker : 0;
                this.foes = [this.dueSide == 0 ? 11 : this.taker];
                this.found(set);
                return;
            }
            t.x = t.toX;
            t.z = t.toZ;
            t.vx = 0;
            t.vz = 0;
            t.deed = Deed.none;
            t.look = this.restart == Restart.throwIn ? (this.dueX > 0 ? -Mathf.PI * 0.5 : Mathf.PI * 0.5)
                : this.restart == Restart.corner ? Mathf.atan2(-this.dueX, 0) : t.side == 0 ? Mathf.PI : <f32>0;
            this.owner = t;
            this.held = 0;
            this.last = t;
            this.hands = this.restart == Restart.throwIn;
            this.stage = Stage.play;
            this.age = 0;
        }
    }

    // ---- Moments with a scene of their own ----

    // Near enough to the goal you attack to shoot from there.
    direct(x: f32, z: f32): bool {
        return Mathf.sqrt(x * x + z * z) < kDirect;
    }

    private found(what: Chance): void {
        this.chance = what;
        this.goFor = 0;
        this.huntFor = 0;
        this.tell(What.chance, this.hero);
    }

    // Four of the other side, the tall ones from the back first.
    private wallMen(): Array<i32> {
        let from: StaticArray<i32> = [2, 3, 9, 6, 5, 7, 1, 4, 8, 10];
        let four: Array<i32> = [];
        for (let i = 0; i < from.length && four.length < 4; i++) {
            if (!this.men[kTeam + from[i]].out) {
                four.push(kTeam + from[i]);
            }
        }
        return four;
    }

    // Is the man on the ball alone with one of the others, or does he face three?
    private spot(): void {
        let o = this.owner;
        if (o == null || this.hands || o.keeper || o.busy || this.held < 0.30 || this.restart != Restart.none || Mathf.abs(o.x) > 15) {
            return;
        }
        let far = up(o.side, o.z);
        if (far < kLong - 40 || far > kLong - 15) {
            return;
        }
        // Who is between him and the goal, nearest first.
        let other = 1 - o.side;
        let ahead = this.near(o, other, 0.4, 30, 12);
        let first = ahead.length > 0 ? this.men[ahead[0]].gap(o.x, o.z) : 99;
        if (first > 8.5) {
            return;
        }
        if (o.side == 0) {
            // The rest may be on the other wing.
            let one = this.near(o, other, 0.4, 30, 8);
            if (one.length == 1 || ahead.length == 3) {
                this.hero = o.id;
                this.foes = one.length == 1 ? one : ahead;
                this.found(one.length == 1 ? Chance.attackOne : Chance.attackThree);
            }
            return;
        }
        let mates = this.near(o, 1, -7, 14, 15);
        if (ahead.length <= 2 && mates.length >= 2) {
            this.hero = ahead[0];
            this.foes = [o.id, mates[0], mates[1]];
            this.found(Chance.defendThree);
        } else if (ahead.length == 1) {
            this.hero = ahead[0];
            this.foes = [o.id];
            this.found(Chance.defendOne);
        }
    }

    // The men of `side` from `from` to `to` metres further on than `o`, and not
    // more than `wide` beside him.
    private near(o: Man, side: i32, from: f32, to: f32, wide: f32): Array<i32> {
        let list: Array<i32> = [];
        let far = up(o.side, o.z);
        for (let k = 1; k < kTeam; k++) {
            let m = this.men[side * kTeam + k];
            let on = up(o.side, m.z) - far;
            if (m === o || m.out || on < from || on > to || Mathf.abs(m.x - o.x) > wide) {
                continue;
            }
            let at = list.length;
            while (at > 0 && this.men[list[at - 1]].gap(o.x, o.z) > m.gap(o.x, o.z)) {
                at--;
            }
            list.push(m.id);
            for (let i = list.length - 1; i > at; i--) {
                list[i] = list[i - 1];
            }
            list[at] = m.id;
        }
        return list;
    }

    // The scene is over: `man` scored, or won the ball. The match goes on from there.
    settle(end: Ending, man: i32): void {
        if (this.chance == Chance.none) {
            return;
        }
        let side = theirs(this.chance) ? 1 : 0;
        this.chance = Chance.none;
        this.lull = kLull;
        this.minute = Mathf.min(this.minute + 0.5, this.second ? <f32>90 : 45);
        this.events = [];
        this.runFree();
        if (end != Ending.lost) {
            this.shots[side]++;
            this.aimed[side] += end == Ending.wide ? 0 : 1;
        }
        if (end == Ending.goal) {
            this.goals[side]++;
            this.scored = side;
            this.scorer = man;
            this.ownGoal = false;
            this.by[man]++;
            this.lineUp(1 - side);
            this.enter(Stage.play);
            this.tell(What.start, -1);
            return;
        }
        if (end == Ending.wide) {
            this.stop(Restart.goalKick, 1 - side, this.random() < 0.5 ? <f32>3 : -3, up(1 - side, 4.2));
            this.age = 1; // the ball is there already
            this.ball.place(this.dueX, this.dueZ);
            this.last = null;
            return;
        }
        // Somebody of the other side has it: the keeper in his hands, or the man who won it.
        let m = this.men[end == Ending.saved ? (1 - side) * kTeam : man];
        if (end == Ending.saved) {
            m.x = 0;
            m.z = up(m.side, 2.5);
            m.look = m.side == 0 ? Mathf.PI : 0;
        }
        this.enter(Stage.play);
        this.ball.place(m.x, m.z + (m.side == 0 ? <f32>-0.5 : 0.5));
        this.take(m);
        m.free = 1.2;
    }

    // Nobody is on the ground or on his way any more.
    private runFree(): void {
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            m.deed = Deed.none;
            m.runFor = 0;
            m.vx = 0;
            m.vz = 0;
            m.cool = 1;
        }
        this.restart = Restart.none;
        this.owner = null;
        this.aim = null;
        this.hands = false;
        this.shotOn = false;
        this.inside = false;
        this.flags = 0;
        this.offside = false;
        this.card = Card.none;
    }

    // ---- Bodies ----

    private move(dt: f32): void {
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            m.free = Mathf.max(0, m.free - dt);
            m.cool = Mathf.max(0, m.cool - dt);
            m.burst = Mathf.max(0, m.burst - dt);
            let wx = m.toX - m.x;
            let wz = m.toZ - m.z;
            let d = Mathf.sqrt(wx * wx + wz * wz);
            let v = Mathf.min(m.pace * m.quick, d * 6);
            let quick: f32 = 17;   // how fast he can change it, m/s2
            if (m.deed != Deed.none) {
                m.age += dt;
                v = this.act(m, dt, v);
                if (m.deed == Deed.skill) {
                    continue;
                }
                quick = m.down ? 7 : 14;
            }
            let tx: f32 = d > 0.02 ? wx / d * v : 0;
            let tz: f32 = d > 0.02 ? wz / d * v : 0;
            if (m.deed == Deed.dive) {
                continue; // keep() moves him
            }
            let ax = tx - m.vx;
            let az = tz - m.vz;
            let a = Mathf.sqrt(ax * ax + az * az);
            let k = a > quick * dt ? quick * dt / a : 1;
            m.vx += ax * k;
            m.vz += az * k;
            m.x += m.vx * dt;
            m.z += m.vz * dt;
            // He looks where he runs, and at the ball when he does not.
            if (m.deed == Deed.none) {
                let go = m.speed;
                let bx = this.ball.pos.x - m.x;
                let bz = this.ball.pos.z - m.z;
                let see = Mathf.atan2(bx, bz);
                let way = go > 0.3 ? Mathf.atan2(m.vx, m.vz) : see;
                if (m !== this.owner) {
                    way = see + wrap(way - see) * smooth01((go - 1.2) / 2.6);
                } else if (go < 0.8) {
                    way = m.look;
                }
                m.look += wrap(way - m.look) * Mathf.min(1, dt * 9);
            }
        }
        // Nobody stands in another.
        for (let i = 0; i < kMen; i++) {
            let a = this.men[i];
            for (let j = i + 1; j < kMen; j++) {
                let b = this.men[j];
                let dx = b.x - a.x;
                let dz = b.z - a.z;
                if (Mathf.abs(dx) > 0.7 || Mathf.abs(dz) > 0.7) {
                    continue;
                }
                let d = Mathf.sqrt(dx * dx + dz * dz);
                if (d < 0.7 && d > 0.001 && !a.down && !b.down) {
                    let push = (0.7 - d) * 0.5 * Mathf.min(1, dt * 14);
                    a.x -= dx / d * push;
                    a.z -= dz / d * push;
                    b.x += dx / d * push;
                    b.z += dz / d * push;
                }
            }
        }
        let o = this.owner;
        if (o != null && this.restart == Restart.none) {
            o.x = clampf(o.x, -kWide + 0.35, kWide - 0.35);
            o.z = clampf(o.z, 0.5, kLong - 0.5);
        }
    }

    // Goes on with what he is doing; returns how fast he may run meanwhile.
    private act(m: Man, dt: f32, v: f32): f32 {
        if (m.age >= m.long) {
            if (m.deed == Deed.skill) {
                m.vx = Mathf.sin(m.look) * 5;
                m.vz = Mathf.cos(m.look) * 5;
                m.burst = 0.7;
            }
            m.deed = Deed.none;
            return v;
        }
        switch (m.deed) {
            case Deed.pass:
            case Deed.loft:
            case Deed.shoot:
            case Deed.toss: {
                let wind: f32 = m.deed == Deed.pass ? <f32>0.13 : m.deed == Deed.toss ? <f32>0.26 : <f32>0.20;
                if (!m.done && m === this.owner) {
                    if (m.age >= wind) {
                        this.release(m);
                    }
                }
                let to = Mathf.atan2(m.aimX - m.x, m.aimZ - m.z);
                m.look += wrap(to - m.look) * Mathf.min(1, dt * 14);
                return m.done ? v * 0.5 : Mathf.min(v, m.speed * 0.9);
            }
            case Deed.skill:
                this.dance(m);
                return 0;
            case Deed.slide:
            case Deed.fall:
            case Deed.stumble:
                return 0;
            case Deed.dive:
                return 0;
            default:
                return v * 0.6;
        }
    }

    // Where a trick has got to.
    private dance(m: Man): void {
        let u = m.age / m.long;
        let w = this.way;
        travel(m.skill, this.trickDir, u, this.trickGap, this.trickOk, w);
        let fx = Mathf.sin(m.look);
        let fz = Mathf.cos(m.look);
        let x = clampf(this.trickX + fx * w.along - fz * w.side, -kWide + 0.35, kWide - 0.35);
        let z = clampf(this.trickZ + fz * w.along + fx * w.side, 0.5, kLong - 0.5);
        m.vx = (x - m.x) * 60;
        m.vz = (z - m.z) * 60;
        m.x = x;
        m.z = z;
        if (m === this.owner) {
            this.ball.pos = Vector.xyz(this.trickX + fx * w.ballAlong - fz * w.ballSide, kBallRadius + w.ballUp, this.trickZ + fz * w.ballAlong + fx * w.ballSide);
        }
        if (!m.done && u > 0.40) {
            m.done = true;
            let foe = this.men[this.trickFoe];
            if (this.trickOk) {
                if (!foe.busy) {
                    foe.start(Deed.stumble, 1.25);
                    foe.right = this.trickDir < 0;
                    foe.look = m.look + Mathf.PI;
                }
            } else if (m === this.owner && foe.gap(m.x, m.z) < 3) {
                m.start(Deed.stumble, 0.7);
                this.take(foe);
                foe.free = 0.7;
                this.tell(What.won, foe.id);
            }
        }
    }

    // ---- The ball ----

    take(m: Man): void {
        let to = this.aim;
        let from = this.last;
        if (from != null && from.side == m.side && from !== m && to != null) {
            this.reached[m.side]++;
        }
        this.owner = m;
        this.last = m;
        this.aim = null;
        this.shotOn = false;
        this.held = 0;
        this.press = 0;
        this.goFor = 0;
        this.think = 0.25 + this.random() * 0.4;
        this.flags = 0;
        this.hands = m.keeper && this.inBox(m.side, m.x, m.z);
        m.runFor = 0;
        this.ball.vel = Vector.xyz(m.vx, 0, m.vz);
    }

    private carry(dt: f32): void {
        let b = this.ball;
        let o = this.owner;
        this.flown += dt;
        if (o == null) {
            this.rest += dt;
            let from = b.pos;
            while (this.rest >= kStep) {
                this.rest -= kStep;
                this.step();
            }
            b.turn(dt);
            if (this.stage == Stage.play && (!this.staged || this.loose)) {
                this.collect(from);
            }
            return;
        }
        if (this.hands) {
            return; // the picture puts it between his palms
        }
        if (o.deed != Deed.skill && this.restart == Restart.none) {
            // He runs on to it and knocks it ahead, again and again.
            let go = o.speed;
            let beat = Mathf.sin(this.steps * (3.4 + go * 0.9));
            let ahead = 0.40 + clampf(go * 0.055, 0, 0.42) * (0.6 + 0.5 * beat);
            let side: f32 = o.right ? -0.10 : 0.10;
            let sin = Mathf.sin(o.look);
            let cos = Mathf.cos(o.look);
            let x = o.x + sin * ahead + cos * side;
            let z = o.z + cos * ahead - sin * side;
            let k = 1 - Mathf.exp(-dt * 15);
            let nx = b.pos.x + o.vx * dt + (x - b.pos.x - o.vx * dt) * k;
            let nz = b.pos.z + o.vz * dt + (z - b.pos.z - o.vz * dt) * k;
            let y = b.pos.y + (kBallRadius - b.pos.y) * Mathf.min(1, dt * 12);
            b.vel = Vector.xyz((nx - b.pos.x) / dt, 0, (nz - b.pos.z) / dt);
            b.pos = Vector.xyz(nx, y, nz);
        }
        b.spin = Vector.xyz(b.vel.z / kBallRadius, 0, -b.vel.x / kBallRadius);
        b.turn(dt);
        // Somebody at his feet long enough goes in.
        if (this.restart != Restart.none || this.stage != Stage.play) {
            return;
        }
        let foe = this.nearest(1 - o.side, b.pos.x, b.pos.z);
        if (foe == null || foe.gap(b.pos.x, b.pos.z) > 1.25 || o.free > 0) {
            this.press = Mathf.max(0, this.press - dt);
            return;
        }
        this.press += dt;
        // Your own men wait for your word while you play.
        let waits: f32 = foe.side == 0 && this.human ? <f32>0.9 : o.side == 0 && this.human ? <f32>0.45 : <f32>0.45;
        if (this.press > waits && foe.cool <= 0 && !foe.busy) {
            this.press = 0;
            this.goIn(foe, o, this.random() < 0.18, o.side == 0 && this.human ? 0.36 : 0.38);
        }
    }

    // One step of the flight: grass, frames, nets, and the lines.
    private step(): void {
        let b = this.ball;
        let before = b.pos;
        b.fly(kStep);
        if (b.ground() != 0 && b.vel.length() > 7) {
            this.tell(What.bounce, -1);
        }
        let away = b.pos.z > kLong * 0.5; // near your own goal
        if (Mathf.min(b.pos.z, kLong - b.pos.z) > 0.7) {
            return;
        }
        if (away) {
            turnRound(b);
            before = Vector.xyz(-before.x, before.y, kLong - before.z);
        }
        let post = false;
        if (Mathf.abs(b.pos.z) < 0.5) {
            post = b.frame() == kHitPost;
        }
        if (before.z > 0 && b.pos.z <= 0) {
            this.inside = Mathf.abs(b.pos.x) < kGoalHalf && b.pos.y < kGoalHeight;
        } else if (before.z <= 0 && b.pos.z > 0) {
            this.inside = false;
        }
        b.net(this.inside, kStep);
        let deep = b.pos.z;
        if (away) {
            turnRound(b);
        }
        if (post) {
            this.stale = 9;
            this.planned = false;
            this.react = this.flown + 0.1;
            this.tell(What.post, -1);
        }
        if (this.stage == Stage.play && this.inside && deep < -kBallRadius) {
            this.score(away ? 1 : 0);
        }
    }

    private score(side: i32): void {
        this.goals[side]++;
        this.scored = side;
        let l = this.last;
        this.ownGoal = l == null || l.side != side;
        this.scorer = l == null ? side * kTeam + 9 : this.ownGoal ? this.nearest(side, this.ball.pos.x, this.ball.pos.z)!.id : l.id;
        this.by[this.scorer] += this.ownGoal ? 0 : 1;
        this.enter(Stage.goal);
        this.owner = null;
        this.aim = null;
        this.shotOn = false;
        this.goFor = 0;
        this.huntFor = 0;
        this.tell(What.goal, this.scorer);
    }

    // Who gets to a loose ball, or in its way; and whether it is out.
    private collect(from: Vector): void {
        let b = this.ball;
        let p = b.pos;
        let l = this.last;
        let side = l != null ? l.side : 0;
        if (!this.inside) {
            if (Mathf.abs(p.x) > kWide + kBallRadius) {
                this.stop(Restart.throwIn, 1 - side, (p.x > 0 ? <f32>1 : -1) * (kWide + 0.1), clampf(p.z, 1.5, kLong - 1.5));
                this.announce("Throw-in");
                this.tell(What.out, -1);
                return;
            }
            if (p.z < -0.2 || p.z > kLong + 0.2) {
                let end = p.z < 0 ? 1 : 0; // whose goal line that is
                if (side == end) {
                    this.corners[1 - end]++;
                    this.stop(Restart.corner, 1 - end, (p.x > 0 ? <f32>1 : <f32>-1) * (kWide - 0.25), p.z < 0 ? <f32>0.25 : kLong - 0.25);
                    this.announce("Corner");
                    this.tell(What.out, -1);
                } else {
                    this.stop(Restart.goalKick, end, p.x > 0 ? <f32>3 : -3, up(end, 4.2));
                    this.announce("Goal kick");
                    this.tell(What.out, -1);
                }
                return;
            }
        }
        let sx = p.x - from.x;
        let sz = p.z - from.z;
        let s2 = sx * sx + sz * sz;
        let best: Man? = null;
        let gap: f32 = 9;
        for (let i = 0; i < kMen; i++) {
            let m = this.men[i];
            if (m.down || (m === l && this.flown < 0.45)) {
                continue;
            }
            let u = s2 > 0.0001 ? clampf(((m.x - from.x) * sx + (m.z - from.z) * sz) / s2, 0, 1) : 1;
            let d = m.gap(from.x + sx * u, from.z + sz * u);
            let y = from.y + (p.y - from.y) * u;
            let safe = m.keeper && this.inBox(m.side, m.x, m.z);
            if (this.shotOn && (m.side == side || (safe && this.planned))) {
                continue;
            }
            if (d < (safe ? <f32>1.0 : this.shotOn ? <f32>0.40 : <f32>0.66) && y < (safe ? <f32>2.4 : <f32>2.15) && d < gap) {
                gap = d;
                best = m;
            }
        }
        if (best == null) {
            return;
        }
        let v = b.vel.length();
        let m = best;
        if (this.flagged(m)) {
            this.stray(m);
            return;
        }
        let friend = m.side == side;
        if (m.keeper && this.inBox(m.side, m.x, m.z)) {
            this.take(m);
            m.start(Deed.take, 0.35);
            return;
        }
        if (p.y > 1.15) {
            this.header(m);
            return;
        }
        if (!friend && v > 9 && this.random() > (v > 17 ? <f32>0.12 : 0.70)) {
            // It comes off him.
            let a = Mathf.atan2(b.vel.x, b.vel.z) + this.spread() * 1.5 + (v > 17 ? <f32>0.6 : 0);
            let k = v * (0.25 + 0.3 * this.random());
            b.vel = Vector.xyz(Mathf.sin(a) * k, 0.5 + this.random() * 2.4, Mathf.cos(a) * k);
            this.last = m;
            this.flown = 0.1;
            this.aim = null;
            this.stale = 9;
            this.shotOn = false;
            this.planned = false;
            return;
        }
        this.take(m);
    }

    private header(m: Man): void {
        let b = this.ball;
        let s = m.side;
        let u = up(s, m.z);
        let goalZ = up(s, kLong);
        m.start(Deed.head, 0.6);
        m.done = true;
        this.spy(m);
        let dist = m.gap(0, goalZ);
        this.last = m;
        this.flown = 0;
        this.stale = 9;
        this.aim = null;
        this.planned = false;
        this.shotOn = false;
        let from = Vector.xyz(b.pos.x, Mathf.max(b.pos.y, 1.6), b.pos.z);
        if (dist < 12 && Mathf.abs(m.x) < 9) {
            // Down and into a corner, he hopes.
            let x = (this.random() < 0.5 ? <f32>-1 : 1) * (0.8 + this.random() * 2.4) + this.spread() * dist * 0.16;
            let y = 0.2 + this.random() * 1.9 + this.spread() * 0.6;
            this.nod(m, x, y, 14.5);
            return;
        }
        let f: f32 = s == 0 ? -1 : 1;
        let mate = this.nearest(s, m.x, m.z + f * 7);
        let x = m.x + this.spread() * 6;
        let z = m.z + f * (u < 20 ? <f32>13 : 6);
        if (mate != null && mate !== m && u >= 20) {
            x = mate.x;
            z = mate.z;
            this.aim = mate;
        }
        m.look = Mathf.atan2(x - m.x, z - m.z);
        this.lob(from, clampf(x, -kWide + 1, kWide - 1), clampf(z, 1, kLong - 1), true);
        this.tell(What.kick, m.id);
    }

    // With the head at the goal, to cross its line at (x, y) at `v` metres a second.
    nod(m: Man, x: f32, y: f32, v: f32): void {
        let b = this.ball;
        let from = Vector.xyz(b.pos.x, Mathf.max(b.pos.y, 1.6), b.pos.z);
        let dx = x - from.x;
        let dz = up(m.side, kLong) - from.z;
        let t = Mathf.max(Mathf.sqrt(dx * dx + dz * dz), 0.5) / v;
        b.pos = from;
        b.vel = Vector.xyz(dx / t, (y - from.y) / t + 0.5 * kGravity * t, dz / t);
        b.spin = Vector.xyz(0, 0, 0);
        m.look = Mathf.atan2(dx, dz);
        this.owner = null;
        this.last = m;
        this.flown = 0;
        this.stale = 9;
        this.aim = null;
        this.planned = false;
        this.saves = false;
        this.shotOn = true;
        this.react = 0.12 + this.random() * 0.08;
        this.shots[m.side]++;
        if (Mathf.abs(x) < kGoalHalf && y < kGoalHeight) {
            this.aimed[m.side]++;
        }
        this.tell(What.shot, m.id);
    }

    // ---- Keepers ----

    private keep(dt: f32): void {
        for (let s = 0; s < 2; s++) {
            let m = this.men[s * kTeam];
            let line = up(s, 0);
            let out: f32 = s == 0 ? -1 : 1;
            let b = this.ball.pos;
            if (m.deed == Deed.dive) {
                this.dive(m, dt);
                continue;
            }
            if (m === this.owner || this.chaser[s] == m.id && this.stage == Stage.play && !this.shotOn) {
                continue;
            }
            if (this.stage == Stage.dead && this.taker == m.id) {
                continue;
            }
            // Between the ball and the goal, a little off his line; further out
            // when someone comes through alone.
            let bu = up(s, b.z);
            let dx = b.x;
            let far = Mathf.max(Mathf.sqrt(dx * dx + bu * bu), 0.5);
            let off = clampf(far * 0.10, 0.5, 3.0);
            let o = this.owner;
            if (o != null && o.side != s && bu < 15 && Mathf.abs(b.x) < 9) {
                let cover = this.nearest(s, b.x, b.z);
                if (cover == null || up(s, cover.z) > bu || cover.gap(b.x, b.z) > 3) {
                    off = Mathf.min(far * 0.42, 5);
                }
            }
            if (this.restart == Restart.penalty || this.guess) {
                off = 0.3;
            }
            m.toX = clampf(dx / far * off * 1.25, -kGoalHalf + 0.4, kGoalHalf - 0.4);
            m.toZ = line + out * Mathf.max(bu / far * off, 0.35);
            m.pace = this.stage == Stage.goal ? 0 : clampf(m.gap(m.toX, m.toZ) * 3, 0, 5.2);
            if (this.shotOn && this.stage == Stage.play && this.last != null && this.last!.side != s) {
                if (!this.planned && this.flown > this.react && !this.guess) {
                    this.read(m);
                }
                if (this.planned) {
                    this.stay(m);
                }
            }
        }
    }

    // Works out where the shot will pass him, and whether he gets there.
    private read(m: Man): void {
        this.planned = true;
        let away = m.side == 0;
        let t = this.foresee(m);
        let p = this.probe;
        let plane = Mathf.max(up(m.side, m.z), 0.15);
        let x = this.passX;
        let y = this.passY;
        let speed = p.vel.length();
        this.meet = this.flown + t;
        m.aimX = x;
        m.aimY = clampf(y, 0.12, 2.5);
        this.saves = false;
        // Wide or over: he lets it go.
        let late = p.pos.z > plane + 0.1;
        if (late || Mathf.abs(p.pos.x) > kGoalHalf + 0.5 || y > kGoalHeight + 0.5) {
            m.aimY = -1;
            return;
        }
        let dx = Mathf.abs(x - m.x);
        let cover = 0.70 + Mathf.min(t * 4.4, 2.2);
        if (dx < cover) {
            let part = dx / cover;
            let chance = 0.90 - 0.42 * part * part - Mathf.max(speed - 20, 0) * 0.016 - (y > 1.9 ? <f32>0.10 : 0);
            this.saves = this.random() < chance;
        }
        if (dx > 0.62) {
            m.start(Deed.dive, 1.75);
            m.right = away ? x > m.x : x < m.x; // to his own right
            m.vx = 0;
            m.vz = 0;
            m.look = away ? Mathf.PI : 0;
        }
    }

    // Where the ball will pass a keeper, as he stands now: passX, passY, and
    // how long it takes.
    foresee(m: Man): f32 {
        let away = m.side == 0;
        let p = this.probe;
        p.pos = this.ball.pos;
        p.vel = this.ball.vel;
        p.spin = this.ball.spin;
        p.wobble = 0;
        let plane = Mathf.max(up(m.side, m.z), 0.15);
        if (away) {
            turnRound(p);
        }
        let t: f32 = 0;
        while (p.pos.z > plane && t < 2.4 && p.vel.z < -0.5) {
            p.fly(kStep * 2);
            p.ground();
            t += kStep * 2;
        }
        this.passX = away ? -p.pos.x : p.pos.x;
        this.passY = p.pos.y;
        return t;
    }

    // Sends a keeper to (x, y) in his goal, to be there in `time` seconds;
    // whether he holds the ball is settled already. He may be in the air.
    plan(m: Man, x: f32, y: f32, time: f32, saves: bool): void {
        this.planned = true;
        this.meet = this.flown + time;
        this.saves = saves;
        m.aimX = x;
        m.aimY = clampf(y, 0.12, 2.5);
        if (m.deed != Deed.dive && Mathf.abs(x - m.x) > 0.62) {
            m.start(Deed.dive, 1.75);
            m.right = m.side == 0 ? x > m.x : x < m.x;
            m.vx = 0;
            m.vz = 0;
            m.look = m.side == 0 ? Mathf.PI : 0;
        }
    }

    // A shot straight at him: he waits for it with both hands.
    private stay(m: Man): void {
        if (m.aimY < 0) {
            return;
        }
        m.toX = m.aimX;
        m.toZ = m.z;
        m.pace = 3;
        this.stopIt(m);
    }

    private dive(m: Man, dt: f32): void {
        m.age += 0; // move() counts it
        let left = Mathf.max(this.meet - this.flown, 0.02);
        if (this.planned && !m.done) {
            // His hands are a body's length ahead of his feet.
            let side: f32 = m.aimX > m.x ? 1 : -1;
            let need = Mathf.max(Mathf.abs(m.aimX - m.x) - 1.05, 0) * side;
            m.vx = clampf(need / left, -4.6, 4.6);
            this.stopIt(m);
        } else {
            m.vx *= Mathf.exp(-5 * dt);
        }
        m.x += m.vx * dt;
        if (m.age >= m.long) {
            m.deed = Deed.none;
        }
    }

    // The ball is at his gloves.
    private stopIt(m: Man): void {
        let b = this.ball;
        if (m.done && m.deed == Deed.dive || this.owner != null || this.flown < this.meet - 0.02) {
            return;
        }
        if (!this.saves || !this.shotOn) {
            m.done = true;
            this.shotOn = this.shotOn && !(m.deed == Deed.dive);
            return;
        }
        m.done = true;
        this.tell(What.save, m.id);
        this.announce("Saved");
        let speed = b.vel.length();
        let wide = Mathf.abs(m.aimX - m.x);
        if (speed < 17 || (wide < 1.3 && this.random() < 0.62) || this.random() < 0.2) {
            let diving = m.deed == Deed.dive;
            this.take(m);
            this.hands = true;
            this.held = diving ? -1.0 : -0.2;
            return;
        }
        // Pushed away, to the side and off his goal.
        let out: f32 = m.side == 0 ? -1 : 1;
        let side: f32 = m.aimX > m.x ? 1 : -1;
        let behind = this.random() < 0.6;
        b.vel = Vector.xyz(side * (4 + this.random() * 4), 1.5 + this.random() * 2.5, out * (behind ? -3 - this.random() * 3 : 2 + this.random() * 4));
        if (behind) {
            // Round the post, not into it.
            b.pos = Vector.xyz(side * Mathf.max(Mathf.abs(b.pos.x), kGoalHalf + 0.35), b.pos.y, up(m.side, 0.3));
        }
        b.spin = Vector.xyz(0, 0, 0);
        this.last = m;
        this.flown = 0;
        this.stale = 9;
        this.shotOn = false;
        this.planned = false;
        this.aim = null;
    }
}
