// What a duel is made of: eight tricks, eight ways to defend, and the signs
// that tell which one is right. Slices go clockwise from the top.
import { Flow, ease } from "./clip";
import { clampf } from "./physics";
import { P, Pose } from "./pose";

export enum Skill { nutmeg = 0, stepRight = 1, cruyff = 2, roulette = 3, burst = 4, rainbow = 5, stepLeft = 6, elastico = 7, shot = 8 }
export enum Tackle { block = 0, poke = 1, right = 2, stand = 3, jockey = 4, slide = 5, left = 6, shoulder = 7 }

export const kSkillNames: Array<string> = ["Nutmeg", "Step right", "Cruyff", "Roulette", "Burst", "Rainbow", "Step left", "Elastico"];
export const kTackleNames: Array<string> = ["Block", "Poke", "Close right", "Stand tackle", "Jockey", "Slide", "Close left", "Shoulder"];

export const kTap: f32 = 0.36;    // when to tap, as a part of the trick
export const kBreak: f32 = 0.46;  // when it is decided and he goes
export const kGap: f32 = 2.4;     // metres between two men who size each other up

// A sign to read. `best` is how well each of the eight answers fits it.
export class Read {
    name: string;
    cue: string;
    best: Array<f32>;
    pose: Pose;
    skill: Skill = Skill.burst; // what an attacker will try
    dir: f32 = 1;               // and to which side of the screen
    lead: f32 = 0.5;            // how far the ball is ahead of him
    weave: f32 = 0;             // how far it goes from foot to foot

    constructor(name: string, cue: string, best: Array<f32>, pose: Pose) {
        this.name = name;
        this.cue = cue;
        this.best = best;
        this.pose = pose;
    }

    leads(skill: Skill, dir: f32, lead: f32 = 0.5, weave: f32 = 0): Read {
        this.skill = skill;
        this.dir = dir;
        this.lead = lead;
        this.weave = weave;
        return this;
    }

    get answer(): i32 {
        let top = 0;
        for (let i = 1; i < 8; i++) {
            top = this.best[i] > this.best[top] ? i : top;
        }
        return top;
    }
}

function low(pitch: f32, roll: f32 = 0): Pose {
    return new Pose().hips(0, pitch).set(P.roll, roll).chest(0.14, 0, roll * 0.6).head(-0.22);
}

// How a defender stands. He faces the camera: his left is right on the screen.
export function stances(): Array<Read> {
    let lean = low(0.18, 0.44).armL(0.10, 1.05, 0.60).armR(0.35, 0.40, 1.0).legL(0.55, 0.50, 1.0).legR(0.18, 0.42, 0.22);
    let other = new Pose();
    other.copy(lean);
    other.mirror();
    return [
        new Read("Diving in", "He is lunging at the ball", [0, 0, 0.8, 0.7, 0, 1, 0, 0.35],
            low(0.42).armL(-0.55, 0.55, 0.8).armR(1.05, 0.45, 0.7).legL(1.05, 0.10, 0.75, 0.1).legR(-0.62, 0.14, 0.45, -0.5)),
        new Read("Too tight", "He is close, with his legs open", [1, 0, 0.7, 0.75, 0, 0, 0, 0.55],
            low(0.16).armL(0.20, 1.05, 0.55).armR(0.20, 1.05, 0.55).legL(0.40, 0.62, 0.62).legR(0.40, 0.62, 0.62)),
        new Read("Leaning left", "His weight is on the left", [0, 1, 0.2, 0.2, 0.6, 0, 0, 0.1], other),
        new Read("Leaning right", "His weight is on the right", [0, 0, 0.2, 0.2, 0.6, 0, 1, 0.75], lean),
        new Read("Backing off", "He gives you room to run", [0, 0.2, 0, 0.2, 1, 0.5, 0.2, 0.6],
            low(-0.16).armL(0.75, 0.70, 0.55).armR(0.75, 0.70, 0.55).legL(0.62, 0.20, 0.62, 0.1).legR(-0.10, 0.20, 0.55)),
        new Read("Ball watching", "He is frozen, eyes on the ball", [0.2, 0.7, 1, 0.3, 0.3, 0.2, 0.7, 0.9],
            new Pose().hips(0, 0.06).chest(0.20).head(0.46).armL(0.10, 0.16, 0.30).armR(0.10, 0.16, 0.30).legL(0.12, 0.10, 0.20).legR(0.08, 0.10, 0.18)),
        new Read("Pulling your shirt", "His hand is on you", [0.2, 0.2, 0.3, 1, 0.6, 0.1, 0.2, 0.2],
            low(0.34).armL(0.20, 0.75, 0.9).armR(1.42, 0.10, 0.12).legL(0.25, 0.24, 0.60).legR(0.72, 0.16, 0.80)),
        new Read("Flat footed", "He is square, on his heels", [0.6, 0.6, 0.5, 0.3, 0.4, 0.2, 0.6, 1],
            new Pose().hips(0, -0.10).chest(0.02).head(-0.04).armL(0.05, 0.85, 0.50).armR(0.05, 0.85, 0.50).legL(0.22, 0.34, 0.22, 0.12).legR(0.22, 0.34, 0.22, 0.12)),
    ];
}

