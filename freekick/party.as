// The celebrations. Each has a way over the grass, poses at moments, one
// moment in slow motion and a camera of its own. cast.as plays them.
import { Flow, Line } from "./clip";
import { P, Pose } from "./pose";
import { Track } from "./runup";

export enum Beat { still = 0, dance = 1, ride = 2, wobble = 3, bank = 4, strut = 5, sway = 6 }

export class Party {
    name: string;
    long: f32;                // seconds until the next kick
    flow: Flow = new Flow();
    beat: Beat = Beat.still;
    grin: f32 = 1;
    // The way: metres from where the strike ended, x to the right and z
    // towards the camera. He runs it until `stop`.
    x: Track;
    z: Track;
    stop: f32 = 1.20;
    arms: f32 = 1.05;         // when the poses take the arms from the run
    face: Line = still(0.10); // which way he looks; 0 is the camera
    spin: Line = still(0);
    leapAt: f32 = 0;
    leapFor: f32 = 1;
    leap: f32 = 0;
    air0: f32 = 99;           // from and to when nothing carries him
    air1: f32 = 99;
    slide0: f32 = 0;
    slide1: f32 = 0;
    slowAt: f32 = 0;
    slowFor: f32 = 0;
    slowTo: f32 = 0.35;
    sleep: f32 = 99;          // when his eyes fall shut
    paper: f32 = 1.6;         // when the paper comes down round him
    // The camera: round him from `yaw0` to `yaw1`, its height, what it looks
    // at, and how many metres of the world fit the picture from top to bottom.
    yaw0: f32 = -0.30;
    yaw1: f32 = 0.16;
    eye: f32 = 0.70;
    aim: f32 = 0.98;
    tall0: f32 = 3.3;
    tall1: f32 = 2.45;

    constructor(name: string, long: f32) {
        this.name = name;
        this.long = long;
        this.x = new Track([0, 0.45, 0.85, 1.25, 1.65], [0, 0.30, 1.00, 1.45, 1.50], true);
        this.z = new Track([0, 0.45, 0.85, 1.25, 1.65], [0, -0.42, -0.25, 0.45, 0.85], true);
    }

    way(times: Array<f32>, x: Array<f32>, z: Array<f32>, stop: f32): void {
        this.x = new Track(times, x, true);
        this.z = new Track(times, z, true);
        this.stop = stop;
    }

    slow(at: f32, long: f32, to: f32): void {
        this.slowAt = at;
        this.slowFor = long;
        this.slowTo = to;
    }

    jump(at: f32, long: f32, high: f32): void {
        this.leapAt = at;
        this.leapFor = long;
        this.leap = high;
    }

    camera(yaw0: f32, yaw1: f32, eye: f32, aim: f32, tall0: f32, tall1: f32): void {
        this.yaw0 = yaw0;
        this.yaw1 = yaw1;
        this.eye = eye;
        this.aim = aim;
        this.tall0 = tall0;
        this.tall1 = tall1;
    }
}

function still(v: f32): Line {
    return new Line([0, 9], [v, v]);
}

function easy(): Pose {
    return new Pose().hips(0, 0.02, 0.06).chest(-0.02, -0.06).head(-0.06)
        .armL(0.10, 0.22, 0.52, -0.15).armR(-0.02, 0.26, 0.38, -0.1).legL(0.16, 0.13, 0.26).legR(-0.03, 0.12, 0.10);
}

// Down on both knees, leaning back.
function kneel(back: f32): Pose {
    return new Pose().hips(0, -back * 0.5).chest(-back * 0.6).head(-back * 0.7)
        .legL(0.10 - back * 0.4, 0.26, 1.62, -1.25).legR(0.02 - back * 0.4, 0.26, 1.62, -1.25);
}

function crouch(): Pose {
    return new Pose().hips(0, 0.42).chest(0.22).head(-0.20)
        .armL(-0.95, 0.35, 0.30).armR(-0.95, 0.35, 0.30).legL(1.05, 0.12, 1.45).legR(1.05, 0.12, 1.45);
}

