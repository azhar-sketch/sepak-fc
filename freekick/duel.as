// One against one and one against three, on the ball or against it. They run at
// each other, time slows down, you read him and answer, and a tap in rhythm
// can save it. No drawing here, so `rive --test` can play it.
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Cast } from "./cast";
import { Flow, Spring, ease } from "./clip";
import { Mover } from "./gait";
import {
    Read, Skill, Tackle, Way, fall, intents, kBreak, kGap, kSkillNames, kTackleNames, kTap, mirrored, skillFlows, stances,
    stumble, tackleFlows, travel,
} from "./moves";
import { Ball, clampf, kBallRadius } from "./physics";

export enum Act {
    wait = 0,  // for the first tap
    run = 1,   // at each other
    read = 2,  // slow: pick one of eight
    move = 3,  // the trick and the answer to it
    past = 4,  // through, and on
    pass = 5,  // held up: the ball goes to the next attacker
    shoot = 6, // you are through on goal
    through = 7, // he is
    over = 8,
}

// What the owner of the duel has to act on, once.
export enum News { none = 0, shoot = 1, lost = 2, won = 3, beaten = 4, strike = 5, late = 6 }

const kFoes: i32 = 3;
const kShootTime: f32 = 4.0;
const kRun: f32 = 4.6;

export class Duel {
    cast: Cast;
    attack: bool = true;
    men: i32 = 1;
    act: Act = Act.wait;
    age: f32 = 0;        // of the act, in the time of the scene
    pace: f32 = 1;       // how fast that time runs
    beaten: i32 = 0;     // men passed, or attacks stopped
    news: News = News.none;
    told: News = News.none; // the last of it
    dug: bool = false;   // boots went into the grass just now
    clash: bool = false; // and the ball was taken

    read: Read;
    reads: Array<Read>;  // for you on the ball
    signs: Array<Read>;  // for you without it
    left: f32 = 0;       // seconds to choose
    window: f32 = 4;
    choice: i32 = -1;
    u: f32 = 0;          // how far the trick is, 0 to 1
    ok: bool = false;    // it goes your way
    base: f32 = 0;       // how well the answer fits
    tap: i32 = 0;        // 0 none, 1 perfect, 2 good, 3 early, 4 late
    luck: f32 = -1;      // tests set it; below 0 it is drawn
    ball: Vector = Vector.xyz(0, kBallRadius, 0);
    camera: Camera = new Camera();
    focus: f32 = 8;

    me: Mover;
    foes: Array<Mover> = [];
    n: i32 = 0;          // the man you face
    private state: StaticArray<i32> = new StaticArray<i32>(kFoes); // 0 to come, 1 facing, 2 beaten
    private rest: StaticArray<f32> = new StaticArray<f32>(kFoes);  // since he was beaten
    private active: i32 = 0; // the man who was moved this frame
    private last: i32 = -1;
    private skills: Array<Flow> = skillFlows();
    private others: Array<Flow>;
    private tackles: Array<Flow> = tackleFlows();
    private trip: Flow = stumble();
    private tripOther: Flow;
    private down: Flow = fall();
    private way: Way = new Way();
    private skill: Skill = Skill.burst;
    private dir: f32 = 1;
    private fromX: f32 = 0;  // where the man on the ball began the trick
    private fromZ: f32 = 0;
    private standX: f32 = 0; // and where the other one stood
    private standZ: f32 = 0;
    private gap: f32 = kGap;
    private acted: bool = false;
    private turned: bool = false; // the view is on your own goal
    private hit: bool = false;
    private speed: f32 = 0;
    private touch: f32 = 0;
    // The ball beside its owner, on springs.
    private bs: Spring = new Spring();
    private ba: Spring = new Spring();
    private by: Spring = new Spring();
    private passX: f32 = 0;
    private passZ: f32 = 0;
    // The camera.
    private ex: Spring = new Spring();
    private ey: Spring = new Spring();
    private ez: Spring = new Spring();
    private ax: Spring = new Spring();
    private ay: Spring = new Spring();
    private az: Spring = new Spring();
    private lens: Spring = new Spring();

    constructor(cast: Cast) {
        this.cast = cast;
        this.reads = stances();
        this.signs = intents();
        this.read = this.reads[0];
        this.others = mirrored(this.skills);
        this.tripOther = this.trip.mirror();
        this.me = new Mover(cast.me, 0);
        for (let i = 0; i < kFoes; i++) {
            this.foes.push(new Mover(cast.wall[i], 1.1 + <f32>i * 0.8));
        }
    }