// What an attacker gives away. He too faces the camera.
export function intents(): Array<Read> {
    let drop = low(0.20, 0.50).armL(0.05, 1.10, 0.55).armR(0.30, 0.45, 1.0).legL(0.60, 0.46, 0.95).legR(0.10, 0.36, 0.30);
    let other = new Pose();
    other.copy(drop);
    other.mirror();
    return [
        new Read("Heavy touch", "The ball is far from his feet", [0, 0.8, 0, 0.85, 0.2, 1, 0, 0.3],
            low(0.36).armL(-0.70, 0.40, 1.1).armR(0.80, 0.35, 1.1).legL(0.90, 0.06, 0.95).legR(-0.60, 0.06, 0.70, -0.4)).leads(Skill.burst, 1, 1.35),
        new Read("Drops to the left", "A feint left. Where will he go?", [0, 0, 1, 0.2, 0.5, 0, 0, 0.5], other).leads(Skill.stepRight, 1),
        new Read("Drops to the right", "A feint right. Where will he go?", [0, 0, 0, 0.2, 0.5, 0, 1, 0.5], drop).leads(Skill.stepLeft, -1),
        new Read("Head up", "His leg is back, he will shoot", [1, 0, 0, 0.2, 0, 0.55, 0, 0],
            new Pose().hips(0, -0.06, -0.40).set(P.roll, 0.16).chest(-0.06, -0.24).head(-0.10, 0.30)
                .armL(0.45, 1.25, 0.40).armR(-0.55, 0.60, 0.7).legL(0.30, 0.05, 0.42).legR(-0.95, 0.10, 1.35, -0.7)).leads(Skill.shot, 1, 0.42),
        new Read("Through your legs", "He eyes the gap between your feet", [0, 0.7, 0, 0.4, 1, 0, 0, 0.2],
            low(0.30).head(0.34).armL(0.15, 0.60, 0.8).armR(0.15, 0.60, 0.8).legL(0.42, 0.30, 0.78).legR(0.42, 0.30, 0.78)).leads(Skill.nutmeg, 1, 0.30),
        new Read("Foot on the ball", "His sole is on it, about to spin", [0, 0.5, 0, 1, 0.6, 0.1, 0, 0.7],
            low(0.06).set(P.yaw, 0.35).armL(0.10, 0.90, 0.60).armR(-0.10, 0.90, 0.60).legL(0.08, 0.14, 0.32).legR(0.98, 0.04, 0.98, 0.30)).leads(Skill.roulette, -1, 0.40),
        new Read("Foot to foot", "The ball hops between his feet", [0, 1, 0.1, 0.6, 0.4, 0.1, 0.1, 0.2],
            low(0.22).armL(0.10, 0.80, 0.70).armR(0.10, 0.80, 0.70).legL(0.40, 0.28, 0.66).legR(0.40, 0.28, 0.66)).leads(Skill.elastico, -1, 0.42, 0.26),
        new Read("Shielding", "He turns his body over the ball", [0, 0.45, 0, 0.4, 0.3, 0, 0, 1],
            low(0.24, 0.10).set(P.yaw, 1.15).head(-0.05, -0.8).armL(0.35, 0.50, 1.1).armR(0.10, 1.30, 0.35).legL(0.50, 0.24, 0.85).legR(0.10, 0.30, 0.55)).leads(Skill.cruyff, 1, 0.20),
    ];
}