export function parties(): Array<Party> {
    return [
        kneeSlide(), powerSlide(), starJump(), backflip(), jumpDance(), motorbike(), theWalk(), balance(),
        aeroplane(), archer(), bigHeart(), stayCalm(), phoneCall(), robot(), nap(), iceCold(),
    ];
}

function kneeSlide(): Party {
    let p = new Party("Knee slide", 5.0);
    p.way([0, 0.40, 0.80, 1.20, 1.55, 2.30], [0, 0.28, 1.05, 1.62, 1.80, 1.95], [0, -0.42, -0.30, 0.45, 1.20, 1.95], 1.18);
    p.arms = 0.80;
    p.slide0 = 1.32;
    p.slide1 = 2.05;
    p.slow(1.45, 0.42, 0.34);
    p.camera(-0.30, 0.14, 0.42, 0.80, 3.1, 2.15);
    p.paper = 1.5;
    p.flow.key(0, easy())
        .key(0.95, easy().chest(-0.06).armL(0.10, 1.05, 0.40).armR(0.10, 1.05, 0.40))
        .key(1.42, kneel(0.42).armL(-0.25, 1.30, 0.20).armR(-0.25, 1.30, 0.20))
        .key(2.10, kneel(0.62).armL(-0.15, 1.62, 0.08).armR(-0.15, 1.62, 0.08))
        .key(2.75, kneel(0.55).armL(2.45, 0.62, 0.30).armR(2.45, 0.62, 0.30))
        .key(3.25, kneel(-0.10).handL(0.24, 0.16, 0.26).handR(-0.24, 0.16, 0.26))
        .key(3.70, kneel(0.30).handL(0.30, 0.10, 0.20).handR(-0.30, 0.10, 0.20))
        .finish();
    return p;
}

function powerSlide(): Party {
    let p = new Party("Power slide", 4.8);
    p.way([0, 0.40, 0.80, 1.20, 1.60, 2.40], [0, 0.25, 0.85, 1.55, 2.00, 2.25], [0, -0.45, -0.55, -0.10, 0.60, 1.10], 1.16);
    p.arms = 1.0;
    p.face = new Line([0, 1.8, 2.6, 4], [0.95, 0.95, 0.35, 0.30]);
    p.slide0 = 1.30;
    p.slide1 = 2.15;
    p.slow(1.42, 0.40, 0.34);
    p.camera(-0.26, 0.16, 0.45, 0.82, 3.1, 2.2);
    p.paper = 1.5;
    // One leg out in front, a hand back on the grass, a fist up.
    let low = new Pose().hips(0, -0.42).chest(-0.10, 0.20).head(0.05, -0.20)
        .armL(-0.80, 0.55, 0.15).armR(1.30, 0.50, 1.20).legL(-0.10, 0.12, 1.75, -1.25).legR(1.20, 0.10, 0.28, 0.25);
    let fist = new Pose().hips(0, -0.36).chest(-0.18, 0.10).head(-0.28, -0.10)
        .armL(-0.85, 0.60, 0.12).armR(2.95, 0.20, 0.10).legL(-0.10, 0.14, 1.75, -1.25).legR(1.16, 0.10, 0.32, 0.25);
    let proud = new Pose().hips(0, 0.02).chest(-0.12).head(-0.22)
        .armL(0.75, 0.30, 1.30).armR(2.70, 0.35, 0.40).legL(0.02, 0.14, 1.58, -1.20).legR(1.45, 0.14, 1.45, 0);
    p.flow.key(0, easy()).key(1.05, easy()).key(1.46, low).key(2.05, fist).key(2.55, fist).key(3.20, proud).key(4.2, proud).finish();
    return p;
}