    // Which way the man on the ball runs: -1 towards the goal we see.
    get forward(): f32 {
        return this.attack || this.turned ? -1 : 1;
    }

    get owner(): Mover {
        return this.attack ? this.me : this.foes[this.n];
    }

    get foe(): Mover {
        return this.foes[this.n];
    }

    start(attack: bool, men: i32): void {
        this.attack = attack;
        this.men = men;
        this.act = Act.wait;
        this.age = 0;
        this.pace = 1;
        this.beaten = 0;
        this.n = 0;
        this.news = News.none;
        this.told = News.none;
        this.turned = false;
        this.speed = 0;
        this.touch = 0;
        this.tap = 0;
        this.u = 0;
        let x: f32 = -2.1;
        for (let i = 0; i < kFoes; i++) {
            this.state[i] = 0;
            this.rest[i] = 0;
        }
        if (attack) {
            this.me.place(x, 24.6, Mathf.PI, 0);
            let first: f32 = men == 1 ? 14.2 : 19.7;
            for (let i = 0; i < kFoes; i++) {
                let aside: f32 = i == 1 ? <f32>0.7 : i == 2 ? <f32>-0.5 : 0;
                this.foes[i].place(x + aside, first - <f32>i * 3.5, 0, 1);
            }
        } else {
            this.me.place(x, 18.6, Mathf.PI, 1);
            for (let i = 0; i < kFoes; i++) {
                let aside: f32 = i == 1 ? <f32>2.1 : i == 2 ? <f32>-2.0 : 0;
                this.foes[i].place(x + aside, 8.6 - (i > 0 ? <f32>1.5 : 0), 0, 0);
            }
        }
        this.bs.start(0);
        this.ba.start(0.5);
        this.by.start(0);
        this.carry(0);
        this.film(0, true);
    }

    begin(): void {
        if (this.act == Act.wait) {
            this.enter(Act.run);
        }
    }

    private enter(act: Act): void {
        this.act = act;
        this.age = 0;
    }

    // ---- Choosing ----

    private look(): void {
        let from = this.attack ? this.reads : this.signs;
        let i = <i32>(Math.random() * <f64>from.length) % from.length;
        i = i == this.last ? (i + 1) % from.length : i;
        this.last = i;
        this.read = from[i];
        this.window = this.men == 1 ? 4.5 : 4.2 - <f32>this.beaten * 0.6;
        this.left = this.window;
        this.choice = -1;
        this.tap = 0;
        this.state[this.n] = 1;
        this.enter(Act.read);
        this.foe.stand(this.read.pose);
    }

    // Answers with one of the eight; -1 when the time is up.
    pick(i: i32): void {
        if (this.act != Act.read) {
            return;
        }
        this.choice = i;
        let fast = 0.45 + 0.55 * clampf(this.left / this.window * 1.35, 0, 1);
        this.base = i < 0 ? 0 : Mathf.max(this.read.best[i], 0.10);
        let draw = this.luck >= 0 ? this.luck : <f32>Math.random();
        this.ok = draw < this.base * (0.6 + 0.4 * fast);
        let own = this.owner.a;
        let man = this.attack ? this.foe.a : this.me.a;
        this.fromX = own.x;
        this.fromZ = own.z;
        this.standX = man.x;
        this.standZ = man.z;
        this.gap = Mathf.abs(own.z - man.z);
        if (this.attack) {
            this.skill = i < 0 ? Skill.burst : <Skill>i;
            this.dir = this.skill == Skill.stepRight ? 1 : this.skill == Skill.stepLeft || this.skill == Skill.elastico ? -1 : own.x > -1.2 ? -1 : 1;
        } else {
            this.skill = this.read.skill;
            this.dir = this.read.dir;
        }
        this.u = 0;
        this.acted = false;
        this.hit = false;
        this.foe.stand(null);
        this.owner.groove = 0;
        // Which foot: the flows leave to a man's own right.
        let right = this.dir * -this.forward > 0;
        this.owner.play((right ? this.skills : this.others)[<i32>this.skill]);
        this.enter(Act.move);
    }

