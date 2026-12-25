// The kicker must move without pops: no joint may change speed too suddenly.
import { Expect, Tests } from "rive/test";
import { Vector } from "rive/vector";
import { Bone } from "./body";
import { Cast } from "./cast";
import { Ball, Shot, kShotDistance } from "./physics";
import { runUps } from "./runup";

const kFrame: f32 = 1.0 / 60.0;

class Jolt {
    worst: f32 = 0;
    at: f32 = 0;
    bone: i32 = 0;
}

enum Part { trunk = 0, standing = 1, kicking = 2 }

// The sharpest change of speed of a joint from one frame to the next, m/s.
// The legs swing by nature, the kicking one most of all.
@editTime
function jolt(shot: Shot, right: bool, part: Part, style: i32): Jolt {
    let cast = new Cast(-2.6, kShotDistance);
    cast.style(style);
    let ball = new Ball();
    ball.place(-2.6, kShotDistance);
    for (let i = 0; i < 90; i++) {
        cast.advance(kFrame, right, ball, i > 60 ? 0.7 : 0);
    }
    let thigh = (part == Part.kicking) == right ? Bone.thighR : Bone.thighL;
    let parts: Array<i32> = part == Part.trunk
        ? [0, Bone.chest, Bone.head, Bone.foreL, Bone.foreR]
        : [thigh + 1, thigh + 2];
    let last: Array<Vector> = [];
    let speed: Array<Vector> = [];
    for (let i = 0; i < parts.length; i++) {
        last.push(cast.kicker.joint(parts[i]));
        speed.push(Vector.xyz(0, 0, 0));
    }
    cast.run(shot, right, 0.12, -0.993);
    let out = new Jolt();
    let struck = false;
    while (cast.since < 1.4) {
        cast.advance(kFrame, right, ball, 0);
        if (!struck && cast.since >= 0) {
            struck = true;
            ball.vel = Vector.xyz(2, 5, -22);
            cast.struck(ball);
        }
        for (let i = 0; i < parts.length; i++) {
            let now = cast.kicker.joint(parts[i]);
            let v = (now - last[i]) * 60;
            let j = (v - speed[i]).length();
            if (j > out.worst) {
                out.worst = j;
                out.at = cast.since;
                out.bone = parts[i];
            }
            last[i] = now;
            speed[i] = v;
        }
    }
    return out;
}

// One case for each shot and foot: a case may only run for two seconds.
@editTime
function smooth(expect: Expect, shot: Shot, right: bool, style: i32 = 0): void {
    let most: StaticArray<f32> = [1.4, 3, 9];
    for (let p = 0; p < 3; p++) {
        let j = jolt(shot, right, <Part>p, style);
        console.log("jolt shot " + (<i32>shot).toString() + " style " + style.toString() + " part " + p.toString() + " " + j.worst.toString()
            + " bone " + j.bone.toString() + " at " + j.at.toString());
        expect.that(j.worst).lessThan(most[p]);
    }
}

// Never backwards, and there at the end.
@editTime
function onward(expect: Expect): void {
    let all = runUps();
    for (let i = 0; i < all.length; i++) {
        let last: f32 = 0;
        for (let t = -all[i].time; t <= 0; t += 0.02) {
            let s = all[i].way.at(t);
            expect.that(s).greaterThan(last - 0.004);
            last = s;
        }
        expect.that(all[i].way.at(0)).greaterThan(0.999);
    }
}

export class MotionTests extends Tests {
    override run(): void {
        group("the strike has no pops", () => {
            test("curve, right foot", (expect) => {
                smooth(expect, Shot.curve, true);
            });
            test("curve, left foot", (expect) => {
                smooth(expect, Shot.curve, false);
            });
            test("knuckle, right foot", (expect) => {
                smooth(expect, Shot.knuckle, true);
            });
            test("knuckle, left foot", (expect) => {
                smooth(expect, Shot.knuckle, false);
            });
            test("power, right foot", (expect) => {
                smooth(expect, Shot.power, true);
            });
            test("power, left foot", (expect) => {
                smooth(expect, Shot.power, false);
            });
            test("chip, right foot", (expect) => {
                smooth(expect, Shot.chip, true);
            });
            test("chip, left foot", (expect) => {
                smooth(expect, Shot.chip, false);
            });
            test("trivela, right foot", (expect) => {
                smooth(expect, Shot.trivela, true);
            });
            test("trivela, left foot", (expect) => {
                smooth(expect, Shot.trivela, false);
            });
        });
        group("every run-up is smooth", () => {
            test("they only go forward", (expect) => {
                onward(expect);
            });
            test("run-up 1, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 1);
            });
            test("run-up 1, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 1);
            });
            test("run-up 2, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 2);
            });
            test("run-up 2, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 2);
            });
            test("run-up 3, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 3);
            });
            test("run-up 3, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 3);
            });
            test("run-up 4, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 4);
            });
            test("run-up 4, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 4);
            });
            test("run-up 5, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 5);
            });
            test("run-up 5, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 5);
            });
            test("run-up 6, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 6);
            });
            test("run-up 6, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 6);
            });
            test("run-up 7, right foot", (expect) => {
                smooth(expect, Shot.curve, true, 7);
            });
            test("run-up 7, left foot", (expect) => {
                smooth(expect, Shot.curve, false, 7);
            });
        });
    }
}