function starJump(): Party {
    let p = new Party("Star jump", 4.6);
    p.arms = 1.05;
    p.stop = 1.08;
    p.spin = new Line([0, 1.34, 1.66, 1.98, 4], [0, 0, Mathf.PI, 2 * Mathf.PI, 2 * Mathf.PI]);
    p.jump(1.36, 0.70, 0.52);
    p.slow(1.55, 0.26, 0.32);
    p.camera(-0.26, 0.12, 0.45, 1.10, 3.4, 2.45);
    p.paper = 2.0;
    let up = new Pose().hips(0, -0.10).chest(-0.16).head(-0.10)
        .armL(2.75, 0.25, 0.25).armR(2.75, 0.25, 0.25).legL(-0.20, 0.10, 0.85, -0.6).legR(-0.20, 0.10, 0.85, -0.6);
    let land = new Pose().hips(0, 0.16).chest(-0.02).head(-0.10)
        .armL(-0.30, 0.85, 0.12).armR(-0.30, 0.85, 0.12).legL(0.30, 0.48, 0.52).legR(0.30, 0.48, 0.52);
    let star = new Pose().hips(0, -0.06).chest(-0.22).head(-0.34)
        .armL(-0.42, 0.78, 0.04).armR(-0.42, 0.78, 0.04).legL(0.02, 0.46, 0.06).legR(0.02, 0.46, 0.06);
    p.flow.key(0, easy()).key(1.00, easy()).key(1.30, crouch()).key(1.62, up).key(2.04, land).key(2.38, star).key(4, star).finish();
    return p;
}

function backflip(): Party {
    let p = new Party("Backflip", 4.9);
    p.stop = 1.05;
    p.face = new Line([0, 2.5, 3.1, 4], [-0.95, -0.95, -0.12, -0.10]);
    p.jump(1.50, 0.80, 0.74);
    p.air0 = 1.54;
    p.air1 = 2.16;
    p.slow(1.62, 0.42, 0.36);
    p.camera(-0.24, 0.14, 0.50, 1.18, 3.6, 2.5);
    p.paper = 2.3;
    let over: f32 = -2 * Mathf.PI;
    let tuck = new Pose().hips(0, -2.6).chest(0.25).head(0.10)
        .armL(1.10, 0.35, 0.70).armR(1.10, 0.35, 0.70).legL(1.75, 0.10, 2.00, -0.3).legR(1.75, 0.10, 2.00, -0.3);
    let open = new Pose().hips(0, -5.1).chest(0.10).head(0.05)
        .armL(1.30, 0.60, 0.30).armR(1.30, 0.60, 0.30).legL(0.95, 0.12, 0.90).legR(0.95, 0.12, 0.90);
    let land = crouch().set(P.pitch, over + 0.40).armL(0.90, 0.70, 0.30).armR(0.90, 0.70, 0.30);
    let done = new Pose().hips(0, over - 0.05).chest(-0.16).head(-0.26)
        .armL(2.55, 0.62, 0.15).armR(2.55, 0.62, 0.15).legL(0.04, 0.24, 0.08).legR(0.02, 0.24, 0.08);
    p.flow.key(0, easy()).key(1.02, easy()).key(1.36, crouch())
        .key(1.62, new Pose().hips(0, -0.30).chest(-0.20).head(-0.35).armL(2.80, 0.20, 0.15).armR(2.80, 0.20, 0.15).legL(0.05, 0.10, 0.15, -0.5).legR(0.05, 0.10, 0.15, -0.5))
        .key(1.86, tuck).key(2.08, open).key(2.26, land).key(2.80, done).key(4, done).finish();
    return p;
}

function jumpDance(): Party {
    let p = new Party("Jump dance", 5.2);
    p.stop = 1.10;
    p.arms = 0.95;
    p.beat = Beat.dance;
    p.slow(2.25, 0.30, 0.42);
    p.camera(-0.30, 0.18, 0.55, 1.05, 3.4, 2.6);
    let up = new Pose().hips(0, 0.02).chest(-0.10).head(-0.16)
        .armL(2.35, 0.55, 0.65).armR(2.35, 0.55, 0.65).legL(0.08, 0.10, 0.16).legR(0.08, 0.10, 0.16);
    p.flow.key(0, easy()).key(0.9, easy()).key(1.45, up).key(4, up).finish();
    return p;
}