    // A tap while the trick is on. It can save a good idea.
    beat(): void {
        if (this.act != Act.move || this.tap != 0 || this.choice < 0 || this.u > kBreak) {
            return;
        }
        let off = Mathf.abs(this.u - kTap);
        let perfect = off < 0.055;
        let good = off < 0.12;
        this.tap = perfect ? 1 : good ? 2 : this.u < kTap ? 3 : 4;
        if ((perfect && this.base >= 0.3) || (good && this.base >= 0.7)) {
            this.ok = true;
        }
    }

    // What would have been right, for next time.
    get advice(): string {
        let names = this.attack ? kSkillNames : kTackleNames;
        return names[this.read.answer];
    }

    // ---- Time ----

    // Takes real seconds and returns the time that passed in the scene.
    advance(real: f32, ball: Ball): f32 {
        let slow: f32 = 1;
        if (this.act == Act.read) {
            slow = 0.40;
        } else if (this.act == Act.move && this.u < kBreak) {
            slow = 0.66;
        } else if (this.act == Act.shoot) {
            slow = 0.55;
        }
        this.pace += (slow - this.pace) * Mathf.min(1, real * 11);
        let dt = real * this.pace;
        this.age += dt;
        this.dug = false;
        this.clash = false;
        let was = this.act;
        this.active = this.n;
        switch (this.act) {
            case Act.wait: this.idle(dt); break;
            case Act.run: this.approach(dt); break;
            case Act.read:
                this.left -= real;
                this.sizeUp(dt);
                if (this.left <= 0) {
                    this.pick(-1);
                }
                break;
            case Act.move: this.trick(dt); break;
            case Act.past: this.onward(dt); break;
            case Act.pass: this.passOn(dt); break;
            case Act.shoot:
                this.left -= real;
                this.dribble(dt, this.me.a.z > 7.5 ? <f32>1.1 : 0.3);
                if (this.left <= 0) {
                    this.robbed();
                }
                break;
            case Act.through:
                this.dribble(dt, 4.4);
                if (this.age > 0.55) {
                    this.enter(Act.over);
                    this.news = News.strike;
                }
                break;
            default: break;
        }
        this.bystand(dt, was);
        if (this.act != Act.over || was != Act.over) {
            this.lay(ball, dt);
        }
        this.film(real, false);
        return dt;
    }

    private idle(dt: f32): void {
        let own = this.owner;
        own.advance(dt, own.a.x, own.a.z, this.forward < 0 ? Mathf.PI : 0);
        if (!this.attack) {
            this.me.advance(dt, this.me.a.x, this.me.a.z, Mathf.PI);
        }
        this.carry(dt);
    }

    // The man on the ball goes on at up to `most`, and bends to the middle.
    private dribble(dt: f32, most: f32): void {
        let own = this.owner;
        let f = this.forward;
        this.speed += (most - this.speed) * Mathf.min(1, dt * 5);
        let drift = clampf(-1.6 - own.a.x, -1, 1) * 0.22 * this.speed * ease(this.age / 0.5);
        own.advance(dt, own.a.x + drift * dt, own.a.z + f * this.speed * dt, Mathf.atan2(drift, f * Mathf.max(this.speed, 1)));
        // A touch every other step pushes it on, and he catches it up.
        this.touch += dt * (1.1 + this.speed * 0.22);
        let s = Mathf.sin((this.touch - Mathf.floor(this.touch)) * Mathf.PI);
        this.aim(dt, 0.09 * Mathf.sin(this.touch * 2.1), 0.46 + s * 0.13 * this.speed, 0, 13);
    }

    private approach(dt: f32): void {
        this.dribble(dt, kRun);
        let own = this.owner.a;
        let man = this.attack ? this.foe : this.me;
        let away = Mathf.abs(own.z - man.a.z);
        let f = this.forward;
        let come: f32 = this.men == 1 ? 2.3 : 1.1;
        come = (come * ease((away - kGap) / 2.5) - this.speed * 0.45 * (1 - ease((away - kGap) / 1.8)));
        this.shadow(dt, man, -f * come, 4.2);
        if (away < kGap + 0.05 || (f < 0 ? own.z < man.a.z + kGap : own.z > man.a.z - kGap)) {
            this.look();
        }
    }

    // A defender keeps in front of the ball, facing it.
    private shadow(dt: f32, man: Mover, vz: f32, quick: f32): void {
        let own = this.owner.a;
        // A little to one side, so that neither hides the other.
        let vx = clampf((own.x + (this.attack ? <f32>0.28 : -0.32) - man.a.x) * 3.5, -quick, quick);
        man.drift(vx, vz, 11, dt, Mathf.atan2(own.x - man.a.x, own.z - man.a.z));
    }

