// Offside, the cards, and the three who judge them.
import { Tests } from "rive/test";
import { Crew, Sign } from "./officials";
import { Card, Man, Match, Restart, Stage, What, kLong, kWide } from "./match";

const kFrame: f32 = 1.0 / 60.0;

// Your number 6 has the ball at z = 40 and 9 waits at `z`; their last man but
// the keeper stands at z = 20.
@editTime
class Line {
    m: Match = new Match(5);
    o: Man;
    to: Man;

    constructor(z: f32) {
        let m = this.m;
        m.begin();
        for (let i = 0; i < 22; i++) {
            m.men[i].x = i % 2 == 0 ? <f32>-20 : 20;
            m.men[i].z = i < 11 ? <f32>60 : 45;
            m.men[i].free = 9;
        }
        m.men[11].x = 0;
        m.men[11].z = 1;
        m.men[12].x = -14;
        m.men[12].z = 20;
        this.o = m.men[6];
        this.o.x = 0;
        this.o.z = 40;
        this.o.look = Mathf.PI;
        this.to = m.men[9];
        this.to.x = 3;
        this.to.z = z;
        m.owner = this.o;
        m.last = this.o;
        m.restart = Restart.none;
        m.human = true;
        m.ball.place(0, 39.5);
        m.events = [];
    }

    run(seconds: f32): void {
        for (let t: f32 = 0; t < seconds; t += kFrame) {
            this.m.advance(kFrame);
        }
    }

    heard(what: What): bool {
        for (let i = 0; i < this.m.events.length; i++) {
            if (this.m.events[i].what == what) {
                return true;
            }
        }
        return false;
    }
}

// A match where man 14 has just been given a card for a foul on 9.
@editTime
function carded(want: Card, booked: bool): Match {
    for (let seed: u32 = 1; seed < 400; seed++) {
        let m = new Match(seed);
        m.begin();
        let o = m.men[6];
        let foe = m.men[14];
        o.x = 0;
        o.z = 44;
        o.look = Mathf.PI;
        foe.x = 0.3;
        foe.z = 45.4;
        foe.yellow = booked;
        m.owner = o;
        m.last = o;
        m.restart = Restart.none;
        m.ball.place(0, 43.5);
        m.events = [];
        m.goIn(foe, o, true, 0);
        if (m.stage == Stage.dead && m.card == want) {
            return m;
        }
    }
    return new Match(1);
}