function ready(): Pose { // low, on his toes, one foot ahead
    return new Pose().hips(0, 0.20, -0.06).chest(0.14, 0.12).head(-0.08, -0.04)
        .armL(-0.22, 0.42, 0.80, -0.10).armR(0.28, 0.36, 0.95, -0.15).legL(0.44, 0.12, 0.66).legR(0.00, 0.12, 0.55);
}

// The first long strides after the trick, low and leaning in. An arm always
// goes with the opposite leg.
function away(): Pose {
    return new Pose().hips(0, 0.40, -0.16).chest(0.18, 0.40, 0.06).head(-0.24, -0.20)
        .armL(-0.90, 0.32, 1.35, -0.1).armR(1.00, 0.16, 1.45, -0.3).legL(1.05, 0.04, 1.15).legR(-0.66, 0.06, 0.35, -0.5);
}

function striding(): Pose { // the one after that
    return new Pose().hips(0, 0.30, 0.14).chest(0.16, -0.32, -0.04).head(-0.16, 0.14)
        .armL(0.80, 0.18, 1.35, -0.3).armR(-0.75, 0.30, 1.20, -0.1).legL(-0.52, 0.06, 0.40, -0.4).legR(0.88, 0.04, 1.00);
}

// The push off the left leg, out to the right: hips first, shoulders after.
function burstRight(low: f32): Pose {
    return new Pose().hips(0, 0.30 + low, -0.42).set(P.roll, -0.28).chest(0.20, 0.10, -0.36).head(-0.16, -0.34).set(P.headRoll, 0.22)
        .armL(0.95, 0.22, 1.20, -0.35).armR(-0.80, 0.62, 0.95).legL(-0.42, 0.06, 0.24, -0.50).legR(0.80, 0.34, 0.95);
}