function motorbike(): Party {
    let p = new Party("Motorbike", 5.2);
    p.way([0, 0.40, 0.80, 1.20, 1.80, 2.60, 3.50], [0, 0.25, 0.95, 1.60, 1.95, 1.55, 1.25], [0, -0.42, -0.40, 0.15, 0.75, 1.30, 1.75], 1.02);
    p.arms = 0.85;
    p.beat = Beat.ride;
    p.face = new Line([0, 1.2, 1.9, 2.7, 3.5], [0.70, 0.70, -0.40, -0.65, -0.05]);
    p.slow(2.75, 0.40, 0.42);
    p.camera(-0.32, 0.16, 0.50, 0.90, 3.2, 2.3);
    let ride = new Pose().hips(0, 0.36).chest(0.16).head(-0.34)
        .handL(0.29, 0.17, 0.42).handR(-0.29, 0.17, 0.42).legL(1.02, 0.42, 1.28).legR(1.02, 0.42, 1.28);
    let wheelie = new Pose().hips(0, -0.10).chest(-0.16).head(-0.10)
        .handL(0.30, 0.19, 0.44).handR(-0.30, 0.19, 0.44).legL(0.62, 0.42, 1.18).legR(0.62, 0.42, 1.18);
    let stop = new Pose().hips(0, 0.05).chest(-0.10).head(-0.16)
        .handL(0.25, 0.06, 0.40).armR(2.60, 0.35, 0.30).legL(0.10, 0.32, 0.18).legR(0.10, 0.32, 0.18);
    p.flow.key(0, easy()).key(0.80, easy()).key(1.25, ride).key(2.55, ride).key(2.95, wheelie).key(3.20, wheelie).key(3.85, stop).key(5, stop).finish();
    return p;
}

function theWalk(): Party {
    let p = new Party("The walk", 5.2);
    p.way([0, 0.50, 1.00, 1.70, 2.70, 3.70], [0, 0.28, 0.85, 1.20, 1.32, 1.35], [0, -0.32, -0.25, 0.30, 1.30, 2.05], 3.25);
    p.arms = 0.45;
    p.beat = Beat.strut;
    p.grin = 0.35;
    p.slow(2.10, 0.55, 0.50);
    p.camera(-0.28, 0.14, 0.42, 1.02, 3.1, 2.0);
    p.paper = 1.3;
    let swagger = new Pose().chest(-0.14).head(-0.14).armL(-0.10, 0.52, 0.22).armR(-0.10, 0.52, 0.22);
    // Brushes the shoulder twice, then opens the arms.
    let brush = new Pose().chest(-0.10, 0.08).head(0.05, 0.40).armL(-0.10, 0.45, 0.25).handR(0.15, 0.28, 0.13);
    let flick = new Pose().chest(-0.10, 0.06).head(0.02, 0.45).armL(-0.10, 0.45, 0.25).handR(0.27, 0.32, 0.18);
    let open = new Pose().hips(0, -0.03).chest(-0.18).head(-0.20).armL(0.18, 1.18, 0.30).armR(0.18, 1.18, 0.30)
        .legL(0.05, 0.20, 0.06).legR(0.02, 0.20, 0.06);
    p.flow.key(0, swagger).key(1.55, swagger).key(1.95, brush).key(2.12, flick).key(2.30, brush).key(2.48, flick)
        .key(2.95, swagger).key(3.70, open).key(5, open).finish();
    return p;
}

