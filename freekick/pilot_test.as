// What a touch does to a match: the same finger, on and off the ball.
import { Expect, Tests } from "rive/test";
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Deed, Man, Match, Restart, Stage, kLong } from "./match";
import { Pilot } from "./pilot";

const kFrame: f32 = 1.0 / 60.0;

// A man of `side` has the ball at (x, z); everybody else is far from him.
@editTime
class Field {
    m: Match = new Match(3);
    p: Pilot;
    c: Camera = new Camera();
    o: Man;

    constructor(side: i32, n: i32, x: f32, z: f32) {
        let m = this.m;
        this.p = new Pilot(m);
        m.begin();
        for (let i = 0; i < 22; i++) {
            let a = m.men[i];
            a.x = i % 2 == 0 ? <f32>-20 : 20;
            a.z = i / 11 == 0 ? <f32>64 : 50;
        }
        m.men[11].x = 0;
        m.men[11].z = 1;
        // One stays back, so that nobody is offside.
        this.put(m.men[12], -21, 9);
        this.o = m.men[side * 11 + n];
        this.put(this.o, x, z);
        m.owner = this.o;
        m.last = this.o;
        m.restart = Restart.none;
        m.ball.place(x, z - 0.5);
        this.c.resize(390, 844);
        let eye = Vector.xyz(x * 0.8, 15.8, z + 18.6);
        this.c.view(eye, (Vector.xyz(x, 0.4, z - 3) - eye).normalized(), 0.43);
    }

    put(a: Man, x: f32, z: f32): void {
        a.x = x;
        a.z = z;
        a.toX = x;
        a.toZ = z;
        a.look = a.side == 0 ? Mathf.PI : 0;
    }

    on(a: Man): Vector {
        let v = this.c.project(Vector.xyz(a.x, 0.9, a.z));
        return Vector.xy(v.x, v.y);
    }

    tap(p: Vector): void {
        this.p.press(p);
        this.p.lift(p, this.c);
    }

    // From one point to another, `bow` points out to the right on the way.
    swipe(a: Vector, b: Vector, bow: f32): void {
        this.p.press(a);
        let d = b - a;
        let l = d.length();
        for (let i = 1; i <= 10; i++) {
            let t = <f32>i / 10;
            let off = bow * Mathf.sin(t * Mathf.PI);
            this.p.move(Vector.xy(a.x + d.x * t - d.y / l * off, a.y + d.y * t + d.x / l * off));
        }
        this.p.lift(b, this.c);
    }

    run(seconds: f32): void {
        for (let t: f32 = 0; t < seconds; t += kFrame) {
            this.p.advance(kFrame, this.c);
            this.m.advance(kFrame);
        }
    }
}