    // Both creep on while you think.
    private sizeUp(dt: f32): void {
        this.speed += (0.55 - this.speed) * Mathf.min(1, dt * 9);
        let own = this.owner;
        let f = this.forward;
        let man = this.attack ? this.foe : this.me;
        // Shoulders rolling, he waits for his moment; less when they are a sign.
        own.groove = this.attack ? 1 : 0.35;
        own.advance(dt, own.a.x, own.a.z + f * this.speed * dt, f < 0 ? Mathf.PI : 0);
        let gap = Mathf.abs(own.a.z - man.a.z);
        this.shadow(dt, man, f * (this.speed + (kGap - gap) * 3), 2);
        let r = this.read;
        let lead: f32 = this.attack ? 0.46 : r.lead;
        let side: f32 = this.attack ? 0 : r.weave * Mathf.sin(this.age * 13);
        this.aim(dt, side, lead, 0, 12);
    }

    private trick(dt: f32): void {
        let long: f32 = this.skill == Skill.rainbow || this.skill == Skill.cruyff ? 1.25 : 1.12;
        let before = this.u;
        this.u = this.u + dt / long;
        let u = this.u;
        let f = this.forward;
        let own = this.owner;
        let free = this.attack ? this.ok : !this.ok; // the man on the ball gets by
        let w = this.way;
        travel(this.skill, this.dir, u, this.gap, free, w);
        if (!this.hit) {
            own.spin = w.spin * 2 * Mathf.PI * this.dir * f;
        }
        own.seek(Mathf.min(u, 1));
        if (before < kBreak && u >= kBreak) {
            this.dug = true;
        }
        let contact = u > kBreak + 0.05;
        let man = this.attack ? this.foe : this.me;
        if (this.skill == Skill.shot) {
            this.blockShot(dt, own, w, free);
        } else if (contact && !free) {
            this.taken(dt, own, man, w);
        } else {
            let x = this.fromX + w.side;
            let z = this.fromZ + f * w.along;
            own.advance(dt, x, z, (f < 0 ? Mathf.PI : 0) + this.dir * f * 0.25 * ease((u - kBreak) / 0.2) * (1 - ease((u - 0.8) / 0.2)));
            this.aim(dt, w.ballSide - w.side, w.ballAlong - w.along, w.ballUp, 42);
            this.speed = Mathf.abs(own.vz);
        }
        this.answer(dt, man, free);
        if (u >= 1 && free) {
            this.passed();
        } else if (u >= 1.3 && !free) {
            this.held();
        }
    }

    // The ball is won: it goes to the other man, and its owner trips.
    private taken(dt: f32, own: Mover, man: Mover, w: Way): void {
        if (!this.hit) {
            this.hit = true;
            this.clash = true;
            own.play(this.down);
            own.unwind();
        }
        own.seek((this.u - kBreak - 0.05) * 1.12);
        let on = Mathf.exp(-(this.u - kBreak) * 4);
        own.drift(this.dir * 1.9 * on, 0, 6, dt, this.forward < 0 ? Mathf.PI : 0);
        this.toFoot(dt, man, 9);
    }

    // Lets the ball run to a man's feet.
    private toFoot(dt: f32, man: Mover, quick: f32): void {
        let a = man.a;
        let own = this.owner.a;
        let f = this.forward;
        let x = a.x + Mathf.sin(a.facing) * 0.42;
        let z = a.z + Mathf.cos(a.facing) * 0.42;
        this.aim(dt, x - own.x, (z - own.z) * f, 0, quick);
    }

    // He shoots at once: into the man, or past him.
    private blockShot(dt: f32, own: Mover, w: Way, free: bool): void {
        let f = this.forward;
        own.advance(dt, this.fromX, this.fromZ + f * w.along, f < 0 ? Mathf.PI : 0);
        let t = (this.u - kBreak) / 0.10;
        if (t < 0) {
            this.aim(dt, 0, 0.42 - w.along, 0, 20);
            return;
        }
        let there = this.gap - 0.34;
        if (free) {
            this.aim(dt, 0.5 * t, 0.42 + Mathf.min(t, 4) * there, Mathf.min(t, 4) * 0.35, 60);
            return;
        }
        if (t < 1) {
            this.aim(dt, 0.05, 0.42 + (there - 0.42) * t, 0.55 * t, 60);
            return;
        }
        if (!this.hit) {
            this.hit = true;
            this.clash = true;
        }
        let after = (t - 1) * 0.11;
        this.aim(dt, 0.05 + 1.5 * after, there - 1.1 * after, Mathf.max(0, 0.55 + 2.6 * after - 4.9 * after * after), 24);
    }

