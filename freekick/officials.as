// The referee and his two assistants: where they run and what they signal.
// They only watch match.as, which makes the calls. No drawing here.
import { wrap } from "./gait";
import { Card, Match, Restart, Stage, kLong, kWide, up } from "./match";
import { clampf } from "./physics";

const kLineX: f32 = kWide + 1.15; // the path of an assistant

export enum Sign {
    none = 0,
    whistle = 1,  // to his lips
    point = 2,    // which way the ball goes
    card = 3,
    up = 4,       // the flag straight up
    out = 5,      // the flag slantwise, the way a throw-in goes
    across = 6,   // the flag level, for a goal kick or across to an offside
    down = 7,     // the flag at the corner
}

export class Official {
    x: f32 = 0;
    z: f32 = 0;
    vx: f32 = 0;
    vz: f32 = 0;
    look: f32 = 0;
    toX: f32 = 0;
    toZ: f32 = 0;
    pace: f32 = 0;
    sign: Sign = Sign.none;
    age: f32 = 0;    // of the sign

    constructor(public id: i32) {}

    get speed(): f32 { return Mathf.sqrt(this.vx * this.vx + this.vz * this.vz); }

    show(sign: Sign): void {
        if (this.sign != sign) {
            this.sign = sign;
            this.age = 0;
        }
    }

    // Runs towards his place; `face` is where he looks when he is not in a hurry.
    run(dt: f32, face: f32): void {
        let dx = this.toX - this.x;
        let dz = this.toZ - this.z;
        let d = Mathf.sqrt(dx * dx + dz * dz);
        let v = Mathf.min(this.pace, d * 3.5);
        let tx: f32 = d > 0.05 ? dx / d * v : 0;
        let tz: f32 = d > 0.05 ? dz / d * v : 0;
        let ax = tx - this.vx;
        let az = tz - this.vz;
        let a = Mathf.sqrt(ax * ax + az * az);
        let k = a > 12 * dt ? 12 * dt / a : 1;
        this.vx += ax * k;
        this.vz += az * k;
        this.x += this.vx * dt;
        this.z += this.vz * dt;
        let fast = clampf((this.speed - 2.2) / 1.4, 0, 1);
        let way = face + wrap(Mathf.atan2(this.vx, this.vz) - face) * fast * fast * (3 - 2 * fast);
        this.look += wrap(way - this.look) * Mathf.min(1, dt * 7);
        this.age += dt;
    }
}

export class Crew {
    // The referee; the assistant at the end you attack, on the right; the
    // other one, on the left at your own end.
    men: Array<Official> = [new Official(0), new Official(1), new Official(2)];
    private side: f32 = 1;        // of the ball he keeps to
    private was: Stage = Stage.ready;
    private began: f32 = 0;

    // Everybody where he should be, at once.
    place(m: Match): void {
        for (let i = 0; i < 3; i++) {
            let a = this.men[i];
            a.sign = Sign.none;
            this.want(m, a);
            a.x = a.toX;
            a.z = a.toZ;
            a.vx = 0;
            a.vz = 0;
            a.look = this.facing(m, a);
        }
        this.was = m.stage;
        this.began = 0;
    }

    advance(dt: f32, m: Match): void {
        // No card before the referee is there.
        let r = this.men[0];
        if (m.stage == Stage.dead && m.card != Card.none && m.age > m.cardAt - 0.9 && m.age < m.cardAt && m.cardAt < 5) {
            let dx = m.meetX - r.x;
            let dz = m.meetZ - 0.7 - r.z;
            if (dx * dx + dz * dz > 2.5 * 2.5) {
                m.cardAt += dt;
                m.hold += dt;
            }
        }
        if (dt <= 0) {
            return;
        }
        this.began = m.stage == this.was ? this.began + dt : 0;
        this.was = m.stage;
        for (let i = 0; i < 3; i++) {
            let a = this.men[i];
            this.want(m, a);
            this.signal(m, a);
            a.run(dt, this.facing(m, a));
        }
    }

    // The assistant who has to do with a place on the pitch.
    near(z: f32): Official {
        return this.men[z < kLong * 0.5 ? 1 : 2];
    }

