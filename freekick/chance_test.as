// The moments of a match that are played in a scene of their own: when they
// come, how often, and what is left of them in the match.
import { Expect, Tests } from "rive/test";
import { theirs, Chance, Ending, Man, Match, Restart, Stage, kLong, up } from "./match";

const kFrame: f32 = 1.0 / 60.0;

// Man `id` has the ball `far` metres up the pitch; the others are out of the way.
@editTime
class Break {
    m: Match = new Match(3);
    o: Man;

    constructor(id: i32, far: f32) {
        let m = this.m;
        m.scenes = true;
        m.lull = 0;
        m.begin();
        for (let i = 0; i < 22; i++) {
            m.men[i].x = i % 2 == 0 ? <f32>-20 : 20;
            m.men[i].z = kLong * 0.5;
        }
        this.o = m.men[id];
        this.o.x = 0;
        this.o.z = up(this.o.side, far);
        this.o.look = this.o.side == 0 ? Mathf.PI : 0;
        m.owner = this.o;
        m.last = this.o;
        m.held = 1;
        m.restart = Restart.none;
        m.ball.place(0, this.o.z);
    }

    // Man `id` stands `on` metres ahead of him and `x` beside him.
    put(id: i32, on: f32, x: f32): Break {
        let a = this.m.men[id];
        a.x = x;
        a.z = this.o.z + (this.o.side == 0 ? -on : on);
        return this;
    }

    after(): Chance {
        this.m.advance(kFrame);
        return this.m.chance;
    }
}

@editTime
function free(expect: Expect, x: f32, far: f32, side: i32, want: Chance): void {
    let b = new Break(9, 30);
    let m = b.m;
    m.lull = 99;
    m.stage = Stage.dead;
    m.restart = Restart.freeKick;
    m.dueSide = side;
    m.dueX = x;
    m.dueZ = up(side, far);
    m.taker = side * 11 + 7;
    m.owner = null;
    m.last = null;
    m.age = 0;
    for (let t: f32 = 0; t < 5 && m.chance == Chance.none && m.stage == Stage.dead; t += kFrame) {
        m.advance(kFrame);
    }
    expect.that(<i32>m.chance).is(<i32>want);
}

