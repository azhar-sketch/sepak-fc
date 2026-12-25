// Every celebration must flow, and stay on top of the grass.
import { Expect, Tests } from "rive/test";
import { Vector } from "rive/vector";
import { Bone } from "./body";
import { Camera } from "./camera";
import { Cast, Mood } from "./cast";
import { Cine } from "./cine";
import { Ball, Shot, kShotDistance } from "./physics";

const kFrame: f32 = 1.0 / 60.0;

@editTime
function celebrate(expect: Expect, which: i32, right: bool): void {
    let cast = new Cast(-2.6, kShotDistance);
    let home = new Camera();
    home.look(Vector.xyz(-4.018, 3.4, 33.761), Vector.xyz(-3.9, 3.271, 32.768));
    let cine = new Cine();
    let ball = new Ball();
    ball.place(-2.6, kShotDistance);
    cast.chosen = which;
    cast.run(Shot.curve, right, 0.12, -0.993);
    while (cast.since < 0) {
        cast.advance(1.0 / 30.0, right, ball, 0);
    }
    ball.vel = Vector.xyz(2, 5, -22);
    cast.struck(ball);
    for (let i = 0; i < 55; i++) {
        cast.advance(kFrame, right, ball, 0);
    }
    cast.feel(Mood.goal);
    let k = cast.kicker;
    let bones: Array<i32> = [0, Bone.chest, Bone.head, Bone.foreL, Bone.foreR];
    let last: Array<Vector> = [];
    let speed: Array<Vector> = [];
    for (let i = 0; i < bones.length; i++) {
        last.push(k.joint(bones[i]));
        speed.push(Vector.xyz(0, 0, 0));
    }
    let eye = home.eye;
    let glide = Vector.xyz(0, 0, 0);
    let worst: f32 = 0;
    let at: f32 = 0;
    let bone = 0;
    let shake: f32 = 0;
    let low: f32 = 9;
    let first = true;
    while (cast.partyAge < cast.party.long) {
        let dt = kFrame * cast.pace;
        cast.advance(dt, right, ball, 0);
        cine.advance(dt, cast.partyAge, cast.party, Vector.xyz(k.x, k.lift, k.z), home);
        for (let i = 0; i < bones.length; i++) {
            let now = k.joint(bones[i]);
            let v = (now - last[i]) * (1 / dt);
            let j: f32 = first ? 0 : (v - speed[i]).length();
            if (j > worst) {
                worst = j;
                at = cast.partyAge;
                bone = bones[i];
            }
            last[i] = now;
            speed[i] = v;
            low = Mathf.min(low, now.y);
        }
        low = Mathf.min(low, Mathf.min(k.joint(Bone.footL).y, k.joint(Bone.footR).y));
        low = Mathf.min(low, Mathf.min(k.joint(Bone.shinL).y, k.joint(Bone.shinR).y));
        let move = (cine.camera.eye - eye) * (1 / dt);
        if (!first) {
            shake = Mathf.max(shake, (move - glide).length());
        }
        eye = cine.camera.eye;
        glide = move;
        first = false;
    }
    console.log("party " + cast.party.name + " jolt " + worst.toString() + " bone " + bone.toString() + " at " + at.toString()
        + " low " + low.toString() + " camera " + shake.toString());
    expect.that(worst).lessThan(2.2);
    expect.that(low).greaterThan(0);
    expect.that(shake).lessThan(0.6);
}

export class PartyTests extends Tests {
    override run(): void {
        group("every celebration flows", () => {
            test("celebration 1", (expect) => {
                celebrate(expect, 0, true);
            });
            test("celebration 2", (expect) => {
                celebrate(expect, 1, false);
            });
            test("celebration 3", (expect) => {
                celebrate(expect, 2, true);
            });
            test("celebration 4", (expect) => {
                celebrate(expect, 3, false);
            });
            test("celebration 5", (expect) => {
                celebrate(expect, 4, true);
            });
            test("celebration 6", (expect) => {
                celebrate(expect, 5, false);
            });
            test("celebration 7", (expect) => {
                celebrate(expect, 6, true);
            });
            test("celebration 8", (expect) => {
                celebrate(expect, 7, false);
            });
            test("celebration 9", (expect) => {
                celebrate(expect, 8, true);
            });
            test("celebration 10", (expect) => {
                celebrate(expect, 9, false);
            });
            test("celebration 11", (expect) => {
                celebrate(expect, 10, true);
            });
            test("celebration 12", (expect) => {
                celebrate(expect, 11, false);
            });
            test("celebration 13", (expect) => {
                celebrate(expect, 12, true);
            });
            test("celebration 14", (expect) => {
                celebrate(expect, 13, false);
            });
            test("celebration 15", (expect) => {
                celebrate(expect, 14, true);
            });
            test("celebration 16", (expect) => {
                celebrate(expect, 15, false);
            });
        });
    }
}