    // What the other man does about the trick.
    private answer(dt: f32, man: Mover, free: bool): void {
        let u = this.u;
        let f = this.forward;
        let x = this.standX;
        let z = this.standZ;
        let own = this.owner.a;
        let which = this.attack ? (this.read === this.reads[0] ? <i32>Tackle.slide : <i32>Tackle.stand) : this.choice < 0 ? <i32>Tackle.jockey : this.choice;
        let begin = kTap - 0.06;
        let k = ease((u - begin) / 0.22);
        if (u >= begin && !this.acted) {
            this.acted = true;
            if (free && this.attack) {
                // Sold: he goes the other way. He falls to his own left.
                let left = this.dir * f > 0;
                man.play(left ? this.trip : this.tripOther);
            } else {
                man.play(this.tackles[which]);
            }
        }
        if (!free && this.skill != Skill.shot) {
            // To where the ball will be.
            let bx = this.ball.x;
            let bz = this.ball.z + f * 0.50;
            if (this.hit) {
                let on = Mathf.exp(-(u - kBreak) * 4);
                man.drift(-this.dir * 1.3 * on, f * 1.5 * on, 9, dt, f < 0 ? 0 : Mathf.PI);
            } else {
                man.reach(x + (bx - x) * k, z + (bz - z) * k, 26, dt, f < 0 ? 0 : Mathf.PI);
            }
            return;
        }
        if (free) {
            let hold: f32 = this.skill == Skill.nutmeg || this.skill == Skill.shot ? 0.15 : 1;
            x -= this.dir * 0.85 * hold * k;
            z -= f * (this.skill == Skill.rainbow ? <f32>0.45 : 0.20) * k;
        }
        // Once he is past, the beaten man turns after him.
        let gone = (own.z - man.a.z) * f > 0.3;
        let facing = gone && !this.attack ? Mathf.atan2(own.x - man.a.x, own.z - man.a.z) : f < 0 ? <f32>0 : Mathf.PI;
        man.reach(x, z, 26, dt, facing);
    }

    private passed(): void {
        this.owner.play(null);
        this.owner.spin = 0;
        this.state[this.n] = 2;
        this.rest[this.n] = 0;
        if (this.attack) {
            this.beaten++;
        }
        this.enter(Act.past);
    }

    private onward(dt: f32): void {
        this.dribble(dt, kRun);
        if (!this.attack) {
            this.me.drift(0, 0, 9, dt, Mathf.PI);
            if (this.age > 0.10) {
                this.enter(Act.over);
                this.news = News.beaten;
            }
            return;
        }
        if (this.age < 0.16) {
            return;
        }
        if (this.beaten < this.men) {
            this.n++;
            this.enter(Act.run);
            return;
        }
        this.left = kShootTime;
        this.window = kShootTime;
        this.enter(Act.shoot);
        this.news = News.shoot;
    }

    // The attack has failed.
    private held(): void {
        this.owner.unwind();
        if (this.attack) {
            this.enter(Act.over);
            this.news = News.lost;
            return;
        }
        this.beaten++;
        this.state[this.n] = 2;
        this.rest[this.n] = 0;
        if (this.beaten >= this.men) {
            this.enter(Act.over);
            this.news = News.won;
            return;
        }
        // It breaks to the next of them.
        this.passX = this.ball.x;
        this.passZ = this.ball.z;
        let height = this.by.x;
        this.n++;
        let own = this.owner.a;
        this.bs.start(this.passX - own.x);
        this.ba.start(this.passZ - own.z);
        this.by.start(height);
        this.me.play(null);
        this.speed = 0;
        this.enter(Act.pass);
    }

    private passOn(dt: f32): void {
        let own = this.owner;
        let me = this.me.a;
        let t = ease(this.age / 0.75);
        // He drops off to have room, and you go to meet him.
        let z = Mathf.min(me.z - 5.0, 13.4);
        let vz = clampf((z - own.a.z) * 3, -3.2, 3.2);
        own.drift(0, vz, 9, dt, 0);
        let dx = this.passX + (own.a.x - this.passX) * t;
        let dz = this.passZ + (own.a.z + 0.5 - this.passZ) * t;
        this.aim(dt, dx - own.a.x, dz - own.a.z, 0, 30);
        this.shadow(dt, this.me, clampf((18.8 - me.z) * 3, -2.5, 2.5), 3.4);
        if (this.age > 0.85) {
            this.enter(Act.run);
        }
    }