// The body in each trick, over its time from 0 to 1. All leave to his right.
// A trick is sold from the waist up: head and shoulders go the wrong way, far
// and early, while the hips stay by the ball and the foot stays low.
export function skillFlows(): Array<Flow> {
    let step = new Flow().key(0, ready())
        // A little the other way first, the foot comes up and in.
        .key(0.09, new Pose().hips(0, 0.18, 0.12).set(P.roll, -0.12).chest(0.12, -0.16, -0.14).head(0.16, 0.0)
            .armL(0.35, 0.40, 1.00, -0.2).armR(-0.25, 0.42, 0.75).legL(0.62, -0.10, 0.80).legR(0.06, 0.12, 0.66))
        // Round the front of the ball, low, the leg almost straight.
        .key(0.21, new Pose().hips(0, 0.22, 0.02).set(P.roll, 0.20).chest(0.16, 0.30, 0.26).head(0.02, 0.34).set(P.headRoll, -0.16)
            .armL(-0.30, 0.85, 0.60).armR(0.70, 0.30, 1.05, -0.35).legL(0.92, 0.20, 0.30, 0.1).legR(0.36, 0.14, 1.02))
        // Down on it: the left shoulder drops, the right one swings over.
        .key(0.36, new Pose().hips(0, 0.32, 0.16).set(P.roll, 0.42).chest(0.24, 0.42, 0.46).head(-0.10, 0.36).set(P.headRoll, -0.38)
            .armL(-0.62, 0.72, 0.85).armR(0.95, 0.52, 0.85, -0.3).legL(0.58, 0.60, 1.18).legR(0.02, 0.42, 0.34))
        .key(0.55, burstRight(0.06))
        .key(0.70, away()).key(0.86, striding()).key(1, ready());
    step.finish();
    return [
        // Nutmeg: a shrug to the left opens the legs, then a poke with the right.
        done(new Flow().key(0, ready())
            .key(0.14, new Pose().hips(0, 0.22, 0.08).set(P.roll, 0.28).chest(0.16, 0.34, 0.34).head(-0.04, 0.34).set(P.headRoll, -0.26)
                .armL(-0.45, 0.80, 0.70).armR(0.75, 0.42, 0.95, -0.3).legL(0.46, 0.44, 0.92).legR(0.00, 0.26, 0.42))
            .key(0.30, new Pose().hips(0, 0.24, -0.26).set(P.roll, 0.10).chest(0.20, 0.36, 0.05).head(0.34, 0.0)
                .armL(-0.55, 0.62, 0.80).armR(0.62, 0.40, 0.95, -0.2).legL(0.34, 0.14, 0.78).legR(-0.66, 0.10, 1.10, -0.3))
            .key(0.48, new Pose().hips(0, 0.10, 0.30).set(P.roll, 0.14).chest(0.22, -0.44, 0.08).head(0.24, 0.10)
                .armL(0.80, 0.42, 0.90, -0.3).armR(-0.72, 0.66, 0.65).legL(0.04, 0.10, 0.52).legR(0.80, 0.04, 0.16, 0.2))
            .key(0.61, burstRight(0))
            .key(0.76, away()).key(0.90, striding()).key(1, ready())),
        step,
        // Cruyff: the whole body says shot, and then the foot closes over the ball.
        done(new Flow().key(0, ready())
            .key(0.21, new Pose().hips(0, -0.06, -0.46).set(P.roll, 0.26).chest(-0.08, 0.52, 0.06).head(0.22, -0.02)
                .armL(-0.35, 1.35, 0.40).armR(0.55, 0.60, 0.90, -0.2).legL(0.36, 0.08, 0.50).legR(-1.05, 0.12, 1.55, -0.6))
            .key(0.34, new Pose().hips(0, 0.22, 0.20).set(P.roll, 0.24).chest(0.26, -0.20, 0.10).head(0.40, 0.0)
                .armL(0.62, 0.95, 0.65, -0.2).armR(-0.55, 0.72, 0.70).legL(0.26, 0.12, 0.86).legR(0.76, -0.14, 0.52, 0.3))
            .key(0.45, new Pose().hips(0, 0.36, 0.44).set(P.roll, 0.30).chest(0.30, 0.24, 0.24).head(0.30, -0.36)
                .armL(-0.30, 0.95, 0.75).armR(0.62, 0.55, 1.05, -0.3).legL(0.38, 0.22, 1.12).legR(0.50, -0.30, 0.80, 0.35))
            .key(0.60, burstRight(0.10))
            .key(0.75, away()).key(0.90, striding()).key(1, ready())),
        // Roulette: the head goes round first, then the shoulders; the arms are
        // wide to start the turn, close to the body in it, and wide to stop it.
        done(new Flow().key(0, ready())
            .key(0.16, new Pose().hips(0, 0.12, 0.10).set(P.roll, 0.08).chest(0.16, 0.36, 0.04).head(0.24, 0.0)
                .armL(-0.40, 1.00, 0.55).armR(0.75, 0.80, 0.60, -0.2).legL(0.14, 0.10, 0.62).legR(0.94, 0.02, 0.90, 0.30))
            .key(0.32, new Pose().hips(0, 0.24, -0.10).set(P.roll, -0.16).chest(0.20, -0.42, -0.10).head(0.0, -0.62)
                .armL(0.62, 0.50, 1.10, -0.4).armR(-0.55, 0.70, 0.90).legL(0.42, 0.16, 0.95).legR(0.10, 0.16, 0.90))
            .key(0.48, new Pose().hips(0, 0.26, 0.0).set(P.roll, -0.20).chest(0.18, -0.34, -0.14).head(0.02, -0.66)
                .armL(0.50, 0.34, 1.35, -0.5).armR(-0.20, 0.42, 1.25).legL(0.86, 0.10, 0.90, 0.2).legR(0.02, 0.14, 0.82))
            .key(0.66, new Pose().hips(0, 0.28, 0.0).set(P.roll, -0.24).chest(0.18, 0.16, -0.16).head(-0.06, -0.30)
                .armL(-0.20, 0.85, 0.70).armR(0.30, 0.90, 0.65).legL(0.0, 0.24, 0.66).legR(0.66, 0.16, 0.96))
            .key(0.82, away()).key(0.93, striding()).key(1, ready())),
        // Burst: he slows and stands up, shoulders loose, then coils and is gone.
        done(new Flow().key(0, ready())
            .key(0.16, new Pose().hips(0, -0.08, 0.10).set(P.roll, -0.10).chest(0.0, -0.24, -0.16).head(-0.02, 0.10).set(P.headRoll, 0.12)
                .armL(0.28, 0.48, 0.55).armR(-0.22, 0.56, 0.45).legL(0.12, 0.14, 0.62).legR(0.62, 0.10, 0.34, 0.3))
            .key(0.29, new Pose().hips(0, 0.06, -0.06).set(P.roll, 0.20).chest(0.10, 0.28, 0.28).head(0.06, 0.24).set(P.headRoll, -0.20)
                .armL(-0.30, 0.62, 0.60).armR(0.42, 0.42, 0.80, -0.2).legL(0.40, 0.32, 0.72).legR(0.24, 0.20, 0.50))
            .key(0.44, new Pose().hips(0, 0.52, 0.20).set(P.roll, -0.06).chest(0.30, -0.34, 0.0).head(-0.36, 0.10)
                .armL(0.85, 0.24, 1.30, -0.2).armR(-0.95, 0.40, 1.10).legL(0.50, 0.12, 1.25).legR(0.95, 0.12, 1.35))
            .key(0.58, new Pose().hips(0, 0.62, -0.20).set(P.roll, -0.14).chest(0.20, 0.46, -0.04).head(-0.42, -0.20)
                .armL(-1.05, 0.34, 1.20).armR(1.20, 0.14, 1.50, -0.3).legL(1.22, 0.02, 1.30).legR(-0.78, 0.05, 0.14, -0.6))
            .key(0.70, new Pose().hips(0, 0.52, 0.18).chest(0.18, -0.44).head(-0.34, 0.20)
                .armL(1.10, 0.14, 1.45, -0.3).armR(-1.00, 0.34, 1.20).legL(-0.72, 0.05, 0.18, -0.6).legR(1.15, 0.02, 1.25))
            .key(0.84, away()).key(1, ready())),
        // Rainbow: bent over the ball, a kick of the heel, both arms thrown up.
        done(new Flow().key(0, ready())
            .key(0.16, new Pose().hips(0, 0.26, -0.08).set(P.roll, 0.08).chest(0.26, 0.26, 0.08).head(0.42, 0.0)
                .armL(-0.35, 0.60, 0.80).armR(0.50, 0.45, 0.90, -0.2).legL(0.62, 0.02, 0.62).legR(0.04, 0.02, 0.60))
            .key(0.32, new Pose().hips(0, 0.44, 0.06).chest(0.34, -0.10).head(0.30, -0.22)
                .armL(-0.70, 0.70, 0.45).armR(-0.75, 0.75, 0.45).legL(0.62, 0.04, 1.02).legR(0.10, 0.04, 1.05))
            .key(0.46, new Pose().hips(0.05, 0.40, -0.10).set(P.roll, 0.12).chest(0.12, 0.20, 0.08).head(-0.02, -0.20)
                .armL(0.70, 1.15, 0.50).armR(0.35, 1.30, 0.45).legL(0.36, 0.06, 0.44).legR(-0.82, 0.08, 1.95, -0.5))
            .key(0.60, new Pose().hips(0.02, -0.02, 0.08).set(P.roll, -0.10).chest(-0.16, -0.16, -0.08).head(-0.50, 0.0)
                .armL(0.45, 1.30, 0.45).armR(-0.20, 1.15, 0.55).legL(0.10, 0.10, 0.50).legR(0.42, 0.10, 0.86))
            .key(0.76, away()).key(0.90, striding()).key(1, ready())),
        step,
        // Elastico with the left foot: the outside takes the ball away with the
        // whole body behind it, the inside snaps it back under him.
        done(new Flow().key(0, ready())
            .key(0.10, new Pose().hips(0, 0.18, 0.08).set(P.roll, -0.10).chest(0.12, -0.18, -0.12).head(0.20, 0.0)
                .armL(0.32, 0.42, 0.95, -0.2).armR(-0.25, 0.46, 0.75).legL(0.52, 0.0, 0.86, -0.2).legR(0.10, 0.12, 0.66))
            .key(0.25, new Pose().hips(0.02, 0.22, 0.12).set(P.roll, 0.20).chest(0.18, 0.32, 0.42).head(0.14, 0.34).set(P.headRoll, -0.28)
                .armL(-0.40, 0.95, 0.60).armR(0.72, 0.62, 0.80, -0.3).legL(0.90, 0.40, 1.12, -0.30).legR(0.28, 0.12, 0.55))
            .key(0.38, new Pose().hips(0.02, 0.26, 0.20).set(P.roll, 0.26).chest(0.22, 0.38, 0.54).head(0.06, 0.38).set(P.headRoll, -0.36)
                .armL(-0.55, 0.85, 0.75).armR(0.85, 0.70, 0.75, -0.3).legL(0.92, 0.64, 1.18, -0.20).legR(0.28, 0.14, 0.60))
            .key(0.49, new Pose().hips(0, 0.28, -0.26).set(P.roll, -0.14).chest(0.20, 0.14, 0.12).head(0.02, -0.20)
                .armL(0.25, 0.75, 0.95, -0.2).armR(0.10, 0.85, 0.75).legL(0.84, -0.08, 0.96, 0.20).legR(0.28, 0.18, 0.62))
            .key(0.60, burstRight(0.04))
            .key(0.75, away()).key(0.90, striding()).key(1, ready())),
        // A shot, as long as someone stands in its way.
        done(new Flow().key(0, new Pose().hips(0, -0.06, -0.40).set(P.roll, 0.16).chest(-0.06, 0.30).head(-0.10, 0.10).armL(-0.20, 1.25, 0.40).armR(0.40, 0.60, 0.8).legL(0.30, 0.05, 0.42).legR(-0.95, 0.10, 1.35, -0.7))
            .key(0.30, new Pose().hips(0, -0.08, -0.55).set(P.roll, 0.24).chest(-0.10, 0.55).head(0.30, 0.0).armL(-0.45, 1.40, 0.35).armR(0.60, 0.62, 0.8).legL(0.36, 0.05, 0.40).legR(-1.20, 0.10, 1.70, -0.8))
            .key(0.46, new Pose().hips(0, 0.06, -0.10).set(P.roll, 0.24).chest(0.22, 0.04).head(0.36).armL(0.20, 1.20, 0.5).armR(-0.15, 0.85, 0.5).legL(0.06, 0.05, 0.34).legR(0.52, 0.06, 0.24, -0.5))
            .key(0.64, new Pose().hips(0, 0.04, 0.40).set(P.roll, 0.12).chest(0.26, -0.40).head(0.05).armL(0.85, 0.55, 0.8, -0.3).armR(-0.70, 0.85, 0.5).legL(-0.16, 0.05, 0.18, -0.3).legR(1.25, -0.05, 0.22, -0.3))
            .key(1, ready())),
    ];
}

