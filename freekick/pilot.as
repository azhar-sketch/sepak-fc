// The finger in a match, as in Sepak FC. On the ball: tap a team mate to pass,
// tap the grass or hold to run there, tap the man himself for a trick, swipe at
// the goal to shoot and anywhere else for a through ball. Without it: tap the
// man on the ball to tackle, swipe at him to slide, tap or hold the grass to
// send your nearest man. Leave it alone and the team plays by itself.
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Man, Match, Restart, Stage, kLong, kWide, up } from "./match";
import { Shot, clampf } from "./physics";

const kSwipe: f32 = 34;       // points before a touch is a swipe
const kHold: f32 = 0.26;      // seconds before it is a hold
const kAlone: f32 = 9;        // seconds without a touch before the team plays on by itself
export const kShootFrom: f32 = 34; // metres from goal
const kPath: i32 = 24;

export enum Order { none = 0, mate = 1, ground = 2, self = 3, through = 4, shot = 5 }

export class Pilot {
    down: bool = false;
    from: Vector = Vector.xy(0, 0);
    at: Vector = Vector.xy(0, 0);
    since: f32 = 99;           // seconds since the last touch
    path: Array<Vector> = [];
    trail: f32 = 0;            // how much of the drawn path is left
    order: Order = Order.none; // waits until your man has the ball
    say: string = "";          // what the last touch was, for the hud
    sayAge: f32 = 9;
    k: f32 = 1;                // size of a finger against the screen
    private age: f32 = 0;
    private far: f32 = 0;
    private orderAge: f32 = 0;
    private mate: i32 = -1;
    private x: f32 = 0;
    private z: f32 = 0;
    private power: f32 = 0;
    private bend: i32 = 0;     // -1 the ball bends to the left, 1 to the right

    constructor(public match: Match) {}

    get active(): bool { return this.since < kAlone; }
    // The finger leads the man now.
    get leading(): bool { return this.down && this.age > kHold && this.far < 90 * this.k; }

    clear(): void {
        this.down = false;
        this.order = Order.none;
        this.since = 99;
        this.path = [];
        this.trail = 0;
    }

    press(p: Vector): void {
        this.down = true;
        this.from = p;
        this.at = p;
        this.age = 0;
        this.far = 0;
        this.since = 0;
        this.path = [p];
        this.trail = 1;
    }

    move(p: Vector): void {
        this.at = p;
        this.far = Mathf.max(this.far, (p - this.from).length());
        let n = this.path.length;
        if ((p - this.path[n - 1]).length() > 5) {
            if (n >= kPath) {
                // Every other point will do.
                let less: Array<Vector> = [];
                for (let i = 0; i < n; i += 2) {
                    less.push(this.path[i]);
                }
                this.path = less;
            }
            this.path.push(p);
        }
    }

    lift(p: Vector, c: Camera): void {
        let led = this.leading;
        this.move(p);
        this.down = false;
        this.since = 0;
        if (led) {
            return; // he runs on for a moment
        }
        let m = this.match;
        let swipe = (p - this.from).length() > kSwipe * this.k;
        let o = m.owner;
        if (o != null && o.side == 1 || (o == null && m.holding == 1)) {
            this.defend(p, swipe, c);
            return;
        }
        this.read(p, swipe, c);
        this.give();
    }

    cancel(): void {
        this.down = false;
    }

    private tell(text: string): void {
        this.say = text;
        this.sayAge = 0;
    }

    private spot(c: Camera, p: Vector): Vector {
        let v = c.floorAt(p.x, p.y, 0);
        return Vector.xyz(clampf(v.x, -kWide + 0.5, kWide - 0.5), 0, clampf(v.z, 0.8, kLong - 0.8));
    }

    // The man of a side nearest to a point on the screen.
    private under(c: Camera, side: i32, p: Vector, reach: f32, but: Man?): Man? {
        let best: Man? = null;
        for (let k = 0; k < 11; k++) {
            let m = this.match.men[side * 11 + k];
            if (m === but || m.out) {
                continue;
            }
            let low = c.project(Vector.xyz(m.x, 0, m.z));
            let high = c.project(Vector.xyz(m.x, 1.75, m.z));
            // To the line from his feet to his head.
            let y = clampf(p.y, high.y, low.y);
            let d = Mathf.sqrt((p.x - low.x) * (p.x - low.x) + (p.y - y) * (p.y - y));
            if (d < reach) {
                reach = d;
                best = m;
            }
        }
        return best;
    }

