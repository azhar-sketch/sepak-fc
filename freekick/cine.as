// The camera of a celebration. It leaves its place behind the ball, comes down
// round the scorer and closes in. Play itself keeps the one fixed camera.
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Spring, ease } from "./clip";
import { Party } from "./party";
import { clampf } from "./physics";

export class Cine {
    camera: Camera = new Camera();
    mix: f32 = 0;     // 0 the fixed camera, 1 his own
    focus: f32 = 10;  // metres to what is sharp
    private x: Spring = new Spring();
    private z: Spring = new Spring();
    private y: Spring = new Spring();

    // `t` is the age of the celebration, below 0 when there is none.
    advance(dt: f32, t: f32, p: Party, at: Vector, home: Camera): void {
        let c = this.camera;
        if (t < 0) {
            this.mix = 0;
            this.x.start(at.x);
            this.y.start(0);
            this.z.start(at.z);
            c.view(home.eye, home.forward, 1 / home.lens);
            return;
        }
        this.mix = ease(t / 1.5);
        // Follows him softly, and a little of his height.
        // looking a little ahead, as a spring trails what it follows.
        this.x.step(at.x + p.x.slope(t) * 0.32, 6, dt);
        this.z.step(at.z + p.z.slope(t) * 0.32, 6, dt);
        this.y.step(at.y * 0.35, 6, dt);
        let along = clampf(t / p.long, 0, 1);
        let round = p.yaw0 + (p.yaw1 - p.yaw0) * (along * along * (3 - 2 * along));
        let close = ease((t - 0.7) / (p.long * 0.72));
        let tall = p.tall0 + (p.tall1 - p.tall0) * close;
        // A long lens; on wide screens longer still, to stay in the painting.
        let aspect = c.width / c.height;
        let half = Mathf.min(0.235, 0.185 / aspect);
        tall *= Mathf.max(1, 0.462 / aspect);
        let away = tall / (2 * half);
        // Held by hand.
        let hx = Mathf.sin(t * 1.3) * 0.020 + Mathf.sin(t * 2.9 + 1) * 0.008;
        let hy = Mathf.sin(t * 1.7 + 2) * 0.014 + Mathf.sin(t * 3.7) * 0.006;
        let eye = Vector.xyz(this.x.x + Mathf.sin(round) * away, p.eye + hy, this.z.x + Mathf.cos(round) * away);
        let aim = Vector.xyz(this.x.x + hx, p.aim + this.y.x + hy, this.z.x);
        let m = this.mix;
        let homeHalf = 1 / home.lens;
        // It finds him first, then comes round.
        let from = Vector.lerp(home.eye, eye, m);
        c.view(from, Vector.lerp(home.forward, (aim - from).normalized(), ease(t / 1.0)).normalized(), homeHalf + (half - homeHalf) * m);
        this.focus = (aim - c.eye).dot(c.forward);
    }
}