function flipped(p: Pose): Pose {
    p.mirror();
    return p;
}

function done(f: Flow): Flow {
    f.finish();
    return f;
}

// The same moves for the other foot.
export function mirrored(of: Array<Flow>): Array<Flow> {
    let out: Array<Flow> = [];
    for (let i = 0; i < of.length; i++) {
        out.push(of[i].mirror());
    }
    return out;
}

// How a defender goes in, in seconds; the touch comes at about 0.2.
export function tackleFlows(): Array<Flow> {
    let g = low(0.26).armL(0.30, 0.62, 0.85).armR(0.18, 0.62, 0.90).legL(0.58, 0.26, 0.84).legR(0.30, 0.26, 0.72);
    let side = low(0.24, -0.34).armL(0.30, 0.55, 0.9).armR(0.10, 1.15, 0.5).legL(0.10, 0.62, 0.20, 0).legR(0.70, 0.52, 1.05);
    return [
        done(new Flow().key(0, g)
            .key(0.18, new Pose().hips(0, -0.04).chest(-0.04).head(0.10, 0.4).armL(-0.45, 0.22, 0.7).armR(-0.45, 0.22, 0.7).legL(0.50, 0.44, 0.72).legR(0.50, 0.44, 0.72))
            .key(0.75, new Pose().hips(0, -0.02).chest(-0.04).head(0.12, 0.4).armL(-0.45, 0.22, 0.7).armR(-0.45, 0.22, 0.7).legL(0.46, 0.44, 0.66).legR(0.46, 0.44, 0.66)).key(1.2, g)),
        done(new Flow().key(0, g)
            .key(0.18, low(0.40, 0.14).set(P.yaw, 0.25).set(P.chestYaw, -0.40).armL(0.60, 0.70, 0.7).armR(-0.65, 0.95, 0.5).legL(0.36, 0.14, 0.92).legR(1.18, 0.02, 0.16, -0.35))
            .key(0.36, low(0.36, 0.10).set(P.yaw, 0.18).set(P.chestYaw, -0.28).armL(0.45, 0.70, 0.7).armR(-0.45, 0.90, 0.5).legL(0.36, 0.14, 0.86).legR(0.98, -0.10, 0.22, -0.2)).key(0.75, g)),
        done(new Flow().key(0, g).key(0.20, side).key(0.55, side).key(0.95, g)),
        done(new Flow().key(0, g)
            .key(0.18, low(0.22, 0.30).set(P.yaw, 0.30).armL(0.10, 1.00, 0.5).armR(0.25, 0.60, 0.8).legL(0.42, 0.24, 1.02).legR(0.86, 0.34, 0.30, 0.35))
            .key(0.45, low(0.24, 0.24).set(P.yaw, 0.36).armL(0.10, 0.95, 0.5).armR(0.25, 0.60, 0.8).legL(0.46, 0.24, 1.02).legR(0.86, 0.30, 0.36, 0.35)).key(0.90, g)),
        done(new Flow().key(0, g)
            .key(0.14, low(0.34).armL(0.45, 0.75, 0.8).armR(0.45, 0.75, 0.8).legL(0.74, 0.30, 1.12).legR(0.60, 0.30, 1.05))
            .key(0.32, low(0.30, 0.16).armL(0.10, 0.90, 0.6).armR(0.30, 0.70, 0.8).legL(0.48, 0.20, 0.96).legR(0.92, 0.10, 0.36, 0.2)).key(0.80, g)),
        done(new Flow().key(0, g)
            .key(0.16, new Pose().hips(0, -1.02, 0.25).chest(0.30, 0, -0.10).head(0.45).armL(-0.75, 0.55, 0.3).armR(0.60, 0.85, 0.4).legL(0.42, 0.12, 1.55).legR(0.52, 0.04, 0.06, 0.2))
            .key(0.85, new Pose().hips(0, -1.08, 0.25).chest(0.34, 0, -0.10).head(0.40).armL(-0.80, 0.55, 0.3).armR(0.50, 0.85, 0.4).legL(0.42, 0.12, 1.55).legR(0.46, 0.04, 0.10, 0.2)).key(1.35, g)),
        done(new Flow().key(0, g).key(0.20, flipped(side.clone())).key(0.55, flipped(side.clone())).key(0.95, g)),
        done(new Flow().key(0, g)
            .key(0.20, low(0.26, 0.46).set(P.yaw, -0.45).armL(-0.10, 0.10, 1.2).armR(0.25, 0.95, 0.6).legL(0.62, 0.10, 0.80).legR(-0.45, 0.30, 0.25, -0.4))
            .key(0.42, low(0.24, 0.36).set(P.yaw, -0.40).armL(-0.10, 0.10, 1.2).armR(0.20, 0.95, 0.6).legL(0.36, 0.16, 0.66).legR(-0.20, 0.30, 0.40, -0.3)).key(0.85, g)),
    ];
}

