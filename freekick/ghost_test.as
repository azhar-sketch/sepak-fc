// The shapes the kicker leaves must come with the kick and go away after it.
import { Expect, Tests } from "rive/test";
import { Cast } from "./cast";
import { Ghosts } from "./ghost";
import { Ball, Shot, kShotDistance } from "./physics";

const kFrame: f32 = 1.0 / 60.0;

@editTime
function kickOnce(expect: Expect, style: i32, right: bool): void {
    let cast = new Cast(-2.6, kShotDistance);
    cast.style(style);
    let ghosts = new Ghosts();
    let ball = new Ball();
    ball.place(-2.6, kShotDistance);
    ghosts.clear(cast.kicker);
    cast.run(Shot.curve, right, 0.12, -0.993);
    let most = 0;
    while (cast.since < 0) {
        cast.advance(kFrame, right, ball, 0);
        ghosts.advance(kFrame, cast.kicker, cast.since, 0);
        most = ghosts.count > most ? ghosts.count : most;
    }
    expect.that(most).greaterThan(1);
    expect.that(most).lessThan(5);
    expect.that(ghosts.count).greaterThan(0);
    for (let i = 0; i < 60; i++) {
        cast.advance(kFrame, right, ball, 0);
        ghosts.advance(kFrame, cast.kicker, cast.since, 0);
    }
    expect.that(ghosts.count).lessThan(1);
}

export class GhostTests extends Tests {
    override run(): void {
        group("what the kicker leaves behind", () => {
            test("run-up 0", (expect) => {
                kickOnce(expect, 0, true);
            });
            test("run-up 1", (expect) => {
                kickOnce(expect, 1, false);
            });
            test("run-up 2", (expect) => {
                kickOnce(expect, 2, true);
            });
            test("run-up 3", (expect) => {
                kickOnce(expect, 3, false);
            });
            test("run-up 4", (expect) => {
                kickOnce(expect, 4, true);
            });
            test("run-up 5", (expect) => {
                kickOnce(expect, 5, false);
            });
            test("run-up 6", (expect) => {
                kickOnce(expect, 6, true);
            });
            test("run-up 7", (expect) => {
                kickOnce(expect, 7, false);
            });
        });
    }
}
