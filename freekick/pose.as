// A pose is a row of numbers, so poses blend by blending numbers.
// Angles in radians. Swing is forward, out is away from the body.

export enum P {
    x = 0, y = 1, z = 2,               // hips, from the standing place; y is off the ground
    pitch = 3, roll = 4, yaw = 5,      // hips: forward lean, lean to the left, turn to the left
    chestPitch = 6, chestRoll = 7, chestYaw = 8,
    headPitch = 9, headRoll = 10, headYaw = 11,
    armL = 12, armLOut = 13, armLTwist = 14, elbowL = 15,
    armR = 16, armROut = 17, armRTwist = 18, elbowR = 19,
    legL = 20, legLOut = 21, kneeL = 22, toeL = 23,
    legR = 24, legROut = 25, kneeR = 26, toeR = 27,
    // A hand held to a place by the chest: how firmly, and the place in
    // metres from the chest's joint times that. Blends keep the place.
    gripL = 28, gripLx = 29, gripLy = 30, gripLz = 31,
    gripR = 32, gripRx = 33, gripRy = 34, gripRz = 35,
}
export const kPoseSize: i32 = 36;

export class Pose {
    v: StaticArray<f32> = new StaticArray<f32>(kPoseSize);

    set(i: P, value: f32): Pose {
        this.v[i] = value;
        return this;
    }

    hips(y: f32, pitch: f32, yaw: f32 = 0): Pose {
        this.v[P.y] = y;
        this.v[P.pitch] = pitch;
        this.v[P.yaw] = yaw;
        return this;
    }

    chest(pitch: f32, yaw: f32 = 0, roll: f32 = 0): Pose {
        this.v[P.chestPitch] = pitch;
        this.v[P.chestYaw] = yaw;
        this.v[P.chestRoll] = roll;
        return this;
    }

    head(pitch: f32, yaw: f32 = 0): Pose {
        this.v[P.headPitch] = pitch;
        this.v[P.headYaw] = yaw;
        return this;
    }

    armL(swing: f32, out: f32, elbow: f32, twist: f32 = 0): Pose {
        return this.four(P.armL, swing, out, twist, elbow);
    }

    armR(swing: f32, out: f32, elbow: f32, twist: f32 = 0): Pose {
        return this.four(P.armR, swing, out, twist, elbow);
    }

    legL(swing: f32, out: f32, knee: f32, toe: f32 = 0): Pose {
        return this.four(P.legL, swing, out, knee, toe);
    }

    legR(swing: f32, out: f32, knee: f32, toe: f32 = 0): Pose {
        return this.four(P.legR, swing, out, knee, toe);
    }

    private four(at: i32, a: f32, b: f32, c: f32, d: f32): Pose {
        this.v[at] = a;
        this.v[at + 1] = b;
        this.v[at + 2] = c;
        this.v[at + 3] = d;
        return this;
    }

    // Holds a hand to a place by the chest; x grows to his left.
    handL(x: f32, y: f32, z: f32): Pose {
        return this.four(P.gripL, 1, x, y, z);
    }

    handR(x: f32, y: f32, z: f32): Pose {
        return this.four(P.gripR, 1, x, y, z);
    }

    copy(from: Pose): void {
        for (let i = 0; i < kPoseSize; i++) {
            this.v[i] = from.v[i];
        }
    }

    clone(): Pose {
        let p = new Pose();
        p.copy(this);
        return p;
    }

    // Moves this pose towards `to`; t = 1 lands on it.
    blend(to: Pose, t: f32): void {
        for (let i = 0; i < kPoseSize; i++) {
            this.v[i] += (to.v[i] - this.v[i]) * t;
        }
    }

    // Swaps left and right.
    mirror(): void {
        for (let i = 0; i < 4; i++) {
            let a = this.v[P.armL + i];
            this.v[P.armL + i] = this.v[P.armR + i];
            this.v[P.armR + i] = a;
            let b = this.v[P.legL + i];
            this.v[P.legL + i] = this.v[P.legR + i];
            this.v[P.legR + i] = b;
            let c = this.v[P.gripL + i];
            this.v[P.gripL + i] = this.v[P.gripR + i];
            this.v[P.gripR + i] = c;
        }
        let flip: StaticArray<i32> = [P.x, P.roll, P.yaw, P.chestRoll, P.chestYaw, P.headRoll, P.headYaw, P.gripLx, P.gripRx];
        for (let i = 0; i < flip.length; i++) {
            this.v[flip[i]] = -this.v[flip[i]];
        }
    }
}