// Sold the wrong way: he falls over his own feet, to his left, and gets up.
export function stumble(): Flow {
    let g = low(0.26).armL(0.30, 0.62, 0.85).armR(0.18, 0.62, 0.90).legL(0.58, 0.26, 0.84).legR(0.30, 0.26, 0.72);
    return done(new Flow().key(0, g)
        .key(0.20, low(0.20, 0.52).armL(0.20, 1.20, 0.35).armR(-0.20, 1.10, 0.5).legL(0.70, 0.42, 1.25).legR(0.02, 0.46, 0.16))
        .key(0.48, low(0.30, 0.86).armL(0.35, 1.30, 0.20).armR(-0.10, 1.30, 0.5).legL(0.92, 0.40, 1.80).legR(0.05, 0.58, 0.30))
        .key(1.15, low(0.30, 0.80).armL(0.35, 1.25, 0.20).armR(0.00, 1.10, 0.6).legL(0.92, 0.40, 1.80).legR(0.05, 0.52, 0.36)).key(1.9, g));
}

// Robbed: he trips and lands on his hands.
export function fall(): Flow {
    return done(new Flow().key(0, ready())
        .key(0.18, new Pose().hips(0, 0.62).chest(0.24).head(-0.30).armL(1.05, 0.40, 0.5).armR(1.25, 0.40, 0.4).legL(-0.35, 0.08, 0.85).legR(0.42, 0.08, 1.10))
        .key(0.46, new Pose().hips(0, 1.34).chest(0.10).head(-0.55).armL(1.75, 0.35, 0.65).armR(1.75, 0.35, 0.65).legL(0.02, 0.12, 0.30, -0.6).legR(-0.05, 0.12, 0.55, -0.6))
        .key(2.0, new Pose().hips(0, 1.32).chest(0.06).head(-0.40).armL(1.70, 0.35, 0.75).armR(1.70, 0.35, 0.75).legL(0.02, 0.12, 0.26, -0.6).legR(-0.05, 0.12, 0.40, -0.6))
        .key(2.8, ready()));
}