function balance(): Party {
    let p = new Party("Balance", 5.0);
    p.stop = 1.10;
    p.beat = Beat.wobble;
    p.face = new Line([0, 3.4, 4.0, 5], [-0.80, -0.80, -0.15, -0.10]);
    p.slow(2.05, 0.50, 0.45);
    p.camera(-0.30, 0.16, 0.50, 0.95, 3.4, 2.75);
    let lift = new Pose().hips(0, 0.05).chest(0.02).head(-0.08)
        .armL(0.25, 1.35, 0.15).armR(0.25, 1.35, 0.15).legL(0.95, 0.08, 1.35, -0.3).legR(0.05, 0.03, 0.12);
    // Forward over one leg, the other one straight out behind.
    let scale = new Pose().hips(0, 0.92).chest(-0.18).head(-0.50)
        .armL(0.75, 1.50, 0.05).armR(0.75, 1.50, 0.05).legL(-0.62, 0.04, 0.12, -0.7).legR(0.94, 0.02, 0.10);
    let bow = easy().chest(-0.12).head(-0.18).armL(0.25, 1.30, 0.15).armR(0.25, 1.30, 0.15);
    p.flow.key(0, easy()).key(0.95, easy()).key(1.45, lift).key(2.10, scale).key(3.25, scale).key(3.85, bow).key(5, bow).finish();
    return p;
}

function aeroplane(): Party {
    let p = new Party("Aeroplane", 5.0);
    p.way([0, 0.45, 0.95, 1.50, 2.05, 2.60, 3.20], [0, 0.42, 1.50, 2.20, 1.75, 0.90, 0.75], [0, -0.60, -0.70, 0.10, 0.90, 1.25, 1.95], 2.85);
    p.arms = 0.25;
    p.beat = Beat.bank;
    p.slow(1.45, 0.40, 0.48);
    p.camera(-0.30, 0.12, 0.60, 1.00, 3.5, 2.8);
    p.paper = 1.4;
    let fly = new Pose().hips(0, 0.10).chest(0.08).head(-0.22).armL(0.10, 1.55, 0.04).armR(0.10, 1.55, 0.04)
        .legL(0.10, 0.18, 0.12).legR(0.02, 0.18, 0.10);
    let land = new Pose().hips(0, -0.04).chest(-0.16).head(-0.28).armL(0.05, 1.52, 0.06).armR(0.05, 1.52, 0.06)
        .legL(0.06, 0.24, 0.06).legR(0.02, 0.24, 0.06);
    p.flow.key(0, fly).key(2.70, fly).key(3.40, land).key(5, land).finish();
    return p;
}

function archer(): Party {
    let p = new Party("Archer", 4.8);
    p.stop = 1.08;
    p.arms = 1.0;
    p.face = still(-0.80);
    p.slow(2.25, 0.42, 0.36);
    p.camera(-0.28, 0.16, 0.42, 0.92, 3.1, 2.2);
    p.paper = 2.5;
    // On one knee, the bow arm up along the way he looks.
    let nock = new Pose().hips(0, 0.02).chest(0.04, -0.30).head(-0.10, 0.20)
        .handL(0.10, 0.34, 0.45).handR(0.02, 0.32, 0.38).legL(1.50, 0.10, 1.50).legR(0.02, 0.10, 1.60, -1.2);
    let draw = new Pose().hips(0, -0.04).chest(-0.18, -0.62).head(-0.28, 0.55)
        .handL(0.46, 0.42, 0.30).handR(-0.15, 0.32, 0.20).legL(1.50, 0.12, 1.48).legR(-0.02, 0.12, 1.60, -1.2);
    let loose = new Pose().hips(0, -0.05).chest(-0.20, -0.66).head(-0.34, 0.58)
        .handL(0.47, 0.46, 0.28).handR(-0.50, 0.36, -0.04).legL(1.50, 0.12, 1.48).legR(-0.02, 0.12, 1.60, -1.2);
    let watch = new Pose().hips(0, 0.00).chest(-0.10, -0.15).head(-0.36, 0.25)
        .handL(0.24, 0.02, 0.30).handR(-0.30, 0.02, 0.10).legL(1.50, 0.12, 1.48).legR(0.00, 0.12, 1.60, -1.2);
    // The bow arm is the one that leaves his chest open to the camera.
    nock.mirror();
    draw.mirror();
    loose.mirror();
    watch.mirror();
    p.flow.key(0, easy()).key(1.02, easy()).key(1.55, nock).key(2.20, draw).key(2.42, draw).key(2.54, loose).key(2.90, loose).key(3.60, watch).key(5, watch).finish();
    return p;
}

