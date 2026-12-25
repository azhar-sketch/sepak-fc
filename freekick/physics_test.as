import { Tests } from "rive/test";
import { Vector } from "rive/vector";
import {
    Ball, Shot, kick, shotBend, shotHeight, kStep, kBallRadius, kGoalHalf, kGoalHeight, kPostRadius,
    kShotDistance, kWallDistance, kHitGround, kHitPost, kHitNet,
} from "./physics";

class Flight {
    x: f32 = 0;      // where it meets the goal line
    y: f32 = 0;
    wallY: f32 = 0;  // height over the wall
    bow: f32 = 0;    // widest gap from the straight line, start to goal; right is positive
    time: f32 = 0;
}

@editTime
function fly(shot: Shot, right: bool, power: f32, phase: f32 = 1): Flight {
    let ball = new Ball();
    ball.place(0, kShotDistance);
    kick(ball, shot, right, power, 0, -1, phase);
    let out = new Flight();
    let xs: Array<f32> = [];
    let zs: Array<f32> = [];
    while (ball.pos.z > 0 && ball.time < 4) {
        ball.fly(kStep);
        xs.push(ball.pos.x);
        zs.push(ball.pos.z);
        if (ball.pos.z > kShotDistance - kWallDistance) {
            out.wallY = ball.pos.y;
        }
    }
    out.x = ball.pos.x;
    out.y = ball.pos.y;
    out.time = ball.time;
    for (let i = 0; i < xs.length; i++) {
        let line = out.x * (1 - zs[i] / kShotDistance);
        if (Mathf.abs(xs[i] - line) > Mathf.abs(out.bow)) {
            out.bow = xs[i] - line;
        }
    }
    return out;
}

export class PhysicsTests extends Tests {
    override run(): void {
        group("shots", () => {
            test("table", (expect) => {
                let names = ["curve", "knuckle", "power", "chip", "trivela"];
                for (let s = 0; s < 5; s++) {
                    for (let p = 2; p <= 10; p += 2) {
                        let f = fly(<Shot>s, true, <f32>p / 10);
                        console.log(names[s] + " p" + p.toString() + " x " + f.x.toString() + " y " + f.y.toString()
                            + " wall " + f.wallY.toString() + " bow " + f.bow.toString() + " t " + f.time.toString());
                    }
                }
                expect.that(true).is(true);
            });
            test("curve and trivela bend opposite ways, clearly", (expect) => {
                let curve = fly(Shot.curve, true, 0.6);
                let trivela = fly(Shot.trivela, true, 0.6);
                expect.that(curve.bow).greaterThan(1.9);
                expect.that(trivela.bow).lessThan(-1.6);
            });
            test("every shot but the knuckle ends where it is aimed", (expect) => {
                let shots: Array<Shot> = [Shot.curve, Shot.power, Shot.chip, Shot.trivela];
                for (let i = 0; i < shots.length; i++) {
                    for (let p = 0; p <= 10; p += 5) {
                        let f = fly(shots[i], true, <f32>p / 10);
                        expect.that(Mathf.abs(f.x)).lessThan(0.25);
                        expect.that(Mathf.abs(f.y - shotHeight(<f32>p / 10))).lessThan(0.25);
                    }
                }
            });
            test("the left foot mirrors the right", (expect) => {
                let right = fly(Shot.curve, true, 0.6);
                let left = fly(Shot.curve, false, 0.6);
                expect.that(Mathf.abs(right.bow + left.bow)).lessThan(0.05);
                expect.that(shotBend(Shot.curve, true)).is(-1);
                expect.that(shotBend(Shot.trivela, true)).is(1);
            });
            test("power is the straightest and fastest, chip the slowest", (expect) => {
                expect.that(Mathf.abs(fly(Shot.power, true, 0.6).bow)).lessThan(0.3);
                expect.that(fly(Shot.power, true, 0.6).time).lessThan(fly(Shot.curve, true, 0.6).time);
                expect.that(fly(Shot.chip, true, 0.6).time).greaterThan(fly(Shot.curve, true, 0.6).time);
            });
            test("curve, trivela and chip clear a jumping wall and dip under the bar", (expect) => {
                let shots: Array<Shot> = [Shot.curve, Shot.trivela, Shot.chip];
                for (let i = 0; i < shots.length; i++) {
                    let f = fly(shots[i], true, 0.68);
                    expect.that(f.y).lessThan(kGoalHeight - kBallRadius);
                    expect.that(f.wallY).greaterThan(2.2);
                }
            });
            test("a knuckle ball differs from kick to kick", (expect) => {
                let a = fly(Shot.knuckle, true, 0.6, 1);
                let b = fly(Shot.knuckle, true, 0.6, 3);
                expect.that(Mathf.abs(a.x - b.x)).greaterThan(0.2);
            });
        });
        group("contacts", () => {
            test("bounces off the grass", (expect) => {
                let b = new Ball();
                b.pos = Vector.xyz(0, 0.1, 5);
                b.vel = Vector.xyz(0, -6, -10);
                expect.that(b.ground()).is(kHitGround);
                expect.that(b.vel.y).greaterThan(2);
                expect.that(b.vel.y).lessThan(5);
            });
            test("comes back off a post", (expect) => {
                let b = new Ball();
                b.pos = Vector.xyz(kGoalHalf + kPostRadius, 1, 0.15);
                b.vel = Vector.xyz(0, 0, -25);
                expect.that(b.frame()).is(kHitPost);
                expect.that(b.vel.z).greaterThan(10);
            });
            test("the net holds a hard shot", (expect) => {
                let b = new Ball();
                b.pos = Vector.xyz(1, 1.2, -0.2);
                b.vel = Vector.xyz(2, 0, -30);
                let hit = 0;
                for (let i = 0; i < 480; i++) {
                    b.fly(kStep);
                    hit |= b.net(true, kStep);
                    b.ground();
                }
                expect.that(hit & kHitNet).is(kHitNet);
                expect.that(b.pos.z).greaterThan(-3);
                expect.that(b.pos.z).lessThan(0);
            });
            test("a moving capsule pushes the ball", (expect) => {
                let b = new Ball();
                b.pos = Vector.xyz(0.1, 1, 0);
                b.vel = Vector.xyz(-10, 0, 0);
                let hit = b.capsule(Vector.xyz(-0.05, 0, 0), Vector.xyz(-0.05, 2, 0), 0.1, Vector.xyz(3, 0, 0), 0.4);
                expect.that(hit).is(true);
                expect.that(b.vel.x).greaterThan(3);
            });
        });
    }
}