export class ChanceTests extends Tests {
    override run(): void {
        group("moments", () => {
            test("one man left to beat, or three", (expect) => {
                expect.that(<i32>new Break(9, 48).put(13, 4, 1).after()).is(<i32>Chance.attackOne);
                let three = new Break(9, 46).put(13, 4, 1).put(14, 7, -3).put(12, 9, 2);
                expect.that(<i32>three.after()).is(<i32>Chance.attackThree);
                expect.that(three.m.hero).is(9);
                expect.that(three.m.foes.length).is(3);
                expect.that(three.m.foes[0]).is(13);
                expect.that(three.m.foes[2]).is(12);
            });
            test("not with two, nor too far out, nor while it is quiet", (expect) => {
                expect.that(<i32>new Break(9, 48).put(13, 4, 1).put(14, 6, -2).after()).is(<i32>Chance.none);
                expect.that(<i32>new Break(9, 25).put(13, 4, 1).after()).is(<i32>Chance.none);
                let b = new Break(9, 48).put(13, 4, 1);
                b.m.lull = 5;
                expect.that(<i32>b.after()).is(<i32>Chance.none);
                b.m.lull = 0;
                b.m.scenes = false;
                expect.that(<i32>b.after()).is(<i32>Chance.none);
            });
            test("they come at your last man, alone or three of them", (expect) => {
                let one = new Break(20, 48).put(2, 4, 1);
                expect.that(<i32>one.after()).is(<i32>Chance.defendOne);
                expect.that(one.m.hero).is(2);
                expect.that(one.m.foes[0]).is(20);
                let three = new Break(20, 48).put(2, 4, 1).put(19, 0, 5).put(21, 0, -6);
                expect.that(<i32>three.after()).is(<i32>Chance.defendThree);
                expect.that(three.m.foes.length).is(3);
                expect.that(three.m.foes[0]).is(20);
            });
            test("a free kick within reach of the goal, and only yours", (expect) => {
                free(expect, 6, 48, 0, Chance.freeKick);
                free(expect, 0, 30, 0, Chance.none);
                free(expect, 6, 48, 1, Chance.none);
            });
            test("four for the wall, none of them sent off", (expect) => {
                let b = new Break(9, 30);
                let m = b.m;
                m.men[13].out = true;
                m.stage = Stage.dead;
                m.restart = Restart.freeKick;
                m.dueSide = 0;
                m.dueX = 2;
                m.dueZ = 24;
                m.taker = 7;
                m.last = null;
                m.lull = 99;
                m.age = 9;
                m.advance(kFrame);
                expect.that(<i32>m.chance).is(<i32>Chance.freeKick);
                expect.that(m.foes.length).is(4);
                expect.that(m.foes.indexOf(13)).is(-1);
            });
            test("nothing moves while it is played", (expect) => {
                let b = new Break(9, 48).put(13, 4, 1);
                b.after();
                let minute = b.m.minute;
                for (let i = 0; i < 60; i++) {
                    b.m.advance(kFrame);
                }
                expect.that(b.m.minute).is(minute);
                expect.that(b.m.owner === b.o ? 1 : 0).is(1);
            });
        });
        group("and after them", () => {
            test("a goal counts, and the others kick off", (expect) => {
                let b = new Break(9, 48).put(13, 4, 1);
                b.after();
                b.m.settle(Ending.goal, 9);
                expect.that(b.m.goals[0]).is(1);
                expect.that(b.m.scorer).is(9);
                expect.that(b.m.shots[0]).is(1);
                expect.that(<i32>b.m.stage).is(<i32>Stage.play);
                expect.that(b.m.owner!.side).is(1);
                expect.that(b.m.ball.pos.z).is(kLong * 0.5);
                b.m.settle(Ending.goal, 9); // once is enough
                expect.that(b.m.goals[0]).is(1);
            });
            test("they score at the other end", (expect) => {
                let b = new Break(20, 48).put(2, 4, 1);
                b.after();
                b.m.settle(Ending.goal, 20);
                expect.that(b.m.goals[1]).is(1);
                expect.that(b.m.owner!.side).is(0);
            });
            test("a save is the keeper's ball", (expect) => {
                let b = new Break(9, 48).put(13, 4, 1);
                b.after();
                b.m.settle(Ending.saved, 9);
                expect.that(b.m.owner!.id).is(11);
                expect.that(b.m.hands).is(true);
                expect.that(b.m.aimed[0]).is(1);
            });
            test("a miss is a goal kick", (expect) => {
                let b = new Break(9, 48).put(13, 4, 1);
                b.after();
                b.m.settle(Ending.wide, 9);
                expect.that(<i32>b.m.restart).is(<i32>Restart.goalKick);
                expect.that(b.m.dueSide).is(1);
                for (let i = 0; i < 300 && b.m.stage == Stage.dead; i++) {
                    b.m.advance(kFrame);
                }
                expect.that(<i32>b.m.stage).is(<i32>Stage.play);
                expect.that(b.m.owner!.id).is(11);
            });
            test("who took it off him has it", (expect) => {
                let b = new Break(20, 48).put(2, 4, 1);
                b.after();
                b.m.settle(Ending.lost, 2);
                expect.that(b.m.owner!.id).is(2);
                expect.that(b.m.shots[1]).is(0);
            });
        });
        group("whole matches", () => {
            for (let g = 1; g <= 8; g++) {
                test("match " + g.toString() + " with its scenes", (expect) => {
                    let m = new Match(g);
                    m.scenes = true;
                    m.begin();
                    let seen: StaticArray<i32> = [0, 0, 0, 0, 0, 0, 0, 0, 0];
                    let still: f32 = 0;
                    let long: f32 = 0;
                    for (let t: f32 = 0; t < 420 && m.stage != Stage.over; t += 1.0 / 30.0) {
                        if (m.chance != Chance.none) {
                            seen[<i32>m.chance]++;
                            let end = <Ending><i32>(m.random() * 3.99);
                            if (m.chance == Chance.freeKick && end == Ending.lost) {
                                end = Ending.wide;
                            }
                            let them = theirs(m.chance);
                            m.settle(end, end == Ending.lost ? (them ? m.hero : m.foes[0]) : them ? m.foes[0] : m.hero);
                        }
                        if ((m.stage == Stage.goal && m.age > 2) || m.stage == Stage.half) {
                            m.resume();
                        }
                        let was = m.ball.pos;
                        m.advance(1.0 / 30.0);
                        m.events = [];
                        still = m.ball.pos.distance(was) < 0.0005 ? <f32>(still + 1.0 / 30.0) : <f32>0;
                        long = Mathf.max(long, still);
                    }
                    console.log("GAME scenes " + g.toString() + ": free kicks " + seen[1].toString() + " attack " + seen[2].toString() + "/" + seen[3].toString()
                        + " defend " + seen[4].toString() + "/" + seen[5].toString() + " penalties " + seen[6].toString() + "/" + seen[8].toString() + " corners " + seen[7].toString() + " score " + m.goals[0].toString() + "-" + m.goals[1].toString() + " still " + long.toString());
                    expect.that(<i32>m.stage).is(<i32>Stage.over);
                    expect.that(long).lessThan(8);
                    expect.that(seen[2] + seen[3] + seen[4] + seen[5]).greaterThan(0);
                });
            }
        });
    }
}