    private want(m: Match, a: Official): void {
        let b = m.ball.pos;
        if (a.id > 0) {
            // Level with the last man but one, or with the ball if it is nearer
            // the goal, in his own half of the pitch.
            let end = a.id - 1;
            a.toX = a.id == 1 ? kLineX : -kLineX;
            a.toZ = up(end, m.line(end));
            if (m.stage == Stage.dead) {
                if (m.offside && m.dueSide != end) {
                    a.toZ = m.offLine;
                } else if ((m.restart == Restart.corner || m.restart == Restart.goalKick) && this.near(m.dueZ) === a) {
                    a.toZ = up(end, kLong - 0.6);
                }
            }
            a.pace = clampf(Mathf.abs(a.toZ - a.z) * 2.4, 0, 7.2);
            return;
        }
        // The referee follows the play a few metres off, on the side with more
        // room, and stays out of the way.
        if (Mathf.abs(b.x) > 5) {
            this.side = b.x > 0 ? -1 : 1;
        }
        let back: f32 = m.holding == 0 ? 1 : -1;
        a.toX = b.x + this.side * 7.5;
        a.toZ = b.z + back * 4.5;
        if (m.stage == Stage.dead) {
            if (m.card != Card.none) {
                a.toX = m.meetX;
                a.toZ = m.meetZ - 0.7;
            } else if (m.restart == Restart.penalty) {
                a.toX = 7;
                a.toZ = up(m.dueSide, kLong - 8);
            } else if (m.restart == Restart.corner) {
                a.toX = m.dueX > 0 ? -9 : 9;
                a.toZ = up(m.dueSide, kLong - 13);
            } else if (m.restart == Restart.goalKick) {
                a.toX = 8;
                a.toZ = up(m.dueSide, 26);
            }
        } else if (m.restart == Restart.kickOff) {
            a.toX = m.dueSide == 0 ? -5.5 : 5.5;
            a.toZ = kLong * 0.5 - 3;
        } else if (m.restart == Restart.penalty) {
            a.toX = 7;
            a.toZ = up(m.dueSide, kLong - 8);
        }
        // Round anybody in his way.
        for (let i = 0; i < m.men.length; i++) {
            let n = m.men[i];
            let dx = a.x - n.x;
            let dz = a.z - n.z;
            let d = Mathf.sqrt(dx * dx + dz * dz);
            if (d < 1.8 && d > 0.05 && n.id != m.booked && !n.out) {
                a.toX += dx / d * (1.8 - d) * 1.8;
                a.toZ += dz / d * (1.8 - d) * 1.8;
            }
        }
        a.toX = clampf(a.toX, -kWide + 2, kWide - 2);
        a.toZ = clampf(a.toZ, 2, kLong - 2);
        let far = Mathf.sqrt((a.toX - a.x) * (a.toX - a.x) + (a.toZ - a.z) * (a.toZ - a.z));
        a.pace = m.stage == Stage.goal ? 2 : far < 1 ? far * 1.5 : clampf(far * 1.1, 1.5, m.stage != Stage.dead ? 6.6 : m.card != Card.none ? <f32>9 : 7.4);
    }

    private signal(m: Match, a: Official): void {
        let t = m.age;
        if (a.id == 0) {
            if (m.stage == Stage.dead) {
                let stopped = m.booked >= 0; // a foul or an offside, not just out of play
                if (stopped && t < 0.95) {
                    a.show(Sign.whistle);
                } else if (m.card != Card.none) {
                    a.show(t > m.cardAt - 0.35 && t < m.cardAt + 1.5 ? Sign.card : Sign.none);
                } else {
                    a.show(t > (stopped ? <f32>1.05 : 0.25) && t < m.hold + 0.3 ? Sign.point : Sign.none);
                }
            } else if (m.stage == Stage.goal) {
                a.show(t < 0.8 ? Sign.whistle : t < 2.6 ? Sign.point : Sign.none);
            } else if (m.stage == Stage.half || m.stage == Stage.over || (m.restart == Restart.kickOff && t < 0.7)) {
                a.show(Sign.whistle);
            } else {
                a.show(Sign.none);
            }
            return;
        }
        let end = a.id - 1; // the side that attacks at his end
        let mine = this.near(m.dueZ) === a;
        if (m.stage != Stage.dead) {
            a.show(Sign.none);
        } else if (m.offside) {
            a.show(m.dueSide != end ? (t < 1.9 ? Sign.up : t < 3.2 ? Sign.across : Sign.none) : Sign.none);
        } else if (!mine || t < 0.12) {
            a.show(Sign.none);
        } else if (m.restart == Restart.throwIn) {
            a.show(t < 1.7 && m.dueX * a.toX > 0 ? Sign.out : Sign.none);
        } else if (m.restart == Restart.corner) {
            a.show(t < 1.7 ? Sign.down : Sign.none);
        } else if (m.restart == Restart.goalKick) {
            a.show(t < 1.7 ? Sign.across : Sign.none);
        } else {
            a.show(Sign.none);
        }
    }

    // Where he looks when he stands or walks.
    private facing(m: Match, a: Official): f32 {
        let b = m.ball.pos;
        let see = Mathf.atan2(b.x - a.x, b.z - a.z);
        if (a.id > 0) {
            // Square to the pitch, whatever he signals.
            return a.id == 1 ? -Mathf.PI * 0.5 : Mathf.PI * 0.5;
        }
        if (a.sign == Sign.card || (m.stage == Stage.dead && m.card != Card.none && a.speed < 2.5)) {
            let n = m.men[m.booked];
            return Mathf.atan2(n.x - a.x, n.z - a.z);
        }
        if (a.sign == Sign.point) {
            if (m.stage == Stage.goal) {
                return Mathf.atan2(-a.x, kLong * 0.5 - a.z);
            }
            // The arm goes out to his right front: turned a little to its left.
            let way: f32 = m.dueSide == 0 ? Mathf.PI : 0;
            return m.restart == Restart.penalty ? Mathf.atan2(-a.x, up(m.dueSide, kLong - 8) - a.z) : way + 0.7;
        }
        return see;
    }
}
