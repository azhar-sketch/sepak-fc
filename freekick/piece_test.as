// Set pieces: how often they come off, and that the match goes on after them.
import { Tests } from "rive/test";
import { Ending, Match, Stage, kMen } from "./match";
import { Kind, Piece, Shootout, Step } from "./piece";
import { Shot } from "./physics";
import { Vector } from "rive/vector";

const kTick: f32 = 0.02;

@editTime
function piece(kind: Kind, seed: u32): Piece {
    let m = new Match(seed);
    m.begin();
    let p = new Piece(m);
    p.camera.width = 390;
    p.camera.height = 844;
    p.begin(kind, 9);
    return p;
}

@editTime
function play(p: Piece, seconds: f32): void {
    for (let t: f32 = 0; t < seconds && p.step != Step.over; t += kTick) {
        p.advance(kTick);
        p.match.advance(kTick);
    }
}

@editTime
function penalties(x: f32, power: f32, shot: Shot, n: i32): i32 {
    let goals = 0;
    for (let i = 0; i < n; i++) {
        let p = piece(Kind.penalty, 11 + i * 7);
        p.shoot(x, -8, power, shot, true);
        play(p, 6);
        goals += p.end == Ending.goal ? 1 : 0;
    }
    return goals;
}

@editTime
function corners(cross: i32, off: f32, n: i32): i32 {
    let goals = 0;
    for (let i = 0; i < n; i++) {
        let p = piece(Kind.corner, 5 + i * 13);
        p.cross = cross;
        p.drive();
        for (let t: f32 = 0; t < 8 && p.step != Step.over; t += kTick) {
            p.advance(kTick);
            p.match.advance(kTick);
            if (p.ring && p.left < off + 0.01) {
                p.head(p.camera.project(Vector.xyz(p.goalX, p.goalY, 0)), true);
            }
        }
        goals += p.end == Ending.goal ? 1 : 0;
    }
    return goals;
}

export class PieceTests extends Tests {
    override run(): void {
    group("Set pieces", () => {
        test("a good penalty mostly goes in, a poor one often does not", (expect) => {
            let good = penalties(2.7, 0.35, Shot.power, 24);
            let poor = penalties(1.4, 0.05, Shot.power, 24);
            console.log("penalties in the corner " + good.toString() + "/24, near him " + poor.toString() + "/24");
            expect.that(good).greaterThan(14);
            expect.that(poor).lessThan(good);
        });

        test("a penalty wide of the post is a miss", (expect) => {
            expect.that(penalties(5, 0.3, Shot.power, 4)).is(0);
        });

        test("a header on time scores more than one off it", (expect) => {
            let on = corners(0, 0.03, 16);
            let off = corners(0, 0.26, 16);
            console.log("headers on time " + on.toString() + "/16, early " + off.toString() + "/16");
            expect.that(on).greaterThan(4);
            expect.that(off).lessThan(on);
        });

        test("every way of crossing reaches his head", (expect) => {
            for (let c = 0; c < 4; c++) {
                let p = piece(Kind.corner, 40 + c);
                p.cross = c;
                p.drive();
                for (let t: f32 = 0; t < 8 && (p.step != Step.fly || p.left > 0.01); t += kTick) {
                    p.advance(kTick);
                    p.match.advance(kTick);
                }
                expect.that((p.match.ball.pos - p.fate).length()).lessThan(0.6);
                expect.that(p.man.gap(p.fate.x, p.fate.z)).lessThan(0.8);
            }
        });

        test("a dive the right way saves", (expect) => {
            let saved = 0;
            for (let i = 0; i < 12; i++) {
                let p = piece(Kind.save, 3 + i * 5);
                p.come();
                for (let t: f32 = 0; t < 8 && p.step != Step.over; t += kTick) {
                    p.advance(kTick);
                    p.match.advance(kTick);
                    if (p.step == Step.fly && !p.dived && p.age > 0.08) {
                        let m = p.match;
                        m.foresee(m.men[11]);
                        p.dive(p.camera.project(Vector.xyz(m.passX, m.passY, 0)));
                    }
                }
                saved += p.end != Ending.goal ? 1 : 0;
            }
            expect.that(saved).greaterThan(10);
        });

        test("standing still lets it in", (expect) => {
            let goals = 0;
            for (let i = 0; i < 12; i++) {
                let p = piece(Kind.save, 3 + i * 5);
                p.come();
                play(p, 8);
                goals += p.end == Ending.goal ? 1 : 0;
            }
            expect.that(goals).greaterThan(8);
        });

        test("the match goes on after a corner", (expect) => {
            let p = piece(Kind.corner, 77);
            p.drive();
            play(p, 8);
            p.leave();
            let m = p.match;
            let at = <f32>m.minute;
            for (let t: f32 = 0; t < 12; t += kTick) {
                m.advance(kTick);
                if (m.stage == Stage.goal && m.age > 1) {
                    m.resume();
                }
            }
            expect.that(<f32>m.minute).greaterThan(at);
            for (let i = 0; i < kMen; i++) {
                expect.that(m.men[i].x == m.men[i].x).is(true);
            }
        });

        test("a shoot-out ends when nobody can catch up", (expect) => {
            let s = new Shootout();
            for (let i = 0; i < 3; i++) {
                expect.that(s.mine).is(true);
                s.add(true);
                expect.that(s.winner).is(0);
                s.add(false);
            }
            expect.that(s.winner).is(1);
            let d = new Shootout();
            for (let i = 0; i < 10; i++) {
                d.add(true);
                expect.that(d.winner).is(0);
            }
            d.add(false);
            expect.that(d.winner).is(0);
            d.add(true);
            expect.that(d.winner).is(-1);
        });
    });
    }
}