function bigHeart(): Party {
    let p = new Party("Big heart", 4.8);
    p.stop = 1.10;
    p.beat = Beat.sway;
    p.slow(1.95, 0.40, 0.45);
    p.camera(-0.28, 0.14, 0.60, 1.10, 3.2, 2.1);
    let chest = easy().head(0.12).handL(0.035, 0.12, 0.24).handR(-0.035, 0.12, 0.24);
    let beat = easy().head(0.02).handL(0.035, 0.14, 0.38).handR(-0.035, 0.14, 0.38);
    let heart = easy().hips(0, -0.03).chest(-0.06).head(-0.04).handL(0.035, 0.70, 0.05).handR(-0.035, 0.70, 0.05)
        .legL(0.05, 0.20, 0.06).legR(0.02, 0.20, 0.06);
    p.flow.key(0, easy()).key(1.00, easy()).key(1.42, chest).key(1.60, beat).key(1.78, chest).key(2.25, heart).key(5, heart).finish();
    return p;
}

function stayCalm(): Party {
    let p = new Party("Stay calm", 4.8);
    p.stop = 1.12;
    p.grin = 0;
    p.slow(1.60, 0.40, 0.50);
    p.camera(-0.24, 0.14, 0.60, 1.12, 3.0, 1.9);
    let high = easy().chest(-0.02).head(-0.02).handL(0.24, 0.26, 0.42).handR(-0.24, 0.26, 0.42).legL(0.10, 0.20, 0.14).legR(0.08, 0.20, 0.14);
    let low = easy().chest(0.03).head(0.10).handL(0.25, -0.10, 0.40).handR(-0.25, -0.10, 0.40).legL(0.20, 0.20, 0.34).legR(0.18, 0.20, 0.34);
    let point = easy().chest(-0.06).head(-0.10).handL(0.02, 0.24, 0.17).armR(-0.05, 0.25, 0.35);
    p.flow.key(0, easy()).key(1.05, easy()).key(1.55, high).key(1.95, low).key(2.30, high).key(2.70, low).key(3.05, high).key(3.45, low)
        .key(4.05, point).key(5, point).finish();
    return p;
}

function phoneCall(): Party {
    let p = new Party("Phone call", 4.9);
    p.stop = 1.12;
    p.beat = Beat.sway;
    p.slow(2.85, 0.40, 0.42);
    p.camera(-0.26, 0.14, 0.62, 1.12, 3.1, 1.95);
    let reach = easy().head(0.28, -0.15).armL(0.05, 0.30, 0.45).handR(-0.24, -0.12, 0.06);
    let talk = easy().chest(-0.04, 0.10).head(0.02, 0.15).set(P.headRoll, -0.20).armL(0.10, 0.35, 0.60).handR(-0.185, 0.42, 0.015);
    let you = easy().hips(0, -0.02, -0.20).chest(-0.04, -0.12).head(-0.04, 0.12).set(P.headRoll, -0.14)
        .handL(0.24, 0.15, 0.50).handR(-0.185, 0.42, 0.015).legL(0.16, 0.18, 0.12).legR(-0.06, 0.18, 0.08);
    let raise = easy().head(0.15, -0.05).armL(0.08, 0.32, 0.50).handR(-0.34, 0.18, 0.26);
    p.flow.key(0, easy()).key(1.05, easy()).key(1.42, reach).key(1.68, raise).key(1.98, talk).key(2.55, talk).key(2.98, you).key(5, you).finish();
    return p;
}