    private defend(p: Vector, swipe: bool, c: Camera): void {
        let m = this.match;
        let o = m.owner;
        m.hunt = 0;
        if (o != null && !m.hands) {
            let q = c.project(Vector.xyz(o.x, 0.9, o.z));
            let d = Vector.xy(p.x - q.x, p.y - q.y).length();
            if (swipe && d < 200 * this.k) {
                m.hunt = 2;
            } else if (!swipe && d < 64 * this.k) {
                m.hunt = 1;
            }
        }
        if (m.hunt > 0 && o != null) {
            // Rather someone between him and your goal than one left behind.
            let h = m.nearest(0, o.x + o.vx * 0.5, o.z + o.vz * 0.5 + 1.8);
            m.helper = h != null ? h.id : -1;
            m.huntFor = 2.6;
            this.tell(m.hunt == 2 ? "Slide tackle" : "Tackle");
        } else {
            this.send(this.spot(c, p), 3);
        }
    }

    // Your nearest man goes there.
    private send(v: Vector, long: f32): void {
        let m = this.match;
        if (m.huntFor <= 0 || m.hunt > 0 || !this.down) {
            let h = m.nearest(0, v.x, v.z);
            m.helper = h != null ? h.id : -1;
        }
        m.hunt = 0;
        m.huntX = v.x;
        m.huntZ = v.z;
        m.huntFor = long;
    }

    // What a touch asks of the man on the ball, or of him who will get it.
    private read(p: Vector, swipe: bool, c: Camera): void {
        let m = this.match;
        let o = m.owner;
        if (o == null || (o.busy && m.aim != null)) {
            o = m.aim;
        }
        if (o == null) {
            // Nobody's ball: send someone.
            this.send(this.spot(c, p), 2);
            return;
        }
        this.orderAge = 0;
        if (swipe) {
            let foot = c.project(Vector.xyz(o.x, 0, o.z));
            let d = p - this.from;
            let len = d.length();
            let dir = d * (1 / len);
            let v = c.floorAt(foot.x + dir.x * 60, foot.y + dir.y * 60, 0);
            let gx = v.x - o.x;
            let gz = v.z - o.z;
            let g = Mathf.max(Mathf.sqrt(gx * gx + gz * gz), 0.001);
            gx /= g;
            gz /= g;
            let hits = gz < -0.15 ? o.x + gx / -gz * o.z : 99;
            if (o.z < kShootFrom && Mathf.abs(hits) < 11) {
                this.order = Order.shot;
                // A little help: what is just wide goes just inside.
                let off = Mathf.abs(hits);
                this.x = (hits < 0 ? <f32>-1 : 1) * (off < 3.0 ? off : 3.0 + (off - 3.0) * 0.26);
                this.power = clampf((len / c.height - 0.06) / 0.40, 0, 1);
                this.bend = this.bow(dir, len);
                return;
            }
            this.order = Order.through;
            this.x = gx;
            this.z = gz;
            return;
        }
        let q = c.project(Vector.xyz(o.x, 0.9, o.z));
        let own = Vector.xy(p.x - q.x, (p.y - q.y) * 0.75).length();
        let mate = this.under(c, 0, p, 46 * this.k, o);
        if (own < 40 * this.k && m.restart == Restart.none && (mate == null || own < 26 * this.k)) {
            this.order = Order.self;
        } else if (mate != null) {
            this.order = Order.mate;
            this.mate = mate.id;
        } else {
            let v = this.spot(c, p);
            this.order = Order.ground;
            this.x = v.x;
            this.z = v.z;
        }
    }

    // Which way a bowed swipe bends the ball, 0 for a straight one.
    private bow(dir: Vector, len: f32): i32 {
        let most: f32 = 0;
        for (let i = 0; i < this.path.length; i++) {
            let d = this.path[i] - this.from;
            let off = d.x * -dir.y + d.y * dir.x; // to the right of the line
            if (Mathf.abs(off) > Mathf.abs(most)) {
                most = off;
            }
        }
        return Mathf.abs(most) < len * 0.07 ? 0 : most > 0 ? -1 : 1;
    }