export class RulesTests extends Tests {
    override run(): void {
        group("offside", () => {
            test("a man past the last defender is called when it reaches him", (expect) => {
                let l = new Line(17);
                expect.that(l.m.beyond(l.to)).greaterThan(0);
                l.m.passTo(l.o, l.to, false, 0);
                l.run(2.5);
                expect.that(l.m.offsides[0]).is(1);
                expect.that(l.heard(What.offside)).is(true);
                expect.that(l.m.restart == Restart.freeKick).is(true);
                expect.that(l.m.dueSide).is(1);
                expect.that(Mathf.abs(l.m.offLine - 20)).lessThan(1.5);
            });
            test("one level with him is not", (expect) => {
                let l = new Line(22);
                l.m.passTo(l.o, l.to, false, 0);
                l.run(2.5);
                expect.that(l.m.offsides[0]).is(0);
                expect.that(l.m.reached[0]).is(1);
            });
            test("nor is anyone from a throw-in", (expect) => {
                let l = new Line(17);
                l.o.x = kWide;
                l.o.z = 24;
                l.to.x = 14;
                l.m.hands = true;
                l.m.restart = Restart.throwIn;
                l.m.passTo(l.o, l.to, false, 0);
                l.run(2);
                expect.that(l.m.offsides[0]).is(0);
            });
            test("nor in his own half", (expect) => {
                let l = new Line(38);
                l.m.men[12].z = 50;
                l.o.z = 48;
                l.m.ball.place(0, 47.5);
                expect.that(l.m.beyond(l.to)).lessThan(0);
            });
        });
        group("the cards", () => {
            test("a yellow stays with him", (expect) => {
                let m = carded(Card.yellow, false);
                expect.that(m.card == Card.yellow).is(true);
                for (let i = 0; i < 60 * 6; i++) {
                    m.advance(kFrame);
                }
                expect.that(m.men[14].yellow).is(true);
                expect.that(m.men[14].out).is(false);
                expect.that(m.yellows[1]).is(1);
                expect.that(m.stage == Stage.play).is(true);
            });
            test("a second one sends him off, and ten play on", (expect) => {
                let m = carded(Card.second, true);
                expect.that(m.card == Card.second).is(true);
                let touched = false;
                for (let i = 0; i < 60 * 40; i++) {
                    m.advance(kFrame);
                    let o = m.owner;
                    touched = touched || (i > 300 && o != null && o.id == 14);
                    if (m.stage == Stage.goal && m.age > 1) {
                        m.resume();
                    }
                }
                expect.that(m.men[14].out).is(true);
                expect.that(m.men[14].gone).is(true);
                expect.that(m.reds[1]).is(1);
                expect.that(touched).is(false);
            });
        });
        group("the officials", () => {
            test("no card before the referee is there", (expect) => {
                let m = carded(Card.yellow, false);
                let c = new Crew();
                c.place(m);
                c.men[0].x = m.meetX > 0 ? -20 : 20;
                c.men[0].z = m.meetZ > 36 ? m.meetZ - 20 : m.meetZ + 20;
                let left: f32 = 99;
                for (let i = 0; i < 60 * 9 && m.yellows[1] == 0; i++) {
                    m.advance(kFrame);
                    c.advance(kFrame, m);
                    left = Mathf.abs(c.men[0].x - m.meetX) + Mathf.abs(c.men[0].z - m.meetZ);
                }
                expect.that(m.yellows[1]).is(1);
                expect.that(left).lessThan(2);
            });
            test("each assistant keeps level with the line", (expect) => {
                let m = new Match(11);
                let c = new Crew();
                m.begin();
                c.place(m);
                let far: f32 = 0;
                let n = 0;
                for (let i = 0; i < 60 * 40; i++) {
                    m.advance(kFrame);
                    c.advance(kFrame, m);
                    if (m.stage == Stage.goal && m.age > 1) {
                        m.resume();
                    }
                    if (m.stage == Stage.play && m.restart == Restart.none) {
                        far += Mathf.abs(c.men[1].z - (kLong - m.line(0)));
                        n++;
                    }
                    expect.that(Mathf.abs(c.men[1].x) > kWide + 0.5).is(true);
                }
                expect.that(far / <f32>n).lessThan(2.5);
            });
            test("the flag goes up for offside, and the whistle follows", (expect) => {
                let l = new Line(17);
                let c = new Crew();
                c.place(l.m);
                l.m.passTo(l.o, l.to, false, 0);
                let flag = false;
                let whistle = false;
                for (let i = 0; i < 60 * 3; i++) {
                    l.m.advance(kFrame);
                    c.advance(kFrame, l.m);
                    flag = flag || c.men[1].sign == Sign.up;
                    whistle = whistle || c.men[0].sign == Sign.whistle;
                }
                expect.that(flag).is(true);
                expect.that(whistle).is(true);
            });
            test("the referee holds the card up near the man", (expect) => {
                let m = carded(Card.yellow, false);
                let c = new Crew();
                c.place(m);
                let near: f32 = 99;
                for (let i = 0; i < 60 * 3.5; i++) {
                    m.advance(kFrame);
                    c.advance(kFrame, m);
                    if (c.men[0].sign == Sign.card) {
                        near = Mathf.min(near, m.men[14].gap(c.men[0].x, c.men[0].z));
                    }
                }
                expect.that(near).lessThan(2.5);
            });
        });
    }
}