// Where he and the ball are in a trick, in metres from where it began: to the
// right of the screen, forwards, and up.
export class Way {
    side: f32 = 0;
    along: f32 = 0;
    spin: f32 = 0;      // part of a full turn
    ballSide: f32 = 0;
    ballAlong: f32 = 0.5;
    ballUp: f32 = 0;
}

function part(u: f32, a: f32, b: f32): f32 {
    return ease((u - a) / (b - a));
}

// From rest to an even speed.
function leave(t: f32): f32 {
    return t < 0.4 ? t * t / 0.64 : (t - 0.2) / 0.8;
}

// `free` says whether he gets past; it only shows after the break.
export function travel(skill: Skill, dir: f32, u: f32, gap: f32, free: bool, w: Way): void {
    let t = clampf((u - kBreak) / (1 - kBreak), 0, 1);
    let much: f32 = free ? 1 : 0.24;
    let go = leave(Mathf.max((u - kBreak) / (1 - kBreak), 0)) * much;
    let out = part(t, 0, 0.62) * much;
    let round = part(t, 0, 0.34) * (1 - 0.35 * part(t, 0.45, 1.0)) * much; // round a man, and part of the way back
    let far = gap + 0.7;
    w.spin = 0;
    w.side = 0;
    w.along = far * go;
    w.ballSide = 0;
    w.ballAlong = w.along + 0.5;
    w.ballUp = 0;
    switch (skill) {
        case Skill.nutmeg:
            w.side = 0.95 * dir * round;
            w.ballAlong = 0.5 + (gap + 1.25) * part(t, 0, 0.8) * much;
            w.ballSide = 0.60 * dir * part(t, 0.5, 1) * much;
            break;
        case Skill.stepRight:
        case Skill.stepLeft: {
            let sway = -0.26 * dir * part(u, 0.04, 0.36);
            w.side = sway + (1.35 - sway * dir) * dir * out;
            w.ballSide = 1.35 * dir * part(t, 0, 0.5) * much;
            break;
        }
        case Skill.cruyff:
            w.along = 0.18 * part(u, 0, 0.34) + far * go;
            w.ballAlong = 0.5 + 0.40 * part(u, 0.04, 0.30) - 0.75 * part(u, 0.32, 0.54) + (far + 0.35) * go;
            w.side = 1.25 * dir * out;
            w.ballSide = 1.35 * dir * part(t, 0, 0.55) * much;
            break;
        case Skill.roulette: {
            w.spin = part(u, 0.10, 0.80);
            w.side = 1.25 * dir * part(u, 0.24, 0.86) * (0.35 + 0.65 * much);
            // The ball stays under him, on the far side from the man.
            let a = w.spin * 2 * Mathf.PI;
            w.along = 0.35 * part(u, 0, 0.42) + (far - 0.35) * go;
            w.ballSide = w.side + Mathf.sin(a) * 0.34 * dir;
            w.ballAlong = w.along + Mathf.cos(a) * 0.40 + 0.10;
            break;
        }
        case Skill.burst:
            w.along = 0.22 * part(u, 0, 0.26) + (far + 0.4) * go;
            w.side = 0.95 * dir * out;
            w.ballAlong = 0.45 + 0.22 * part(u, 0, 0.26) + (far + 1.5) * part(t, 0, 0.9) * much;
            w.ballSide = 1.0 * dir * part(t, 0, 0.55) * much;
            break;
        case Skill.rainbow: {
            // Rolled up the calf, then flicked over both of them.
            let up = part(u, 0.24, kBreak);
            w.side = 0.95 * dir * round;
            w.ballAlong = 0.5 - 0.72 * part(u, 0.06, 0.40) + (gap + 2.0) * t * much;
            w.ballSide = 0.60 * dir * part(t, 0.3, 1) * much;
            w.ballUp = 0.42 * up * (1 - t) + (free ? <f32>9.4 : 3.0) * t * (1 - t);
            break;
        }
        case Skill.elastico:
            w.side = -0.22 * dir * part(u, 0.04, 0.34) + 1.45 * dir * out;
            w.ballSide = -0.44 * dir * part(u, 0.08, 0.36) + (0.44 * part(u, kBreak - 0.04, kBreak + 0.10) + 1.3 * part(t, 0, 0.5) * much) * dir;
            break;
        default: // the shot stays with its owner; the duel moves the ball
            w.along = 0.12 * part(u, 0.2, 0.5);
            break;
    }
}
