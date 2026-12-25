// What a set piece draws over the picture: the ring on the grass and the ways
// to bring a corner in, the ring that closes on a header, the mark in the goal
// and the score of a shoot-out.
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font } from "rive/text";
import { Vector } from "rive/vector";
import { Game } from "./game";
import { Hud, Label, dot, kCoral, kGold, kInk, kNavy, kPaper, kPaperLow, kTeal } from "./hud";
import { kKits } from "./kit";
import { Stage } from "./match";
import { clampf, shotHeight } from "./physics";
import { Kind, Shootout, Step, kCrosses } from "./piece";

const kGreen: Color = 0xFF7BE05A;

export class PieceHud {
    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private path: Path = new Path();
    private chips: Array<Label> = [];
    private say: Label;
    private small: Label;
    private count: Label;
    private our: Label;
    private their: Label;
    private time: f32 = 0;
    private shown: f32 = 0;

    constructor(font: Font, bold: Font) {
        for (let i = 0; i < kCrosses.length; i++) {
            let l = new Label(font, 21);
            l.set(kCrosses[i].name);
            this.chips.push(l);
        }
        this.say = new Label(font, 23);
        this.small = new Label(font, 19);
        this.count = new Label(bold, 30);
        this.our = new Label(font, 19);
        this.their = new Label(font, 19);
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
    }

    private chipX(h: Hud, i: i32): f32 { return h.width * 0.5 + (<f32>i - 1.5) * 93 * h.k; }

    // Which way to cross is under a point, or -1.
    at(h: Hud, p: Vector): i32 {
        if (Mathf.abs(p.y - (h.height - 58 * h.k)) > 34 * h.k) {
            return -1;
        }
        for (let i = 0; i < 4; i++) {
            if (Mathf.abs(p.x - this.chipX(h, i)) < 46 * h.k) {
                return i;
            }
        }
        return -1;
    }

    advance(dt: f32, g: Game): void {
        this.time += dt;
        this.shown += clampf((g.piece.on ? <f32>1 : 0) - this.shown, -dt * 6, dt * 5);
    }

    private stroke(r: Renderer, thick: f32, color: Color): void { // with ink around it
        this.line.color = kInk;
        this.line.thickness = thick + 4;
        r.drawPath(this.path, this.line);
        this.line.color = color;
        this.line.thickness = thick;
        r.drawPath(this.path, this.line);
    }

    private banner(r: Renderer, h: Hud, text: string, y: f32, color: Color = kPaper, ink: Color = kNavy): void {
        this.say.set(text);
        r.save();
        r.transform(Mat2D.withTranslation(h.width * 0.5, y));
        r.transform(Mat2D.withScale(h.k, h.k));
        h.slip(r, 0, 0, this.say.width + 34, 38, color);
        this.fill.color = ink;
        this.say.draw(r, 0, 8, this.fill, this.line, 0);
        r.restore();
    }

    // Four corners and a dot, where the ball is to go.
    private mark(r: Renderer, x: f32, y: f32, k: f32, color: Color): void {
        let p = this.path;
        let s = (17 + 2 * Mathf.sin(this.time * 6)) * k;
        p.reset();
        for (let i = 0; i < 4; i++) {
            let a: f32 = i % 2 == 0 ? 1 : -1;
            let b: f32 = i < 2 ? 1 : -1;
            p.moveTo(Vector.xy(x + a * s, y + b * s * 0.45));
            p.lineTo(Vector.xy(x + a * s, y + b * s));
            p.lineTo(Vector.xy(x + a * s * 0.45, y + b * s));
        }
        this.stroke(r, 4 * k, color);
        p.reset();
        dot(p, x, y, 4 * k);
        this.fill.color = color;
        r.drawPath(p, this.fill);
    }

    private ringOnGrass(r: Renderer, h: Hud, g: Game, size: f32, color: Color): void {
        let q = g.piece;
        let p = this.path;
        p.reset();
        for (let i = 0; i <= 28; i++) {
            let a = <f32>i * Mathf.PI / 14;
            let v = q.camera.project(Vector.xyz(q.markX + Mathf.cos(a) * size, 0.03, q.markZ + Mathf.sin(a) * size));
            if (i == 0) {
                p.moveTo(Vector.xy(v.x, v.y));
            } else {
                p.lineTo(Vector.xy(v.x, v.y));
            }
        }
        this.stroke(r, 4 * h.k, color);
    }