    // Hands the order to the man on the ball, if he can take it.
    private give(): void {
        let m = this.match;
        let o = m.owner;
        if (this.order == Order.none || o == null || o.side != 0 || o.busy || m.stage != Stage.play) {
            return;
        }
        let what = this.order;
        this.order = Order.none;
        if (what == Order.shot) {
            let shot = this.bend != 0 ? Shot.curve : this.power > 0.8 ? Shot.power : Shot.power;
            this.tell(this.bend != 0 ? "Curler" : "Shot");
            m.shoot(o, this.x, 0.02 + 0.80 * this.power, shot, this.bend < 0);
        } else if (what == Order.mate) {
            let to = m.men[this.mate];
            if (to === o) {
                return;
            }
            let d = to.gap(o.x, o.z);
            let high = d > 26 || (d > 9 && m.lane(0, o.x, o.z, to.x, to.z) < 0.55);
            this.tell(high ? "Lofted pass" : "Pass");
            m.passTo(o, to, high, 0);
        } else if (what == Order.through) {
            this.through(o);
        } else if (what == Order.self) {
            let foe = m.nearest(1, o.x, o.z);
            m.trick(o, foe, foe != null ? foe.x < o.x : true);
            this.tell(o.busy ? "Skill" : "Sprint");
        } else if (m.restart != Restart.none || m.hands) {
            // He cannot run with it, so it goes there.
            let to = this.mateBy(o, this.x, this.z);
            if (to != null) {
                m.aim = to;
                to.runX = this.x;
                to.runZ = this.z;
                to.runFor = 2;
            }
            m.passAt(o, this.x, this.z, o.gap(this.x, this.z) > 16);
        } else {
            m.goX = this.x;
            m.goZ = this.z;
            m.goFor = 3.2;
        }
    }

    private mateBy(o: Man, x: f32, z: f32): Man? {
        let best: Man? = null;
        let gap: f32 = 99;
        for (let k = 1; k < 11; k++) {
            let m = this.match.men[k];
            let d = m.gap(x, z);
            if (m !== o && d < gap && !m.out) {
                gap = d;
                best = m;
            }
        }
        return best;
    }

    // For the best man that way, in front of him.
    private through(o: Man): void {
        let m = this.match;
        let best: Man? = null;
        let top: f32 = 0.62;
        for (let k = 1; k < 11; k++) {
            let to = m.men[k];
            let d = to.gap(o.x, o.z);
            if (to === o || d < 3 || d > 42 || to.out) {
                continue;
            }
            // Where he can be, not where he is.
            let ahead: f32 = this.z < -0.2 ? 4 : 0;
            let dx = to.x - o.x;
            let dz = to.z - ahead - o.z;
            let l = Mathf.max(Mathf.sqrt(dx * dx + dz * dz), 0.01);
            // Of two that way, rather the one who is not offside.
            let off = !m.lawful && m.beyond(to) > 0 ? <f32>0.2 : 0;
            let score = (dx * this.x + dz * this.z) / l - d * 0.006 - off;
            if (score > top) {
                top = score;
                best = to;
            }
        }
        if (best == null) {
            m.goX = clampf(o.x + this.x * 9, -kWide + 0.6, kWide - 0.6);
            m.goZ = clampf(o.z + this.z * 9, 0.8, kLong - 0.8);
            m.goFor = 1.6;
            return;
        }
        let d = best.gap(o.x, o.z);
        let ahead: f32 = this.z < -0.2 ? Mathf.min(7, best.z - 3) : 2.5;
        this.tell("Through ball");
        m.passTo(o, best, d > 24 || (d > 10 && m.lane(0, o.x, o.z, best.x, best.z - ahead) < 0.4), Mathf.max(ahead, 0));
    }

    // Real seconds, before the match moves.
    advance(dt: f32, c: Camera): void {
        let m = this.match;
        this.since += dt;
        this.sayAge += dt;
        if (this.down) {
            this.age += dt;
            this.since = 0;
        } else {
            this.trail = Mathf.max(0, this.trail - dt * 2.6);
        }
        m.human = this.active;
        if (this.leading && m.stage == Stage.play) {
            this.order = Order.none;
            let v = this.spot(c, this.at);
            let o = m.owner;
            if (o != null && o.side == 0) {
                if (m.restart == Restart.none && !m.hands) {
                    m.goX = v.x;
                    m.goZ = v.z;
                    m.goFor = 0.5;
                }
            } else {
                this.send(v, 0.5);
            }
        }
        if (this.order != Order.none) {
            this.orderAge += dt;
            let o = m.owner;
            if (this.orderAge > 4 || (o != null && o.side == 1)) {
                this.order = Order.none;
            } else {
                this.give();
            }
        }
    }

    // How fast time runs: slower while you have to think.
    get pace(): f32 {
        let m = this.match;
        if (!this.active || m.stage != Stage.play) {
            return 1;
        }
        let o = m.owner;
        if (o == null) {
            return m.holding == 0 ? <f32>0.86 : 0.95;
        }
        if (o.side == 1) {
            return 0.90;
        }
        return m.held < 0.5 && m.held >= 0 ? <f32>0.55 : up(0, o.z) > kLong - 20 ? <f32>0.68 : <f32>0.76;
    }
}
