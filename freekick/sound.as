// What you hear: the crowd, which never stops and swells with the play, and
// one sound for each thing that happens. The recordings are in sounds/.
import { Audio, AudioSound, AudioSource } from "rive/audio";
import { Context } from "rive/host";
import { clampf } from "./physics";

const kTrace: bool = false; // writes what it plays to the log, to put sound under a film
const kFade: f32 = 2.2;     // seconds in which one round of a loop gives way to the next

function load(context: Context, name: string): AudioSource? {
    let s = context.audio(name);
    if (s == null) {
        context.log("sound: no " + name);
    }
    return s;
}

// A recording that goes on for ever: before it ends it starts again under itself.
class Loop {
    level: f32 = 0;
    private now: AudioSound? = null;
    private old: AudioSound? = null;
    private age: f32 = 0;
    private rest: f32 = 0;
    private told: f32 = -1;

    constructor(public name: string, public source: AudioSource?) {}

    advance(dt: f32, want: f32): void {
        this.level += (want - this.level) * Mathf.min(1, dt * (want > this.level ? <f32>3.2 : 0.9));
        let source = this.source;
        if (source == null) {
            return;
        }
        this.age += dt;
        this.rest -= dt;
        let now = this.now;
        let ends = <f32>source.duration - kFade;
        if ((now == null || this.age > ends || now.completed()) && this.rest <= 0) {
            this.old = now;
            now = Audio.play(source);
            this.now = now;
            this.age = 0;
            this.rest = 1; // without a sound engine it asks once a second
            if (kTrace) {
                console.log("SND loop " + this.name);
            }
        }
        let k = clampf(this.age / kFade, 0, 1);
        if (now != null) {
            now.volume = this.level * Mathf.sqrt(k);
        }
        let old = this.old;
        if (old != null) {
            old.volume = this.level * Mathf.sqrt(1 - k);
            if (k >= 1) {
                old.stop();
                this.old = null;
            }
        }
        if (kTrace && Mathf.abs(this.level - this.told) > 0.015) {
            this.told = this.level;
            console.log("SND level " + this.name + " " + this.level.toString());
        }
    }
}

export class Sound {
    on: bool = true;
    away: bool = false; // no crowd here: training, the town, a room
    private names: Array<string> = [];
    private sources: Array<AudioSource?> = [];
    private last: Array<f32> = [];
    private crowd: Loop;
    private roar: Loop;
    private awake: bool = false; // a browser plays nothing before the first touch
    private clock: f32 = 0;
    private hush: f32 = 0;       // the crowd is quieter for a moment, for the whistle
    private heat: f32 = 0;
    private chant: AudioSound? = null;
    private chantAge: f32 = 4;
    private nextChant: f32 = 9;
    private dice: i32 = 0;

    constructor(context: Context) {
        this.crowd = new Loop("amb", load(context, "amb"));
        this.roar = new Loop("gemuruh", load(context, "gemuruh"));
        let names: Array<string> = [
            "wisel1", "wisel2", "wisel3", "sepak1", "sepak2", "sepak3", "tangkap", "badan", "badan2", "rumput", "jaring", "tiang", "ketik",
            "gol", "lega", "sorak", "sorak2", "keluh", "boo", "tepuk", "gendang1", "gendang2", "gendang3"];
        for (let i = 0; i < names.length; i++) {
            this.names.push(names[i]);
            this.sources.push(load(context, names[i]));
            this.last.push(-99);
        }
    }

    // The first touch.
    wake(): void {
        this.awake = true;
    }

    // Not again within `gap` seconds; `wait` seconds from now.
    play(name: string, volume: f32, gap: f32 = 0.06, wait: f32 = 0): AudioSound? {
        let i = this.names.indexOf(name);
        if (!this.on || !this.awake || i < 0 || this.clock - this.last[i] < gap) {
            return null;
        }
        this.last[i] = this.clock;
        if (kTrace) {
            console.log("SND play " + name + " " + volume.toString() + " " + wait.toString());
        }
        let source = this.sources[i];
        if (source == null) {
            return null;
        }
        let s = wait > 0 ? Audio.playInTime(source, wait) : Audio.play(source);
        if (s != null) {
            s.volume = clampf(volume, 0, 1);
        }
        return s;
    }

    kick(speed: f32): void {
        this.dice = (this.dice + 1 + <i32>(this.clock * 7) % 2) % 3;
        this.play("sepak" + (this.dice + 1).toString(), 0.30 + 0.70 * clampf(speed / 26, 0, 1), 0.05);
    }

    // 1 short, 2 for half-time, 3 for the end.
    whistle(kind: i32, wait: f32 = 0): void {
        this.play("wisel" + kind.toString(), 0.85, 0.5, wait);
        this.hush = 1.0 + wait;
    }

    goal(ours: bool): void {
        this.play("jaring", 0.9, 0.5);
        if (this.away) {
            if (ours) {
                this.play("tepuk", 0.35, 4, 0.3);
            }
        } else if (ours) {
            this.play("gol", 1, 4, 0.10);
            this.play("sorak", 0.55, 4, 1.4);
        } else {
            this.play("keluh", 0.9, 2, 0.15);
        }
    }

    private shout(name: string, volume: f32, gap: f32, wait: f32): void {
        if (!this.away) {
            this.play(name, volume, gap, wait);
        }
    }

    groan(): void { this.shout("keluh", 0.75, 3, 0.12); }
    relief(): void { this.shout("lega", 0.55, 5, 0.1); }
    cheer(): void { this.shout("sorak2", 0.6, 4, 0); }
    clap(): void { this.play("tepuk", 0.6, 4, 0.2); }
    boo(): void { this.shout("boo", 0.7, 5, 0.3); }
    tick(): void { this.play("ketik", 0.5); }

    // Real seconds. `heat` is how much there is to shout about, 0 to 1;
    // `song` lets the drums start.
    advance(dt: f32, heat: f32, song: bool): void {
        this.clock += dt;
        if (!this.awake) {
            return;
        }
        this.heat += (heat - this.heat) * Mathf.min(1, dt * (heat > this.heat ? <f32>2.5 : 0.6));
        this.hush = Mathf.max(0, this.hush - dt);
        let h = (this.on && !this.away ? <f32>1 : 0) * (this.hush > 0 ? <f32>0.55 : 1);
        this.crowd.advance(dt, (0.24 + 0.26 * this.heat) * h);
        this.roar.advance(dt, Mathf.max(0, this.heat - 0.22) * 0.75 * h);
        // Drums and singing now and then.
        this.chantAge += dt;
        let c = this.chant;
        if (song && !this.away && this.chantAge > this.nextChant && heat < 0.6) {
            this.dice++;
            this.chant = this.play("gendang" + (this.dice % 3 + 1).toString(), 0.34, 5);
            this.chantAge = 0;
            this.nextChant = 19 + <f32>(this.dice * 7 % 13);
        } else if (c != null) {
            c.volume = 0.34 * h;
        }
    }
}