    draw(r: Renderer, h: Hud, g: Game): void {
        let q = g.piece;
        if (!q.on || h.cinema > 0.02) {
            return;
        }
        let k = h.k;
        let live = h.wipe <= 1 && h.result.length == 0;
        if (g.drill > 0 && q.step > Step.aim) {
            this.board(r, h, g);
        } else if (g.drill == 3) {
            this.board(r, h, g);
        }
        if (g.match.stage == Stage.goal || !live) {
            return;
        }
        if (q.kind == Kind.penalty && q.step == Step.aim) {
            if (h.aiming) {
                let c = q.camera;
                let b = g.match.ball.pos;
                let foot = c.project(b);
                let far = c.floorAt(foot.x + h.dir.x * 60, foot.y + h.dir.y * 60, b.y);
                let dx = far.x - b.x;
                let dz = far.z - b.z;
                let x = b.x + dx / Mathf.max(-dz, 0.05) * b.z;
                let y = shotHeight(h.power);
                let v = c.project(Vector.xyz(x, y, 0));
                this.mark(r, v.x, v.y, k, Mathf.abs(x) < 3.55 && y < 2.35 ? kGold : kCoral);
            }
        } else if (q.kind == Kind.corner && q.step == Step.aim) {
            this.corner(r, h, g);
        } else if (q.kind == Kind.corner && q.step == Step.fly) {
            this.header(r, h, g);
        } else if (q.kind == Kind.save) {
            if (q.step == Step.aim) {
                this.banner(r, h, "Tap when you are ready", h.height * 0.74, kGold);
                this.banner(r, h, "Then tap in the goal where you will dive", h.height * 0.74 + 46 * k);
            } else if (!q.dived && q.step < Step.over) {
                this.banner(r, h, q.step == Step.fly ? "NOW!" : "Wait for it...", h.height * 0.74, q.step == Step.fly ? kGreen : kPaper);
            }
            if (q.dived && q.step < Step.over) {
                let v = q.camera.project(Vector.xyz(q.goalX, q.goalY, 0));
                this.mark(r, v.x, v.y, k, kTeal);
            }
        }
    }

    private corner(r: Renderer, h: Hud, g: Game): void {
        let q = g.piece;
        let k = h.k;
        this.ringOnGrass(r, h, g, 1.15, kGold);
        this.ringOnGrass(r, h, g, 0.35 + 0.12 * Mathf.sin(this.time * 5), kPaper);
        // The way it will fly, more or less.
        let b = g.match.ball.pos;
        let c = kCrosses[q.cross];
        let to = Vector.xyz(q.markX, 1.9, q.markZ);
        let along = Vector.xyz(to.x - b.x, 0, to.z - b.z).normalized();
        let bow = -c.spin * q.side * 0.026;
        let high = 1.23 * c.time * c.time;
        let run = this.time * 1.6 - Mathf.floor(this.time * 1.6);
        for (let i = 0; i < 16; i++) {
            let t = (<f32>i + run) / 16;
            let o = 4 * t * (1 - t);
            let p = Vector.xyz(b.x + (to.x - b.x) * t - along.z * bow * o, b.y + (to.y - b.y) * t + high * o, b.z + (to.z - b.z) * t + along.x * bow * o);
            let v = q.camera.project(p);
            let s = (3.2 + 2.2 * t) * k;
            this.path.reset();
            dot(this.path, v.x, v.y, s + 1.8 * k);
            this.fill.color = kInk;
            r.drawPath(this.path, this.fill);
            this.path.reset();
            dot(this.path, v.x, v.y, s);
            this.fill.color = kPaper;
            r.drawPath(this.path, this.fill);
        }
        for (let i = 0; i < 4; i++) {
            let on = i == q.cross;
            r.save();
            r.transform(Mat2D.withTranslation(this.chipX(h, i), h.height - 58 * k));
            r.transform(Mat2D.withScale(k, k));
            h.slip(r, 0, on ? -4 : 0, 87, 46, on ? kTeal : kPaper);
            this.fill.color = on ? kPaper : kNavy;
            this.chips[i].draw(r, 0, on ? 4 : 8, this.fill, this.line, 0);
            r.restore();
        }
        this.banner(r, h, "Drag the ring, let go to cross", h.height - 118 * k);
    }

