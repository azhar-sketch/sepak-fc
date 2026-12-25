// The camera. Play has one that never moves: behind the kicker, looking at
// the goal. cine.as moves another one when a goal is celebrated.
import { Mat4 } from "rive/mat4";
import { Vector } from "rive/vector";

// tools/paint.py paints for this same camera: change the two together.
const kHalf: f32 = 0.3247;      // tan of half the height of the view on a phone
export const kPainted: f32 = 0.345; // the same for the painting, both ways
const kNear: f32 = 2;
const kFar: f32 = 95;

export class Camera {
    eye: Vector = Vector.xyz(0, 3, 32);
    forward: Vector = Vector.xyz(0, 0, -1);
    right: Vector = Vector.xyz(1, 0, 0);
    up: Vector = Vector.xyz(0, 1, 0);
    vp: Mat4 = Mat4.identity();
    lens: f32 = 1;   // 1 / tan(half the vertical field of view)
    width: f32 = 390;
    height: f32 = 844;
    near: f32 = kNear;
    far: f32 = kFar;

    look(eye: Vector, target: Vector): void {
        this.eye = eye;
        this.forward = (target - eye).normalized();
        this.right = Vector.cross3(this.forward, Vector.xyz(0, 1, 0)).normalized();
        this.up = Vector.cross3(this.right, this.forward);
        this.resize(this.width, this.height);
    }

    resize(width: f32, height: f32): void {
        this.width = width;
        this.height = height;
        let aspect = width / height;
        // Keeps the goal in frame on narrow screens and stays inside the
        // painting on wide ones.
        let half = Mathf.min(Mathf.max(kHalf, 0.150 / aspect), kPainted / Mathf.max(aspect, 1));
        this.set(half);
    }

    // Anywhere, along `forward`, with the tan of half the height of the view.
    view(eye: Vector, forward: Vector, half: f32): void {
        this.eye = eye;
        this.forward = forward;
        this.right = Vector.cross3(forward, Vector.xyz(0, 1, 0)).normalized();
        this.up = Vector.cross3(this.right, forward);
        this.set(half);
    }

    // How far it sees; a full stadium needs more than the backdrop.
    reach(near: f32, far: f32): void {
        this.near = near;
        this.far = far;
    }

    private set(half: f32): void {
        this.lens = 1 / half;
        let t = this.eye + this.forward;
        this.vp = Mat4.perspective(Mathf.atan(half) * 2, this.width / this.height, this.near, this.far)
            * Mat4.lookAt(this.eye.x, this.eye.y, this.eye.z, t.x, t.y, t.z, 0, 1, 0);
    }

    // World to points on the screen.
    project(p: Vector): Vector {
        let d = p - this.eye;
        let z = Mathf.max(d.dot(this.forward), 0.01);
        let k = this.lens * this.height * 0.5 / z;
        return Vector.xyz(this.width * 0.5 + d.dot(this.right) * k, this.height * 0.5 - d.dot(this.up) * k, z);
    }

    // Where the ray through a point on the screen meets the height `y`.
    floorAt(sx: f32, sy: f32, y: f32): Vector {
        let k = 1 / (this.lens * this.height * 0.5);
        let ray = this.forward + this.right * ((sx - this.width * 0.5) * k) - this.up * ((sy - this.height * 0.5) * k);
        let t = ray.y < -0.0001 ? (y - this.eye.y) / ray.y : 200;
        return this.eye + ray * Mathf.min(t, 200);
    }
}
