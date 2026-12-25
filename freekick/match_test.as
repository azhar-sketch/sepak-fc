// The machine plays itself: matches must look like football.
import { Tests } from "rive/test";
import { Match, Stage, kLong, kMen, kWide } from "./match";

const kFrame: f32 = 1.0 / 60.0;
const kGames: i32 = 8;

@editTime
class Tale {
    goals: i32 = 0;
    shots: i32 = 0;
    aimed: i32 = 0;
    passes: i32 = 0;
    reached: i32 = 0;
    fouls: i32 = 0;
    corners: i32 = 0;
    kept: f32 = 0;
    lost: i32 = 0;       // frames with a man or the ball far off the pitch
    fast: f32 = 0;       // the fastest anyone moved, off the ball and on his feet
    offsides: i32 = 0;
    yellows: i32 = 0;
    reds: i32 = 0;
    still: f32 = 0;      // longest time the ball stood still in play
    over: bool = false;
}

@editTime
function whole(seed: u32): Tale {
    let m = new Match(seed);
    let t = new Tale();
    m.begin();
    let idle: f32 = 0;
    for (let i = 0; i < 60 * 420 && m.stage != Stage.over; i++) {
        m.advance(kFrame);
        m.events.length = 0;
        if ((m.stage == Stage.goal && m.age > 3) || m.stage == Stage.half) {
            m.resume();
        }
        for (let k = 0; k < kMen; k++) {
            let a = m.men[k];
            let ok = Mathf.abs(a.x) < kWide + 4 && a.z > -4 && a.z < kLong + 4;
            t.lost += ok ? 0 : 1;
            if (!a.busy && !a.out) {
                t.fast = Mathf.max(t.fast, a.speed);
            }
        }
        let p = m.ball.pos;
        t.lost += Mathf.abs(p.x) < 80 && Mathf.abs(p.z) < 160 && p.y < 40 ? 0 : 1;
        idle = m.stage == Stage.play && m.ball.vel.length() < 0.3 ? idle + kFrame : 0;
        t.still = Mathf.max(t.still, idle);
    }
    t.over = m.stage == Stage.over;
    t.goals = m.goals[0] + m.goals[1];
    t.shots = m.shots[0] + m.shots[1];
    t.aimed = m.aimed[0] + m.aimed[1];
    t.passes = m.passes[0] + m.passes[1];
    t.reached = m.reached[0] + m.reached[1];
    t.fouls = m.fouls[0] + m.fouls[1];
    t.corners = m.corners[0] + m.corners[1];
    t.offsides = m.offsides[0] + m.offsides[1];
    t.yellows = m.yellows[0] + m.yellows[1];
    t.reds = m.reds[0] + m.reds[1];
    t.kept = m.kept[0] / (m.kept[0] + m.kept[1]);
    console.log("GAME " + seed.toString() + " score " + m.goals[0].toString() + "-" + m.goals[1].toString() + " shots " + m.shots[0].toString() + "-" + m.shots[1].toString()
        + " on target " + t.aimed.toString() + " passes " + t.reached.toString() + "/" + t.passes.toString() + " fouls " + t.fouls.toString()
        + " corners " + t.corners.toString() + " offsides " + t.offsides.toString() + " cards " + t.yellows.toString() + "/" + t.reds.toString() + " ball " + t.kept.toString() + " still " + t.still.toString() + " fast " + t.fast.toString() + " lost " + t.lost.toString());
    return t;
}

export class MatchTests extends Tests {
    override run(): void {
        group("the machine against itself", () => {
            let all = new Tale();
            for (let g = 1; g <= kGames; g++) {
                test("plays match " + g.toString() + " to the end", (expect) => {
                    let t = whole(<u32>g);
                    expect.that(t.over).is(true);
                    expect.that(t.lost).is(0);
                    expect.that(t.fast).lessThan(9);
                    expect.that(t.still).lessThan(7);
                    all.goals += t.goals;
                    all.shots += t.shots;
                    all.passes += t.passes;
                    all.reached += t.reached;
                    all.fouls += t.fouls;
                    all.offsides += t.offsides;
                    all.yellows += t.yellows;
                    all.reds += t.reds;
                });
            }
            test("which look like football", (expect) => {
                console.log("GAMES goals " + all.goals.toString() + " shots " + all.shots.toString() + " passes " + all.reached.toString() + "/" + all.passes.toString()
                    + " fouls " + all.fouls.toString() + " offsides " + all.offsides.toString() + " cards " + all.yellows.toString() + "/" + all.reds.toString());
                expect.that(all.goals).greaterThan(kGames);
                expect.that(all.goals).lessThan(kGames * 6);
                expect.that(all.shots).greaterThan(kGames * 5);
                expect.that(<f32>all.reached / <f32>all.passes).greaterThan(0.6);
            });
        });
    }
}