    private header(r: Renderer, h: Hud, g: Game): void {
        let q = g.piece;
        let k = h.k;
        let goal = q.camera.project(Vector.xyz(q.goalX, q.goalY, 0));
        if (!q.ring) {
            return;
        }
        this.mark(r, goal.x, goal.y, k, kGold);
        let v = q.camera.project(q.fate);
        let left = q.left;
        let good = Mathf.abs(left) < 0.14;
        let color = good ? kGreen : kGold;
        this.path.reset();
        circle(this.path, v.x, v.y, 20 * k);
        this.stroke(r, 4 * k, kPaper);
        this.path.reset();
        circle(this.path, v.x, v.y, (20 + Mathf.max(left, 0) * 130) * k);
        this.stroke(r, 5 * k, color);
        this.banner(r, h, good ? "LET GO!" : q.held ? "Let go when it is green" : "Hold on the goal to aim, let go on green", h.height * 0.80, good ? kGreen : kPaper);
    }

    // Scored and missed, at the top.
    private board(r: Renderer, h: Hud, g: Game): void {
        let k = h.k;
        let top: f32 = g.piece.step == Step.aim ? 285 : 52;
        r.save();
        let aside = g.drill == 3 && g.piece.step == Step.aim; // room for the shirt
        r.transform(Mat2D.withTranslation(h.width * 0.5 + (aside ? 44 * k : 0), top * k));
        r.transform(Mat2D.withScale(aside ? k * 0.8 : k, aside ? k * 0.8 : k));
        if (g.drill < 3) {
            h.slip(r, 0, 0, 150, 40);
            this.fill.color = kNavy;
            this.count.set(g.tally[0].toString() + " / " + g.tally[1].toString());
            this.count.draw(r, 0, 10, this.fill, this.line, 0);
            r.restore();
            return;
        }
        let s = g.shootout;
        h.slip(r, 0, 0, 336, 74);
        for (let i = 0; i < 2; i++) {
            let list = i == 0 ? s.ours : s.theirs;
            let y: f32 = i == 0 ? -17 : 17;
            let kit = kKits[i == 0 ? g.ourKit : g.theirKit];
            let name = i == 0 ? this.our : this.their;
            name.set(kit.name);
            this.fill.color = 0xFF000000 | kit.shirt;
            this.path.reset();
            dot(this.path, -151, y, 8);
            r.drawPath(this.path, this.fill);
            this.fill.color = kNavy;
            name.draw(r, -136 + name.width * 0.5, y + 7, this.fill, this.line, 0);
            let from = Mathf.max(<f32>list.length - 5, 0);
            for (let j = 0; j < 5; j++) {
                let n = <i32>from + j;
                let x = -34 + <f32>j * 30;
                this.path.reset();
                dot(this.path, x, y, 11);
                this.fill.color = n < list.length ? (list[n] ? kTeal : kCoral) : kPaperLow;
                r.drawPath(this.path, this.fill);
                if (n < list.length) {
                    this.path.reset();
                    if (list[n]) {
                        this.path.moveTo(Vector.xy(x - 5, y));
                        this.path.lineTo(Vector.xy(x - 1, y + 4));
                        this.path.lineTo(Vector.xy(x + 5, y - 4));
                    } else {
                        this.path.moveTo(Vector.xy(x - 4, y - 4));
                        this.path.lineTo(Vector.xy(x + 4, y + 4));
                        this.path.moveTo(Vector.xy(x + 4, y - 4));
                        this.path.lineTo(Vector.xy(x - 4, y + 4));
                    }
                    this.line.color = kPaper;
                    this.line.thickness = 3;
                    r.drawPath(this.path, this.line);
                }
            }
            let sum = i == 0 ? this.count : this.small;
            if (i == 1) {
                this.count.set(Shootout.count(s.theirs).toString());
                sum = this.count;
            } else {
                this.count.set(Shootout.count(s.ours).toString());
            }
            this.fill.color = kNavy;
            sum.draw(r, 142, y + 11, this.fill, this.line, 0);
        }
        r.restore();
    }
}

function circle(p: Path, x: f32, y: f32, radius: f32): void {
    for (let i = 0; i <= 32; i++) {
        let a = <f32>i * Mathf.PI / 16;
        let v = Vector.xy(x + Mathf.cos(a) * radius, y + Mathf.sin(a) * radius);
        if (i == 0) {
            p.moveTo(v);
        } else {
            p.lineTo(v);
        }
    }
}
