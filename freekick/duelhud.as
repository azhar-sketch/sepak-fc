// What a duel writes on the screen: the sign to read, the wheel of eight, the
// ring that closes on the ball, and how many men are done.
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font } from "rive/text";
import { Vector } from "rive/vector";
import { Act, Duel } from "./duel";
import { Hud, Label, dot, kCoral, kGold, kInk, kNavy, kPaper, kPaperLow, kShade, kTeal, rect, smooth, torn } from "./hud";
import { kBreak, kSkillNames, kTackleNames, kTap } from "./moves";
import { clampf } from "./physics";

const kSlices: i32 = 8;
const kGreen: Color = 0xFF46B85C;
const kRim: StaticArray<Color> = [0xFF46B85C, 0xFFE88A2E, 0xFFE88A2E, 0xFF8A5AD0, 0xFFF0593A, 0xFF2AA6CC, 0xFF3A6CC8, 0xFF3A6CC8];

export class DuelHud {
    over: i32 = -1;        // the slice under the finger
    guest: bool = false; // in a match the score stands where the dots would be
    tip: bool = true;      // show the right answer, the first time
    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private ink: Paint = new Paint();
    private path: Path = new Path();
    private rim: Path = new Path();
    private rimAt: f32 = 0;
    private words: Array<Label> = [];
    private title: Label;
    private cue: Label;
    private count: Label;
    private call: Label;
    private callAge: f32 = 9;
    private lastTap: i32 = 0;
    private shown: f32 = 0;

    constructor(font: Font) {
        for (let i = 0; i < kSlices * 2; i++) {
            this.words.push(new Label(font, 21));
        }
        this.title = new Label(font, 34);
        this.cue = new Label(font, 21);
        this.count = new Label(font, 34);
        this.call = new Label(font, 38);
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
        this.ink.style = PaintStyle.stroke;
        this.ink.join = StrokeJoin.round;
        this.ink.color = kInk;
    }

    radius(h: Hud): f32 {
        return Mathf.min(Mathf.min(h.width * 0.5 - 14, h.height * 0.215), 190);
    }

    middle(h: Hud): Vector {
        return Vector.xy(h.width * 0.5, h.height - this.radius(h) - 20);
    }

    // The slice under a point, or -1.
    at(h: Hud, p: Vector): i32 {
        let d = p - this.middle(h);
        let r = this.radius(h);
        let far = d.length();
        if (far < r * 0.26 || far > r * 1.12) {
            return -1;
        }
        let turn = (Mathf.atan2(d.y, d.x) + Mathf.PI / 2) / (Mathf.PI * 2) + 0.5 / <f32>kSlices;
        turn -= Mathf.floor(turn);
        return <i32>(turn * <f32>kSlices) % kSlices;
    }

    advance(dt: f32, d: Duel): void {
        this.shown += ((d.act == Act.read ? <f32>1 : 0) - this.shown) * Mathf.min(1, dt * (d.act == Act.read ? <f32>14 : 30));
        this.callAge += dt;
        if (d.tap != this.lastTap) {
            this.lastTap = d.tap;
            if (d.tap != 0) {
                this.callAge = 0;
            }
        }
    }

    // `ball` is where the ball is on the screen.
    draw(r: Renderer, h: Hud, d: Duel, ball: Vector): void {
        if (d.men > 1 && (this.guest ? d.act == Act.read : d.act != Act.wait)) {
            this.drawMen(r, h, d);
        }
        if (this.shown > 0.02) {
            this.drawSign(r, h, d);
            this.drawWheel(r, h, d);
        }
        if (d.act == Act.move) {
            this.drawRing(r, h, d, ball);
        }
        if (d.act == Act.shoot) {
            this.drawTime(r, h, d);
        }
        if (this.callAge < 0.75 && d.tap != 0) {
            let t = clampf(this.callAge / 0.12, 0, 1);
            this.call.set(d.tap == 1 ? "Perfect!" : d.tap == 2 ? "Good!" : d.tap == 3 ? "Too early" : "Too late");
            r.save();
            r.transform(Mat2D.withTranslation(h.width * 0.5, h.height * 0.74));
            r.transform(Mat2D.withRotation(-0.05));
            let s = (1.5 - 0.5 * smooth(t)) * h.k;
            r.transform(Mat2D.withScale(s, s));
            this.fill.color = d.tap <= 2 ? kGold : kPaper;
            this.ink.color = kInk;
            this.call.draw(r, 0, 12, this.fill, this.ink, 4.5);
            r.restore();
        }
    }