function robot(): Party {
    let p = new Party("Robot", 5.0);
    p.stop = 1.08;
    p.grin = 0;
    p.face = still(0);
    p.slow(3.35, 0.35, 0.45);
    p.camera(-0.26, 0.16, 0.60, 1.05, 3.2, 2.2);
    // Square arms that swap over in quick moves with stops between.
    let a = new Pose().hips(0, 0, 0.12).chest(0, 0.30).head(0, -0.30).handL(0.26, 0.30, 0.30).handR(-0.26, -0.02, 0.30)
        .legL(0.20, 0.16, 0.36).legR(0.02, 0.16, 0.05);
    let b = new Pose().hips(0, 0, -0.12).chest(0, -0.30).head(0, 0.30).handL(0.26, -0.02, 0.30).handR(-0.26, 0.30, 0.30)
        .legL(0.02, 0.16, 0.05).legR(0.20, 0.16, 0.36);
    let c = new Pose().hips(0, 0).chest(0).head(0).handL(0.42, 0.52, 0.02).handR(-0.42, 0.52, 0.02).legL(0.20, 0.22, 0.36).legR(0.20, 0.22, 0.36);
    let d = new Pose().hips(0, 0).chest(0).set(P.chestRoll, 0.22).set(P.headRoll, -0.22).handL(0.42, 0.00, 0.04).handR(-0.42, 0.52, 0.02)
        .legL(0.10, 0.20, 0.18).legR(0.10, 0.20, 0.18);
    let e = new Pose().hips(0, -0.02).chest(-0.06).head(-0.10).handL(0.34, 0.60, 0.05).handR(-0.34, 0.60, 0.05).legL(0.03, 0.22, 0.05).legR(0.03, 0.22, 0.05);
    p.flow.key(0, easy()).key(1.00, easy()).key(1.36, a).key(1.62, a).key(1.82, b).key(2.08, b).key(2.28, a).key(2.50, a)
        .key(2.72, c).key(2.98, c).key(3.20, d).key(3.50, d).key(3.80, e).key(5, e).finish();
    return p;
}

function nap(): Party {
    let p = new Party("Nap", 5.4);
    p.stop = 1.08;
    p.grin = 0.3;
    p.face = still(-0.50);
    p.sleep = 2.6;
    p.slow(2.05, 0.35, 0.55);
    p.camera(-0.28, 0.12, 0.80, 0.50, 3.4, 3.5);
    p.paper = 1.9;
    // To the knees, over onto his side, hands under his cheek.
    let knees = kneel(-0.10).armL(0.55, 0.15, 1.10).armR(0.55, 0.15, 1.10);
    let side = new Pose().hips(0, 0.06).set(P.roll, 1.50).set(P.x, -0.12).chest(0.10).head(0.10).set(P.headRoll, -0.22)
        .armL(2.55, -0.05, 2.25).armR(0.85, 0.05, 1.20).legL(0.55, 0.00, 1.05, -0.5).legR(0.35, -0.04, 0.90, -0.5);
    p.flow.key(0, easy()).key(1.02, easy()).key(1.62, knees).key(2.35, side).key(6, side).finish();
    return p;
}

function iceCold(): Party {
    let p = new Party("Ice cold", 4.8);
    p.way([0, 0.50, 0.95, 1.45, 2.05], [0, 0.30, 1.00, 1.40, 1.45], [0, -0.38, -0.25, 0.45, 1.05], 1.55);
    p.arms = 1.20;
    p.grin = 0;
    p.slow(2.05, 0.50, 0.45);
    p.camera(-0.22, 0.14, 0.42, 1.10, 3.1, 1.85);
    // Arms crossed, chin up, not a smile. At last a nod.
    let folded = new Pose().hips(0, -0.03).chest(-0.08).head(-0.16).handL(-0.13, 0.13, 0.155).handR(0.13, 0.09, 0.185)
        .legL(0.03, 0.26, 0.03).legR(0.03, 0.26, 0.03);
    let nod = new Pose().hips(0, -0.03).chest(-0.06).head(0.16).handL(-0.13, 0.13, 0.155).handR(0.13, 0.09, 0.185)
        .legL(0.03, 0.26, 0.03).legR(0.03, 0.26, 0.03);
    p.flow.key(0, easy()).key(1.35, easy()).key(2.05, folded).key(3.05, folded).key(3.35, nod).key(3.80, folded).key(5, folded).finish();
    return p;
}
