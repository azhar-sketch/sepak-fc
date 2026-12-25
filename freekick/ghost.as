// What a fast taker leaves behind: his own shape, a moment ago, in one flat
// colour that fades. The newest is on top and all of them are behind him.
import { Actor } from "./actor";
import { Bone } from "./body";
import { Camera } from "./camera";
import { clampf } from "./physics";
import { Gfx, kActorBytes, kGhosts, kSlots, vec4, kInfo, kSway } from "./gfx";

const kEvery: f32 = 0.120; // seconds from one to the next
const kLast: f32 = 0.38;   // and how long each stays
const kFast: f32 = 2.2;    // metres a second worth a ghost
const kPalette: usize = 1024;

// One colour for each shot, 0xRRGGBB: curve, knuckle, power, chip, trivela.
export const kShotColors: StaticArray<u32> = [0x35D6FF, 0x5AA8FF, 0xFF5A28, 0xFFC93A, 0xC07BFF];

export class Ghosts {
    count: i32 = 0; // how many are seen now
    private shapes: ArrayBuffer = new ArrayBuffer(kActorBytes * kGhosts);
    private one: ArrayBuffer = new ArrayBuffer(kActorBytes * kSlots);
    private left: StaticArray<f32> = new StaticArray<f32>(kGhosts);
    private next: i32 = 0;
    private wait: f32 = 0;
    private x: f32 = 0;
    private z: f32 = 0;
    private backX: f32 = 0; // away from where he runs
    private backZ: f32 = 0;

    clear(k: Actor): void {
        for (let i = 0; i < kGhosts; i++) {
            this.left[i] = 0;
        }
        this.count = 0;
        this.wait = 0;
        this.x = k.x;
        this.z = k.z;
    }

    // Lets go of what is left, without new ones.
    fade(dt: f32, k: Actor): void {
        this.advance(dt, k, 9, 0);
    }

    // `since` is the time from the strike, below 0 before it.
    advance(dt: f32, k: Actor, since: f32, shot: i32): void {
        this.count = 0;
        for (let i = 0; i < kGhosts; i++) {
            this.left[i] = Mathf.max(0, this.left[i] - dt);
            this.count += this.left[i] > 0 ? 1 : 0;
        }
        let dx = k.x - this.x;
        let dz = k.z - this.z;
        this.x = k.x;
        this.z = k.z;
        this.wait -= dt;
        let far = Mathf.sqrt(dx * dx + dz * dz);
        if (far > 0.5 * dt && dt > 0) {
            this.backX = -dx / far;
            this.backZ = -dz / far;
        }
        let fast = dt > 0 && far > kFast * dt;
        let swing = since > -0.22 && since < 0.24;
        if (this.wait > 0 || since > 0.24 || !(fast || swing)) {
            return;
        }
        this.wait = kEvery;
        k.write(this.one);
        let to = changetype<usize>(this.shapes) + <usize>(this.next * kActorBytes);
        memory.copy(to, changetype<usize>(this.one) + <usize>(k.slot * kActorBytes), kActorBytes);
        let c = kShotColors[shot];
        vec4(to + kPalette + 11 * 16, <f32>((c >> 16) & 255) / 255, <f32>((c >> 8) & 255) / 255, <f32>(c & 255) / 255, 1);
        vec4(to + kPalette + 10 * 16, this.backX, 0, this.backZ, 0);
        // The place of its hips, to know how far it is from the camera.
        let hips = k.joint(Bone.hips);
        vec4(to + kInfo, hips.x, hips.y, hips.z, 0);
        this.left[this.next] = kLast;
        this.next = (this.next + 1) % kGhosts;
        this.count = Mathf.min(<f32>kGhosts, <f32>this.count + 1) as i32;
    }

    draw(gfx: Gfx, camera: Camera, k: Actor): void {
        gfx.ghostCount = 0;
        let f = camera.forward;
        let e = camera.eye;
        let hips = k.joint(Bone.hips);
        let him = (hips - e).dot(f);
        for (let i = 0; i < kGhosts; i++) {
            // From the newest to the oldest.
            let j = (this.next - 1 - i + kGhosts * 2) % kGhosts;
            let t = this.left[j] / kLast;
            if (t <= 0.02) {
                continue;
            }
            let to = changetype<usize>(gfx.actors) + <usize>((kSlots + gfx.ghostCount) * kActorBytes);
            memory.copy(to, changetype<usize>(this.shapes) + <usize>(j * kActorBytes), kActorBytes);
            let x = load<f32>(to, kInfo) - e.x;
            let y = load<f32>(to, kInfo + 4) - e.y;
            let z = load<f32>(to, kInfo + 8) - e.z;
            // Its own distance, the distance it is drawn at, and its age.
            vec4(to + kInfo, x * f.x + y * f.y + z * f.z, him + 0.75 + <f32>i * 0.10, 1 - t, 0);
            store<f32>(to, 0.58 * clampf(t * 1.4, 0, 1), kSway + 12);
            gfx.ghostCount++;
        }
    }
}