    // One dot a man; gold for the one you face, green when he is done.
    private drawMen(r: Renderer, h: Hud, d: Duel): void {
        let path = this.path;
        let y = 30 * h.k;
        for (let i = 0; i < d.men; i++) {
            let x = h.width * 0.5 + (<f32>i - <f32>(d.men - 1) * 0.5) * 34 * h.k;
            path.reset();
            dot(path, x, y, 12 * h.k);
            this.fill.color = kInk;
            r.drawPath(path, this.fill);
            path.reset();
            dot(path, x, y, 8.5 * h.k);
            this.fill.color = i < d.beaten ? kGreen : i == d.beaten ? kGold : kPaper;
            r.drawPath(path, this.fill);
        }
    }

    private drawSign(r: Renderer, h: Hud, d: Duel): void {
        this.title.set(d.read.name);
        this.cue.set(d.read.cue);
        let w = Mathf.max(this.title.width, this.cue.width) + 40;
        let k = Mathf.min(h.k, (h.width - 24) / w);
        r.save();
        r.transform(Mat2D.withTranslation(h.width * 0.5, (d.men > 1 ? <f32>92 : 66) * h.k - (1 - this.shown) * 190 * h.k));
        r.transform(Mat2D.withScale(k, k));
        r.transform(Mat2D.withRotation(-0.02));
        h.slip(r, 0, 0, w, 74);
        this.fill.color = kCoral;
        this.title.draw(r, 0, 0, this.fill, this.ink, 0);
        this.fill.color = kNavy;
        this.cue.draw(r, 0, 25, this.fill, this.ink, 0);
        r.restore();
    }

    private drawWheel(r: Renderer, h: Hud, d: Duel): void {
        let c = this.middle(h);
        let big = this.radius(h);
        let names = d.attack ? kSkillNames : kTackleNames;
        if (this.rimAt != big) {
            this.rimAt = big;
            this.rim = torn(big + 6, 96, 2.4);
        }
        r.save();
        r.transform(Mat2D.withTranslation(c.x, c.y + (1 - this.shown) * (big * 2 + 60)));
        r.save();
        r.transform(Mat2D.withTranslation(0, 4));
        this.fill.color = kShade;
        r.drawPath(this.rim, this.fill);
        r.restore();
        this.fill.color = kPaper;
        r.drawPath(this.rim, this.fill);
        let small = big * 0.29;
        let answer = d.read.answer;
        for (let i = 0; i < kSlices; i++) {
            let on = i == this.over;
            let mid = -Mathf.PI / 2 + <f32>i * Mathf.PI / 4;
            let hint = this.tip && i == answer;
            this.wedge(mid, small + 4, big);
            this.fill.color = on ? kTeal : hint ? 0xFFFFE08A : kPaperLow;
            r.drawPath(this.path, this.fill);
            this.wedge(mid, big - 7, big);
            this.fill.color = on ? kGold : unchecked(kRim[i]);
            r.drawPath(this.path, this.fill);
            // One or two words, one under the other.
            let cut = names[i].indexOf(" ");
            let a = this.words[i * 2];
            let b = this.words[i * 2 + 1];
            a.set(cut < 0 ? names[i] : names[i].substring(0, cut));
            b.set(cut < 0 ? "" : names[i].substring(cut + 1));
            let s = big / 178;
            r.save();
            r.transform(Mat2D.withTranslation(Mathf.cos(mid) * big * 0.66, Mathf.sin(mid) * big * 0.66));
            r.transform(Mat2D.withScale(s, s));
            this.fill.color = on ? kPaper : kNavy;
            a.draw(r, 0, cut < 0 ? <f32>7 : -3, this.fill, this.ink, 0);
            if (cut >= 0) {
                b.draw(r, 0, 17, this.fill, this.ink, 0);
            }
            r.restore();
        }
        // The time left, in the hub.
        let left = clampf(d.left / d.window, 0, 1);
        this.path.reset();
        dot(this.path, 0, 0, small);
        this.fill.color = kNavy;
        r.drawPath(this.path, this.fill);
        this.arc(small - 5, left);
        this.line.color = left < 0.3 ? kCoral : kGold;
        this.line.thickness = 6;
        if (left > 0.01) {
            r.drawPath(this.path, this.line);
        }
        this.count.set((<i32>Mathf.ceil(Mathf.max(d.left, 0))).toString());
        this.fill.color = kPaper;
        this.count.draw(r, 0, 12, this.fill, this.ink, 0);
        r.restore();
    }