    // Too slow in front of goal: the men behind catch up.
    private robbed(): void {
        this.enter(Act.over);
        this.news = News.late;
        this.clash = true;
        this.me.play(this.down);
        this.hit = true;
    }

    // Everyone who is not in the duel now.
    private bystand(dt: f32, was: Act): void {
        let own = this.owner.a;
        let f = this.forward;
        for (let i = 0; i < this.men; i++) {
            let m = this.foes[i];
            let busy = i == this.active && was >= Act.run && was <= Act.move;
            if (busy || m.a === this.cast.kicker) {
                continue;
            }
            this.rest[i] += dt;
            if (!this.attack) {
                if (i == this.active && (was != Act.over || this.state[i] != 2)) {
                    continue;
                }
                // Mates of the man on the ball keep up beside him, or lie there.
                let ahead = this.act == Act.run || this.act == Act.read ? own.z - 1.7 - m.a.z : 0;
                let v = this.state[i] == 2 ? <f32>0 : clampf(ahead * 3, -3, kRun);
                m.drift(0, v, 9, dt, this.turned ? Mathf.PI : 0);
                continue;
            }
            if (this.state[i] == 2) {
                // Back on his feet, the last of them gives chase, beside you and
                // not in front of the camera; the others have had enough.
                let gap = m.a.z - own.z;
                let up = this.rest[i] > 1.25 && this.act != Act.over;
                let v = up ? clampf((gap - (i == this.beaten - 1 ? <f32>0.9 : 8.5)) * 2, 0, 5.2) : 0;
                if (up) {
                    m.play(null);
                    m.guard = 0;
                }
                let vx = up ? clampf(own.x - 1.15 - m.a.x, -1.5, 1.5) : 0;
                m.drift(vx, -v, 9, dt, up ? Mathf.atan2(own.x - m.a.x, own.z - m.a.z) : 0);
            } else {
                // Waiting for his turn, he shuffles across.
                let wait: f32 = this.act == Act.wait ? 0 : 1;
                m.drift(clampf((own.x + 0.28 - m.a.x) * 2, -1.3, 1.3) * wait, 0, 9, dt, Mathf.atan2(own.x - m.a.x, own.z - m.a.z));
            }
        }
        if (was == Act.over) {
            this.after(dt);
        }
    }

    // When it is over they finish what they were doing.
    private after(dt: f32): void {
        let me = this.me;
        let man = this.foe;
        if (this.told == News.strike || this.cast.since > -50) {
            return; // the cast has the shooter
        }
        if (me.a !== this.cast.kicker || !this.cast.partying) {
            me.drift(0, 0, 7, dt, Mathf.PI);
        }
        if (this.attack && this.state[this.n] != 2) {
            man.drift(0, 0, 9, dt, 0);
        }
        if (this.hit) {
            this.toFoot(dt, this.attack ? man : me, 9);
        }
        this.carry(0);
    }

    // The view turns round: he is through on your goal, you are behind him.
    cut(ball: Ball): void {
        this.act = Act.through;
        this.turned = true;
        this.age = 0;
        this.pace = 1;
        let x: f32 = -1.4 + (<f32>Math.random() - 0.5) * 2.4;
        this.owner.place(x, 16.6, Mathf.PI, 0);
        this.me.place(x + 0.9, 18.8, Mathf.PI, 0);
        for (let i = 0; i < this.men; i++) {
            if (i != this.n) {
                this.foes[i].place(x + (i < this.n ? <f32>-2.2 : 2.4), 18.0 + <f32>i * 0.4, Mathf.PI, 0);
            }
        }
        this.speed = 3.6;
        this.bs.start(0);
        this.ba.start(0.7);
        this.by.start(0);
        this.carry(0);
        this.lay(ball, 0);
        this.film(0, true);
    }

    // Asks the ball to be at a place beside its owner.
    private aim(dt: f32, side: f32, along: f32, up: f32, quick: f32): void {
        this.bs.step(side, quick, dt);
        this.ba.step(along, quick, dt);
        this.by.step(up, quick, dt);
        this.carry(0);
    }

