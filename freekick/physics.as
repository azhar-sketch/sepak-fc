// Ball flight and contacts. No drawing here, so `rive --test` can check it.
// Metres and seconds. The goal line is z = 0, the net is at z < 0, the kicker
// stands at z > 0 and shoots towards -z. x is to the right, y is up.
import { Vector } from "rive/vector";

export const kGoalHalf: f32 = 3.66;
export const kGoalHeight: f32 = 2.44;
export const kNetDepth: f32 = 1.9;
export const kNetTop: f32 = 0.9; // depth of the net's roof
export const kPostRadius: f32 = 0.07;
export const kBallRadius: f32 = 0.13;
export const kWallDistance: f32 = 9.15;
export const kShotDistance: f32 = 22;
export const kStep: f32 = 1.0 / 240.0;

const kGravity: f32 = 9.81;
const kDrag: f32 = 0.0125;   // 0.5 * rho * area * Cd / mass
const kMagnus: f32 = 0.0046; // sideways acceleration per rad/s per m/s

export enum Shot { curve = 0, knuckle = 1, power = 2, chip = 3, trivela = 4 }

// What a ball touched in a step, as bits.
export const kHitGround: i32 = 1;
export const kHitPost: i32 = 2;
export const kHitWall: i32 = 4;
export const kHitKeeper: i32 = 8;
export const kHitNet: i32 = 16;

export function clampf(v: f32, lo: f32, hi: f32): f32 {
    return v < lo ? lo : v > hi ? hi : v;
}

export function smooth01(v: f32): f32 {
    let t = clampf(v, 0, 1);
    return t * t * (3 - 2 * t);
}

export class Ball {
    pos: Vector = Vector.xyz(0, kBallRadius, 0);
    vel: Vector = Vector.xyz(0, 0, 0);
    spin: Vector = Vector.xyz(0, 0, 0); // rad/s
    // Orientation, as the images of the x, y and z axes.
    ax: Vector = Vector.xyz(1, 0, 0);
    ay: Vector = Vector.xyz(0, 1, 0);
    az: Vector = Vector.xyz(0, 0, 1);
    time: f32 = 0;
    wobble: f32 = 0;     // knuckle strength, m/s2
    wobblePhase: f32 = 0;
    touched: bool = false; // hit something since the kick

    place(x: f32, z: f32): void {
        this.pos = Vector.xyz(x, kBallRadius, z);
        this.vel = Vector.xyz(0, 0, 0);
        this.spin = Vector.xyz(0, 0, 0);
        this.time = 0;
        this.wobble = 0;
        this.touched = false;
    }

    // Takes over the flight that `kick` worked out on another ball.
    launch(from: Ball): void {
        this.vel = from.vel;
        this.spin = from.spin;
        this.wobble = from.wobble;
        this.wobblePhase = from.wobblePhase;
        this.time = 0;
        this.touched = false;
    }

    // Gravity, drag, Magnus force from the spin, and the knuckle's drift.
    fly(dt: f32): void {
        let v = this.vel;
        let speed = v.length();
        let acc = Vector.xyz(0, -kGravity, 0) - v * (kDrag * speed);
        acc = acc + Vector.cross3(this.spin, v) * kMagnus;
        if (this.wobble > 0 && !this.touched && speed > 8) {
            // The side force of a ball without spin changes sign in flight.
            let t = this.time;
            let p = this.wobblePhase;
            let ramp = smooth01(t * 3.5);
            let side = Mathf.sin(t * 6.2 + p) + 0.6 * Mathf.sin(t * 12.7 + p * 2.7);
            let lift = Mathf.sin(t * 6.1 + p * 1.7) - 0.12;
            let flat = Mathf.sqrt(v.x * v.x + v.z * v.z) + 0.0001;
            acc = acc + Vector.xyz(-v.z / flat, 0, v.x / flat) * (side * this.wobble * ramp);
            acc = acc + Vector.xyz(0, 1, 0) * (lift * this.wobble * 0.45 * ramp);
        }
        this.vel = v + acc * dt;
        this.pos = this.pos + this.vel * dt;
        this.spin = this.spin * (1 - 0.18 * dt);
        this.time += dt;
    }

    // Turns the drawn ball. Real spin aliases at 60 fps, so it shows slower.
    turn(dt: f32): void {
        let w = this.spin.length();
        if (w < 0.01) {
            return;
        }
        let axis = this.spin * (1 / w);
        let angle = Mathf.min(w * 0.42, 26) * dt;
        let c = Mathf.cos(angle);
        let s = Mathf.sin(angle);
        this.ax = rotate(this.ax, axis, c, s);
        this.ay = rotate(this.ay, axis, c, s).normalized();
        this.ax = (this.ax - this.ay * this.ax.dot(this.ay)).normalized();
        this.az = Vector.cross3(this.ax, this.ay);
    }