export class PilotTests extends Tests {
    override run(): void {
        group("a finger on the ball", () => {
            test("a tap on a team mate passes to him", (expect) => {
                let f = new Field(0, 6, 0, 40);
                let to = f.m.men[9];
                f.put(to, 2, 30);
                f.tap(f.on(to));
                expect.that(<i32>f.o.deed).is(<i32>Deed.pass);
                f.run(2.5);
                expect.that(f.m.reached[0]).is(1);
            });
            test("a tap on the grass sends him there", (expect) => {
                let f = new Field(0, 6, 0, 40);
                let v = f.c.project(Vector.xyz(2, 0, 34));
                f.tap(Vector.xy(v.x, v.y));
                let was = f.o.gap(2, 34);
                f.run(1);
                expect.that(f.o.gap(2, 34)).lessThan(was - 2.5);
            });
            test("holding leads him along", (expect) => {
                let f = new Field(0, 6, 0, 40);
                let v = f.c.project(Vector.xyz(-2, 0, 30));
                f.p.press(Vector.xy(v.x, v.y));
                f.run(1.2);
                expect.that(f.p.leading).is(true);
                expect.that(f.o.z).lessThan(37.5);
                expect.that(f.o.x).lessThan(-0.2);
            });
            test("a tap on himself is a trick when a man is close", (expect) => {
                let f = new Field(0, 6, 0, 40);
                f.put(f.m.men[15], 0, 37.8);
                f.tap(f.on(f.o));
                expect.that(<i32>f.o.deed).is(<i32>Deed.skill);
            });
            test("and a sprint when nobody is", (expect) => {
                let f = new Field(0, 6, 0, 40);
                f.tap(f.on(f.o));
                expect.that(f.o.burst).greaterThan(1);
            });
            test("a swipe at goal shoots", (expect) => {
                let f = new Field(0, 9, 2, 16);
                f.swipe(Vector.xy(195, 600), Vector.xy(185, 420), 0);
                expect.that(<i32>f.o.deed).is(<i32>Deed.shoot);
                f.run(1.5);
                expect.that(f.m.shots[0]).is(1);
            });
            test("a bowed one bends the way it was drawn", (expect) => {
                for (let s: f32 = -1; s < 2; s += 2) {
                    let f = new Field(0, 9, 0, 20);
                    f.swipe(Vector.xy(195, 600), Vector.xy(195, 420), s * 30);
                    f.run(0.45);
                    // Out to the side of the bow, and back again.
                    expect.that(f.m.ball.vel.x * s).greaterThan(1);
                    expect.that(f.m.ball.spin.y * s).greaterThan(50);
                }
            });
            test("a swipe elsewhere plays a man in", (expect) => {
                let f = new Field(0, 6, 0, 46);
                let to = f.m.men[9];
                f.put(to, 3, 36);
                f.swipe(Vector.xy(195, 600), Vector.xy(225, 480), 0);
                expect.that(<i32>f.o.deed == <i32>Deed.pass || <i32>f.o.deed == <i32>Deed.loft).is(true);
                expect.that(f.o.aimZ).lessThan(32);
            });
            test("a touch while the pass is on its way waits for him", (expect) => {
                let f = new Field(0, 6, 0, 40);
                let to = f.m.men[9];
                let then = f.m.men[8];
                f.put(to, 1, 30);
                f.put(then, -5, 27);
                f.tap(f.on(to));
                f.run(0.4);
                f.tap(f.on(then));
                expect.that(f.m.passes[0]).is(1);
                f.run(2.6);
                expect.that(f.m.passes[0]).greaterThan(1);
            });
        });
        group("a finger without it", () => {
            test("a tap on the man on the ball sends one to tackle", (expect) => {
                let f = new Field(1, 6, 0, 40);
                f.put(f.m.men[2], 0, 42.4);
                f.tap(f.on(f.o));
                expect.that(f.m.hunt).is(1);
                expect.that(f.m.helper).is(2);
                this.met(expect, f, Deed.tackle);
            });
            test("a swipe at him slides", (expect) => {
                let f = new Field(1, 6, 0, 40);
                f.put(f.m.men[2], 0, 45);
                let p = f.on(f.o);
                f.swipe(p + Vector.xy(0, 90), p, 0);
                expect.that(f.m.hunt).is(2);
                this.met(expect, f, Deed.slide);
            });
            test("a tap on the grass moves the nearest man", (expect) => {
                let f = new Field(1, 6, 0, 40);
                f.put(f.m.men[3], 4, 50);
                let v = f.c.project(Vector.xyz(3, 0, 45));
                f.tap(Vector.xy(v.x, v.y));
                expect.that(f.m.hunt).is(0);
                expect.that(f.m.helper).is(3);
            });
        });
        group("left alone", () => {
            test("the team plays by itself after a while", (expect) => {
                let f = new Field(0, 6, 0, 40);
                f.tap(f.on(f.o));
                f.run(1);
                expect.that(f.m.human).is(true);
                f.run(9);
                expect.that(f.m.human).is(false);
                expect.that(<i32>f.m.stage).lessThan(<i32>Stage.half);
                expect.that(f.m.ball.pos.z).lessThan(kLong + 4);
            });
        });
    }

    // Somebody of yours goes in that way before long.
    private met(expect: Expect, f: Field, deed: Deed): void {
        let seen = false;
        for (let i = 0; i < 40 && !seen; i++) {
            f.run(0.05);
            for (let k = 0; k < 11; k++) {
                seen = seen || <i32>f.m.men[k].deed == <i32>deed;
            }
        }
        expect.that(seen).is(true);
    }
}