    private carry(dt: f32): void {
        let own = this.owner.a;
        this.ball = Vector.xyz(own.x + this.bs.x, kBallRadius + Mathf.max(this.by.x, 0), own.z + this.forward * this.ba.x);
    }

    // Puts the ball there and lets it roll the way it moves.
    private lay(ball: Ball, dt: f32): void {
        let v = dt > 0 ? (this.ball - ball.pos) * (1 / dt) : Vector.xyz(0, 0, 0);
        if (v.length() > 40) {
            v = Vector.xyz(0, 0, 0);
        }
        ball.pos = this.ball;
        ball.vel = v;
        ball.spin = Vector.xyz(v.z, 0, -v.x) * (1.6 / kBallRadius);
    }

    // ---- Camera ----

    // Always this side of them: the town is painted, there is nothing behind.
    private film(dt: f32, now: bool): void {
        let c = this.camera;
        let own = this.owner.a;
        let me = this.me.a;
        let foe = this.foe.a;
        let near = this.attack ? me : this.act >= Act.through ? own : me; // whom it follows
        let far = this.attack ? foe : own;
        let eye = Vector.xyz(near.x + 0.70, 2.15, near.z + 4.7);
        let aim = Vector.xyz(near.x * 0.8 - 0.25, 0.75, near.z - 4.5);
        let half: f32 = 0.40;
        let quick: f32 = 6;
        if (this.act == Act.read) {
            // Over his shoulder, with the other man and the ball above the wheel.
            eye = Vector.xyz(near.x + 1.20, 2.25, near.z + 4.5);
            aim = Vector.xyz(far.x * 0.85 + near.x * 0.15, -0.05, far.z + (this.attack ? 0 : <f32>0.4));
            half = 0.41;
            quick = 7;
        } else if (this.act == Act.pass || (!this.attack && this.act <= Act.run)) {
            eye = Vector.xyz(near.x + 0.85, 2.05, near.z + 4.9);
            aim = Vector.xyz(far.x * 0.45 + near.x * 0.55 + 0.1, 0.55, far.z * 0.6 + near.z * 0.4);
            half = 0.40;
        } else if (this.act == Act.move || this.act == Act.past || (this.act == Act.over && this.told != News.strike && this.cast.since < -50)) {
            let mid = Vector.xyz((near.x + far.x) * 0.5, 0, (near.z + far.z) * 0.5);
            // It leans to one side; further, and the painting would end.
            let turn: f32 = this.act == Act.past ? 0.08 : 0.20;
            let away = 5.0 + Mathf.max(Mathf.abs(near.z - far.z) * 0.55, Mathf.abs(near.x - far.x) * 2.2 - 1.4);
            eye = Vector.xyz(mid.x + Mathf.sin(turn) * away, 1.55, mid.z + Mathf.cos(turn) * away);
            aim = Vector.xyz(mid.x, 0.72 + Mathf.max(this.ball.y - 1, 0) * 0.3, mid.z);
            half = 0.40;
            quick = 6;
        } else if (this.act >= Act.shoot) {
            eye = Vector.xyz(near.x * 1.12, 2.35, near.z + 5.4);
            aim = Vector.xyz(near.x * 0.6, 0.95, near.z - 6.5);
            half = 0.36;
            quick = 5;
        }
        // Wide screens take a longer lens from further off, to stay in the painting.
        let aspect = c.width / c.height;
        let most = 0.40 / Mathf.max(aspect, 1);
        if (half > most) {
            let back = Mathf.min(half / most, 1.45);
            eye = aim + (eye - aim) * back;
            half = most;
        }
        if (now) {
            this.ex.start(eye.x);
            this.ey.start(eye.y);
            this.ez.start(eye.z);
            this.ax.start(aim.x);
            this.ay.start(aim.y);
            this.az.start(aim.z);
            this.lens.start(half);
        }
        let e = Vector.xyz(this.ex.step(eye.x, quick, dt), this.ey.step(eye.y, quick, dt), this.ez.step(eye.z, quick, dt));
        let a = Vector.xyz(this.ax.step(aim.x, quick, dt), this.ay.step(aim.y, quick, dt), this.az.step(aim.z, quick, dt));
        c.view(e, (a - e).normalized(), this.lens.step(half, quick, dt));
        this.focus = Mathf.max((Vector.xyz(far.x, 0.9, far.z) - e).dot(c.forward), 3);
    }
}