    // Grass: bounce, and friction that trades spin for speed.
    ground(): i32 {
        if (this.pos.y >= kBallRadius) {
            return 0;
        }
        this.pos = Vector.xyz(this.pos.x, kBallRadius, this.pos.z);
        if (this.vel.y < 0) {
            let hard = this.vel.y < -0.9;
            let up: f32 = hard ? -this.vel.y * 0.58 : 0;
            // Speed of the contact point over the grass.
            let slipX = this.vel.x + this.spin.z * kBallRadius;
            let slipZ = this.vel.z - this.spin.x * kBallRadius;
            let grip: f32 = hard ? 0.16 : 0.02;
            this.vel = Vector.xyz(this.vel.x - slipX * grip, up, this.vel.z - slipZ * grip);
            this.spin = Vector.xyz(
                this.spin.x + slipZ * grip * 2.5 / kBallRadius * 0.6,
                this.spin.y * (hard ? <f32>0.7 : <f32>0.995),
                this.spin.z - slipX * grip * 2.5 / kBallRadius * 0.6);
            if (!hard) {
                this.vel = Vector.xyz(this.vel.x * 0.9965, 0, this.vel.z * 0.9965);
            }
            return hard ? kHitGround : 0;
        }
        return 0;
    }

    // Bounces off a capsule from `a` to `b` that moves at `move`.
    capsule(a: Vector, b: Vector, radius: f32, move: Vector, bounce: f32): bool {
        let ab = b - a;
        let len = ab.lengthSquared();
        let t = len > 0.000001 ? clampf((this.pos - a).dot(ab) / len, 0, 1) : 0;
        let near = a + ab * t;
        let d = this.pos - near;
        let dist = d.length();
        let reach = radius + kBallRadius;
        if (dist >= reach) {
            return false;
        }
        let n = dist > 0.0001 ? d * (1 / dist) : Vector.xyz(0, 0, 1);
        this.pos = near + n * reach;
        let rel = this.vel - move;
        let into = rel.dot(n);
        if (into < 0) {
            let along = rel - n * into;
            this.vel = move + along * 0.86 - n * (into * bounce);
            // The rub leaves some spin behind.
            this.spin = this.spin * 0.45 + Vector.cross3(n, along) * (0.8 / kBallRadius * 0.4);
            this.touched = true;
            return true;
        }
        return false;
    }

    frame(): i32 {
        let still = Vector.xyz(0, 0, 0);
        let h = kGoalHeight + kPostRadius;
        let x = kGoalHalf + kPostRadius;
        let hit = this.capsule(Vector.xyz(-x, 0, 0), Vector.xyz(-x, h, 0), kPostRadius, still, 0.72);
        hit = this.capsule(Vector.xyz(x, 0, 0), Vector.xyz(x, h, 0), kPostRadius, still, 0.72) || hit;
        hit = this.capsule(Vector.xyz(-x, h, 0), Vector.xyz(x, h, 0), kPostRadius, still, 0.72) || hit;
        return hit ? kHitPost : 0;
    }

    // The net gives: past its rest shape it pulls back and kills the speed.
    // `inside` says which side of the netting the ball is on.
    net(inside: bool, dt: f32): i32 {
        let p = this.pos;
        if (p.z > 0) {
            return 0;
        }
        if (!inside) {
            // Outside: side netting, roof and back are walls that give.
            let outX = Mathf.abs(p.x) - kGoalHalf;
            if (outX > -0.35 && outX < kBallRadius && p.y < kGoalHeight && p.z > -kNetDepth && this.vel.x * p.x < 0) {
                this.pos = Vector.xyz(p.x > 0 ? kGoalHalf + kBallRadius : -kGoalHalf - kBallRadius, p.y, p.z);
                this.vel = Vector.xyz(-this.vel.x * 0.15, this.vel.y * 0.6, this.vel.z * 0.4);
                this.touched = true;
                return kHitNet;
            }
            if (Mathf.abs(p.x) < kGoalHalf && p.z > -kNetTop && p.y < kGoalHeight + kBallRadius && p.y > kGoalHeight - 0.4 && this.vel.y < 0) {
                this.pos = Vector.xyz(p.x, kGoalHeight + kBallRadius, p.z);
                this.vel = Vector.xyz(this.vel.x * 0.5, -this.vel.y * 0.25, this.vel.z * 0.5 - 0.6);
                this.touched = true;
                return kHitNet;
            }
            return 0;
        }
        let back = netBack(p.y);
        let hit = false;
        let v = this.vel;
        let slow = Mathf.exp(-11 * dt);
        if (p.z < -back + kBallRadius) {
            let over = -back + kBallRadius - p.z;
            v = Vector.xyz(v.x * slow, v.y * slow, v.z * slow + over * 210 * dt);
            hit = true;
        }
        if (Mathf.abs(p.x) > kGoalHalf - kBallRadius) {
            let over = Mathf.abs(p.x) - kGoalHalf + kBallRadius;
            let s: f32 = p.x > 0 ? -1 : 1;
            v = Vector.xyz(v.x * slow + s * over * 260 * dt, v.y * slow, v.z * slow);
            hit = true;
        }
        if (p.y > kGoalHeight - kBallRadius && p.z < 0) {
            let over = p.y - kGoalHeight + kBallRadius;
            v = Vector.xyz(v.x * slow, v.y * slow - over * 260 * dt, v.z * slow);
            hit = true;
        }
        if (hit) {
            // Netting drapes, it does not throw the ball back.
            v = Vector.xyz(p.x > 0 ? Mathf.max(v.x, -1.5) : Mathf.min(v.x, 1.5), v.y, Mathf.min(v.z, 1.1));
            this.touched = true;
        }
        this.vel = v;
        return hit ? kHitNet : 0;
    }
}