    private wedge(mid: f32, a: f32, b: f32): void {
        let p = this.path;
        p.reset();
        let half = Mathf.PI / 8;
        for (let s = 0; s <= 10; s++) {
            let t = mid - half + 1.6 / b + (half - 1.6 / b) * 2 * <f32>s / 10;
            let v = Vector.xy(Mathf.cos(t) * b, Mathf.sin(t) * b);
            if (s == 0) {
                p.moveTo(v);
            } else {
                p.lineTo(v);
            }
        }
        for (let s = 6; s >= 0; s--) {
            let t = mid - half + 1.6 / a + (half - 1.6 / a) * 2 * <f32>s / 6;
            p.lineTo(Vector.xy(Mathf.cos(t) * a, Mathf.sin(t) * a));
        }
        p.close();
    }

    private arc(radius: f32, much: f32): void {
        let p = this.path;
        p.reset();
        for (let s = 0; s <= 40; s++) {
            let t = -Mathf.PI / 2 + much * 2 * Mathf.PI * <f32>s / 40;
            let v = Vector.xy(Mathf.cos(t) * radius, Mathf.sin(t) * radius);
            if (s == 0) {
                p.moveTo(v);
            } else {
                p.lineTo(v);
            }
        }
    }

    // A ring closes on the ball; tap when it gets there.
    private drawRing(r: Renderer, h: Hud, d: Duel, ball: Vector): void {
        if (d.u > kBreak || d.choice < 0) {
            return;
        }
        let k = h.k;
        let near = Mathf.abs(d.u - kTap) < 0.12;
        let color: Color = d.tap == 0 ? (near ? kGreen : kGold) : d.tap <= 2 ? kGreen : kCoral;
        let small: f32 = 25 * k;
        this.ring(r, ball, small, 7 * k, kInk);
        this.ring(r, ball, small, 3.5 * k, kPaper);
        if (d.tap == 0) {
            let big = small + Mathf.max(0, kTap - d.u) * 270 * k;
            this.ring(r, ball, big, 9 * k, kInk);
            this.ring(r, ball, big, 5 * k, color);
            this.call.set(near ? "Tap!" : "Wait...");
            r.save();
            r.transform(Mat2D.withTranslation(h.width * 0.5, h.height * 0.80));
            r.transform(Mat2D.withScale(k, k));
            this.fill.color = color;
            this.ink.color = kInk;
            this.call.draw(r, 0, 0, this.fill, this.ink, 4.5);
            if (this.tip) {
                this.cue.set("Tap when the ring meets the ball");
                this.fill.color = kPaper;
                this.cue.draw(r, 0, 32, this.fill, this.ink, 3);
            }
            r.restore();
        }
    }

    private ring(r: Renderer, at: Vector, radius: f32, thick: f32, color: Color): void {
        this.path.reset();
        for (let s = 0; s < 36; s++) {
            let a = <f32>s * Mathf.PI / 18;
            let v = Vector.xy(at.x + Mathf.cos(a) * radius, at.y + Mathf.sin(a) * radius);
            if (s == 0) {
                this.path.moveTo(v);
            } else {
                this.path.lineTo(v);
            }
        }
        this.path.close();
        this.line.color = color;
        this.line.thickness = thick;
        r.drawPath(this.path, this.line);
    }

    // How long you have to shoot.
    private drawTime(r: Renderer, h: Hud, d: Duel): void {
        let k = h.k;
        let w = 210 * k;
        let x = h.width * 0.5 - w * 0.5;
        let y = 66 * k + (this.guest ? 34 * k : <f32>0);
        let left = clampf(d.left / d.window, 0, 1);
        this.path.reset();
        rect(this.path, x - 4, y - 4, w + 8, 18 * k + 8);
        this.fill.color = kInk;
        r.drawPath(this.path, this.fill);
        this.path.reset();
        rect(this.path, x, y, w * left, 18 * k);
        this.fill.color = left < 0.35 ? kCoral : kGold;
        r.drawPath(this.path, this.fill);
        this.call.set("Shoot!");
        r.save();
        r.transform(Mat2D.withTranslation(h.width * 0.5, y + 56 * k));
        r.transform(Mat2D.withScale(k, k));
        this.fill.color = kPaper;
        this.ink.color = kInk;
        this.call.draw(r, 0, 0, this.fill, this.ink, 4.5);
        r.restore();
    }
}
