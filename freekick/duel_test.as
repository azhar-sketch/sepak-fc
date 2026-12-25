// Plays duels without a screen: the right answer in rhythm wins, a wrong one
// does not, and nobody jumps or sinks on the way.
import { Expect, Tests } from "rive/test";
import { Vector } from "rive/vector";
import { Bone } from "./body";
import { Cast } from "./cast";
import { Act, Duel, News } from "./duel";
import { kTap } from "./moves";
import { Ball, kShotDistance } from "./physics";

const kFrame: f32 = 1.0 / 60.0;

class Outcome {
    news: News = News.none;
    beaten: i32 = 0;
    jerk: f32 = 0;   // worst change of speed of a joint in a frame
    leap: f32 = 0;   // the most the ball moved in a frame
    low: f32 = 9;    // the lowest joint
    where: string = "";
}

// `sign` is the one to face, -1 for any; `right` answers well.
@editTime
function play(attack: bool, men: i32, sign: i32, right: bool, luck: f32): Outcome {
    let cast = new Cast(-2.6, kShotDistance);
    cast.open = true;
    cast.men = men;
    cast.reset(false);
    let duel = new Duel(cast);
    let ball = new Ball();
    let out = new Outcome();
    if (sign >= 0) {
        let from = attack ? duel.reads : duel.signs;
        for (let i = 0; i < from.length; i++) {
            from[i] = from[sign];
        }
    }
    duel.luck = luck;
    duel.start(attack, men);
    duel.begin();
    let bones: Array<i32> = [Bone.hips, Bone.chest, Bone.head];
    let last: Array<Vector> = [];
    let speed: Array<Vector> = [];
    let prior = duel.ball;
    let first = 2;
    for (let n = 0; n < 60 * 24; n++) {
        let dt = duel.advance(kFrame, ball);
        if (duel.act == Act.read && duel.left < duel.window - 0.4) {
            duel.pick(right ? duel.read.answer : (duel.read.answer + 4) % 8);
        } else if (duel.act == Act.move && right && duel.u > kTap - 0.02) {
            duel.beat();
        }
        for (let m = 0; m <= men; m++) {
            let a = m == 0 ? duel.me.a : duel.foes[m - 1].a;
            for (let b = 0; b < bones.length; b++) {
                let k = m * bones.length + b;
                let now = a.joint(bones[b]);
                out.low = Mathf.min(out.low, now.y);
                if (k >= last.length) {
                    last.push(now);
                    speed.push(Vector.xyz(0, 0, 0));
                    continue;
                }
                let v = (now - last[k]) * (1 / dt);
                let j = (v - speed[k]).length();
                if (first <= 0 && j > out.jerk) {
                    out.jerk = j;
                    out.where = "man " + m.toString() + " bone " + b.toString() + " act " + (<i32>duel.act).toString() + " u " + duel.u.toString() + " age " + duel.age.toString();
                }
                last[k] = now;
                speed[k] = v;
            }
        }
        out.leap = Mathf.max(out.leap, (duel.ball - prior).length());
        prior = duel.ball;
        first--;
        if (duel.news != News.none) {
            break;
        }
    }
    out.news = duel.news;
    out.beaten = duel.beaten;
    return out;
}

@editTime
function smoothly(expect: Expect, o: Outcome, name: string): void {
    console.log(name + ": jerk " + o.jerk.toString() + " (" + o.where + ") ball " + o.leap.toString() + " low " + o.low.toString());
    expect.that(o.jerk).lessThan(3.2);
    expect.that(o.leap).lessThan(0.75);
    expect.that(o.low).greaterThan(0.05);
}

@editTime
function pair(expect: Expect, attack: bool, sign: i32): void {
    let name = (attack ? "attack " : "defend ") + sign.toString();
    let good = play(attack, 1, sign, true, 0.999);
    expect.that(<i32>good.news == <i32>(attack ? News.shoot : News.won) ? 1 : 0).greaterThan(0);
    smoothly(expect, good, name + " right");
    let bad = play(attack, 1, sign, false, 0.999);
    expect.that(<i32>bad.news == <i32>(attack ? News.lost : News.beaten) ? 1 : 0).greaterThan(0);
    smoothly(expect, bad, name + " wrong");
}

@editTime
function all(expect: Expect, attack: bool): void {
    let o = play(attack, 3, -1, true, 0.999);
    expect.that(<i32>o.news == <i32>(attack ? News.shoot : News.won) ? 1 : 0).greaterThan(0);
    expect.that(o.beaten).greaterThan(2);
    smoothly(expect, o, attack ? "attack three" : "defend three");
}

export class DuelTests extends Tests {
    override run(): void {
        group("duels", () => {
            test("attack: diving in", (expect) => {
                pair(expect, true, 0);
            });
            test("attack: too tight", (expect) => {
                pair(expect, true, 1);
            });
            test("attack: leaning left", (expect) => {
                pair(expect, true, 2);
            });
            test("attack: leaning right", (expect) => {
                pair(expect, true, 3);
            });
            test("attack: backing off", (expect) => {
                pair(expect, true, 4);
            });
            test("attack: ball watching", (expect) => {
                pair(expect, true, 5);
            });
            test("attack: pulling your shirt", (expect) => {
                pair(expect, true, 6);
            });
            test("attack: flat footed", (expect) => {
                pair(expect, true, 7);
            });
            test("defend: heavy touch", (expect) => {
                pair(expect, false, 0);
            });
            test("defend: drops to the left", (expect) => {
                pair(expect, false, 1);
            });
            test("defend: drops to the right", (expect) => {
                pair(expect, false, 2);
            });
            test("defend: head up", (expect) => {
                pair(expect, false, 3);
            });
            test("defend: through your legs", (expect) => {
                pair(expect, false, 4);
            });
            test("defend: foot on the ball", (expect) => {
                pair(expect, false, 5);
            });
            test("defend: foot to foot", (expect) => {
                pair(expect, false, 6);
            });
            test("defend: shielding", (expect) => {
                pair(expect, false, 7);
            });
            test("attack: past all three", (expect) => {
                all(expect, true);
            });
            test("defend: stops all three", (expect) => {
                all(expect, false);
            });
        });
    }
}