// How far behind the line the netting hangs at height `y`.
export function netBack(y: f32): f32 {
    let t = clampf(y / kGoalHeight, 0, 1);
    return kNetDepth + (kNetTop - kNetDepth) * t * t;
}

function rotate(v: Vector, axis: Vector, c: f32, s: f32): Vector {
    return v * c + Vector.cross3(axis, v) * s + axis * (axis.dot(v) * (1 - c));
}

export function shotSpeed(shot: Shot, power: f32): f32 {
    switch (shot) {
        case Shot.curve: return 20 + 4.5 * power;
        case Shot.knuckle: return 23.5 + 6 * power;
        case Shot.power: return 26 + 8 * power;
        case Shot.chip: return 16.5 + 3 * power;
        default: return 20.5 + 5 * power;
    }
}

// Which way the ball bends: -1 left, 1 right, 0 straight.
export function shotBend(shot: Shot, rightFoot: bool): f32 {
    let inside: f32 = rightFoot ? -1 : 1; // the inside of the foot curls across the body
    if (shot == Shot.curve) {
        return inside;
    }
    return shot == Shot.trivela ? -inside : 0;
}

// Height the shot reaches on the goal line with nothing in its way.
export function shotHeight(power: f32): f32 {
    return 0.25 + 2.95 * Mathf.pow(clampf(power, 0, 1), 1.15);
}

function setSpin(ball: Ball, shot: Shot, rightFoot: bool, dx: f32, dz: f32): void {
    let side: f32 = 0; // positive bends left
    let top: f32 = 0;  // positive dips
    switch (shot) {
        case Shot.curve: side = 150; top = 20; break;
        case Shot.trivela: side = -128; top = 16; break;
        case Shot.power: side = 5; top = 6; break;
        case Shot.chip: side = 6; top = -10; break;
        default: break;
    }
    if (!rightFoot) {
        side = -side;
    }
    // Topspin turns about the axis to the ball's left.
    ball.spin = Vector.xyz(dz * top, side, -dx * top);
}

// Kicks the ball so that it ends up on the flat unit direction (dx, dz), at
// the height on the goal line that `power` asks for. A ball with side spin
// leaves well wide of that line and swings back onto it. Each try flies the
// ball to the goal line and turns the launch by what it missed.
export function kick(ball: Ball, shot: Shot, rightFoot: bool, power: f32, dx: f32, dz: f32, phase: f32): void {
    let start = ball.pos;
    let speed = shotSpeed(shot, power);
    let want = shotHeight(power);
    let aim = Mathf.atan2(dx, -dz);
    let turn = aim;
    let rise: f32 = shot == Shot.chip ? 0.5 : 0.2;
    let probe = new Ball();
    for (let i = 0; i < 9; i++) {
        launchAt(probe, start, shot, rightFoot, speed, turn, rise);
        for (let n = 0; n < 400 && probe.pos.z > 0; n++) {
            probe.fly(kStep * 2);
        }
        let ax = probe.pos.x - start.x;
        let az = start.z - probe.pos.z;
        let far = Mathf.sqrt(ax * ax + az * az) + 0.001;
        turn += clampf(aim - Mathf.atan2(ax, az), -0.3, 0.3);
        rise = clampf(rise + clampf((want - probe.pos.y) / far, -0.2, 0.2), -0.05, 0.85);
    }
    launchAt(ball, start, shot, rightFoot, speed, turn, rise);
    ball.wobble = shot == Shot.knuckle ? 15 : 0;
    ball.wobblePhase = phase;
}

function launchAt(ball: Ball, start: Vector, shot: Shot, rightFoot: bool, speed: f32, turn: f32, rise: f32): void {
    let dx = Mathf.sin(turn);
    let dz = -Mathf.cos(turn);
    ball.pos = start;
    ball.vel = Vector.xyz(dx * Mathf.cos(rise), Mathf.sin(rise), dz * Mathf.cos(rise)) * speed;
    setSpin(ball, shot, rightFoot, dx, dz);
    ball.time = 0;
    ball.touched = false;
}
