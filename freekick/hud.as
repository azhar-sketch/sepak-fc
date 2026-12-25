// The flat layer over the scene: aim arrow, shot wheel, foot switch, result.
import { Context } from "rive/host";
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font, Text, TextOrigin, TextRunStyle } from "rive/text";
import { Vector } from "rive/vector";
import { Shot, clampf, shotBend } from "./physics";

const kInk: Color = 0xFF0E0B18;
const kPanel: Color = 0xF01B2140;
const kPanelLow: Color = 0xF0121630;
const kCream: Color = 0xFFF6EFD9;
const kDim: Color = 0xFF8E97BD;
const kTeal: Color = 0xFF1BA39C;
const kCoral: Color = 0xFFFF6B4A;
const kGold: Color = 0xFFFFC93C;
const kShots: i32 = 5;
const kNames: Array<string> = ["CURVE", "KNUCKLE", "POWER", "CHIP", "TRIVELA"];

// Text kept between frames and laid out again only when it changes.
class Label {
    text: Text = new Text();
    style: TextRunStyle;
    value: string = "";
    width: f32 = 0;

    constructor(font: Font, size: f32) {
        this.style = new TextRunStyle(font);
        this.style.size = size;
        this.text.origin = TextOrigin.baseline;
    }

    set(value: string): void {
        if (value == this.value) {
            return;
        }
        this.value = value;
        this.text.clear();
        this.text.append(value, this.style);
        this.width = this.style.size * <f32>value.length;
    }

    // Centred on x, with an inked edge when `edge` is above 0.
    draw(r: Renderer, x: f32, y: f32, fill: Paint, ink: Paint, edge: f32): void {
        r.save();
        r.transform(Mat2D.withTranslation(Mathf.round(x - this.width * 0.5), Mathf.round(y)));
        if (edge > 0) {
            ink.thickness = edge * 2;
            this.text.draw(r, ink);
        }
        this.text.draw(r, fill);
        r.restore();
    }
}

export class Hud {
    width: f32 = 390;
    height: f32 = 844;
    shot: Shot = Shot.curve;
    rightFoot: bool = true;
    // Aim: the arrow's root, its unit direction on the screen and the pull.
    aiming: bool = false;
    root: Vector = Vector.xy(0, 0);
    dir: Vector = Vector.xy(0, -1);
    power: f32 = 0;
    grab: Vector = Vector.xy(0, 0);
    finger: Vector = Vector.xy(0, 0);
    time: f32 = 0;
    controls: f32 = 1; // 1 shown, 0 away while the ball is in play
    hint: bool = true;
    result: string = "";
    detail: string = "";
    resultAge: f32 = 0;
    resultColor: Color = kGold;

    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private ink: Paint = new Paint();
    private wedges: Array<Path> = [];
    private hub: Path = new Path();
    private rim: Path = new Path();
    private path: Path = new Path();
    private big: Label;
    private mid: Label;
    private small: Label;
    private name: Label;
    private left: Label;
    private right: Label;
    private foot: Label;
    private pop: f32 = 1;
    private k: f32 = 1; // size of the controls

    constructor(font: Font) {
        this.big = new Label(font, 50);
        this.mid = new Label(font, 14);
        this.small = new Label(font, 10);
        this.name = new Label(font, 12);
        this.left = new Label(font, 16);
        this.right = new Label(font, 16);
        this.foot = new Label(font, 10);
        this.left.set("L");
        this.right.set("R");
        this.foot.set("FOOT");
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.miter;
        this.line.cap = StrokeCap.butt;
        this.ink.style = PaintStyle.stroke;
        this.ink.join = StrokeJoin.miter;
        this.ink.color = kInk;
        this.build();
    }

    static create(context: Context): Hud? {
        let font = context.font("PressStart2P");
        return font == null ? null : new Hud(font);
    }

    resize(width: f32, height: f32): void {
        this.width = width;
        this.height = height;
        this.k = clampf(Mathf.min(width / 390, height / 700), 0.7, 1.35);
        this.build();
    }

    get wheel(): Vector {
        return Vector.xy(this.width - 88 * this.k, this.height - 96 * this.k);
    }

    // The slice middles, from the top, clockwise.
    private slice(i: i32): f32 {
        return -Mathf.PI / 2 + <f32>i * Mathf.PI * 2 / <f32>kShots;
    }

    private build(): void {
        let outer = 72 * this.k;
        let inner = 22 * this.k;
        let gap = 2.2 * this.k;
        this.wedges = [];
        for (let i = 0; i < kShots; i++) {
            let half = Mathf.PI / <f32>kShots;
            let mid = this.slice(i);
            let p = new Path();
            for (let s = 0; s <= 8; s++) {
                let a = mid - half + gap / outer + (half - gap / outer) * 2 * <f32>s / 8;
                let v = Vector.xy(Mathf.cos(a) * outer, Mathf.sin(a) * outer);
                if (s == 0) {
                    p.moveTo(v);
                } else {
                    p.lineTo(v);
                }
            }
            for (let s = 4; s >= 0; s--) {
                let a = mid - half + gap / inner + (half - gap / inner) * 2 * <f32>s / 4;
                p.lineTo(Vector.xy(Mathf.cos(a) * inner, Mathf.sin(a) * inner));
            }
            p.close();
            this.wedges.push(p);
        }
        this.rim = polygon(outer + 6 * this.k, 40);
        this.hub = polygon(15 * this.k, 20);
    }

    // The slice under a point, or -1.
    wheelAt(p: Vector): i32 {
        let d = p - this.wheel;
        let r = d.length();
        if (r > 84 * this.k || r < 12 * this.k) {
            return -1;
        }
        let a = Mathf.atan2(d.y, d.x) + Mathf.PI / 2 + Mathf.PI / <f32>kShots;
        let turn = a / (Mathf.PI * 2);
        turn -= Mathf.floor(turn);
        return <i32>(turn * <f32>kShots) % kShots;
    }

    footAt(p: Vector): bool {
        let k = this.k;
        return p.x < 136 * k && p.x > 8 * k && p.y > this.height - 78 * k && p.y < this.height - 14 * k;
    }

    pick(i: i32): void {
        this.shot = <Shot>i;
        this.pop = 0;
    }

    advance(dt: f32, controls: bool): void {
        this.time += dt;
        this.pop = Mathf.min(1, this.pop + dt * 6);
        this.resultAge += dt;
        let want: f32 = controls ? 1 : 0;
        this.controls += clampf(want - this.controls, -dt * 7, dt * 7);
    }

    show(result: string, detail: string, color: Color): void {
        this.result = result;
        this.detail = detail;
        this.resultColor = color;
        this.resultAge = 0;
    }

    draw(r: Renderer): void {
        if (this.aiming) {
            this.drawPull(r);
            this.drawArrow(r);
        }
        if (this.controls > 0.01) {
            r.save();
            r.transform(Mat2D.withTranslation(0, (1 - this.controls) * 210 * this.k));
            this.drawWheel(r);
            this.drawFoot(r);
            r.restore();
        }
        if (this.hint && !this.aiming && this.result.length == 0) {
            this.small.set("PULL BACK ANYWHERE TO SHOOT");
            this.fill.color = kCream;
            this.small.draw(r, this.width * 0.5, this.height * 0.075 + Mathf.round(Mathf.sin(this.time * 3) * 2), this.fill, this.ink, 3);
        }
        if (this.result.length > 0) {
            this.drawResult(r);
        }
    }

    // A dotted line from where the finger landed to where it is.
    private drawPull(r: Renderer): void {
        let d = this.finger - this.grab;
        let len = d.length();
        let path = this.path;
        path.reset();
        box(path, this.grab.x, this.grab.y, 6);
        let n = <i32>(len / 13);
        for (let i = 1; i <= n; i++) {
            let p = this.grab + d * (<f32>i / <f32>(n + 1));
            box(path, p.x, p.y, 2.5);
        }
        this.fill.color = 0xB3F6EFD9;
        this.ink.thickness = 4;
        r.drawPath(path, this.ink);
        r.drawPath(path, this.fill);
    }

    // Blocks that march from the ball, away from the finger. They lean the
    // way the shot will bend.
    private drawArrow(r: Renderer): void {
        let length = 60 + this.power * 170;
        let side = Vector.xy(-this.dir.y, this.dir.x);
        let bend = shotBend(this.shot, this.rightFoot) * length * 0.24;
        let start = this.root + this.dir * 26;
        let path = this.path;
        path.reset();
        let march = this.time * 1.7 - Mathf.floor(this.time * 1.7);
        let blocks = 6;
        let pitch = (length - 30) / <f32>blocks;
        for (let i = 0; i < blocks; i++) {
            let a = <f32>i * pitch + march * pitch;
            let b = Mathf.min(a + pitch * 0.62, length - 30);
            if (b - a < 2) {
                continue;
            }
            this.strip(path, start, side, bend, length, a, b);
        }
        // The head follows the bend.
        let neck = this.along(start, side, bend, length, length - 30);
        let tip = this.along(start, side, bend, length, length);
        let ahead = (tip - neck).normalized();
        let across = Vector.xy(-ahead.y, ahead.x);
        path.moveTo(neck + ahead * 32);
        path.lineTo(neck + across * 21);
        path.lineTo(neck - across * 21);
        path.close();
        this.ink.thickness = 8;
        r.drawPath(path, this.ink);
        this.fill.color = powerColor(this.power);
        r.drawPath(path, this.fill);
    }

    private along(start: Vector, side: Vector, bend: f32, length: f32, at: f32): Vector {
        let t = at / length;
        return start + this.dir * at + side * (bend * t * t);
    }

    private strip(path: Path, start: Vector, side: Vector, bend: f32, length: f32, a: f32, b: f32): void {
        let pa = this.along(start, side, bend, length, a);
        let pb = this.along(start, side, bend, length, b);
        let d = (pb - pa).normalized();
        let n = Vector.xy(-d.y, d.x);
        let wa = 5 + 5 * a / length;
        let wb = 5 + 5 * b / length;
        // Clockwise, as every filled path here has to be.
        path.moveTo(pa - n * wa);
        path.lineTo(pb - n * wb);
        path.lineTo(pb + n * wb);
        path.lineTo(pa + n * wa);
        path.close();
    }

    private drawWheel(r: Renderer): void {
        let k = this.k;
        let c = this.wheel;
        r.save();
        r.transform(Mat2D.withTranslation(c.x, c.y));
        this.fill.color = kInk;
        r.drawPath(this.rim, this.fill);
        for (let i = 0; i < kShots; i++) {
            let on = i == <i32>this.shot;
            let a = this.slice(i);
            let push = on ? (3 + 5 * Mathf.sin(this.pop * Mathf.PI)) * k : 0;
            r.save();
            r.transform(Mat2D.withTranslation(Mathf.cos(a) * push, Mathf.sin(a) * push));
            this.fill.color = on ? kGold : (i & 1) == 1 ? kPanelLow : kPanel;
            r.drawPath(this.wedges[i], this.fill);
            r.transform(Mat2D.withTranslation(Mathf.cos(a) * 48 * k, Mathf.sin(a) * 48 * k));
            r.transform(Mat2D.withScale(k, k));
            this.drawIcon(r, <Shot>i, on ? kInk : kCream);
            r.restore();
        }
        this.fill.color = kCoral;
        r.drawPath(this.hub, this.fill);
        r.restore();
        this.name.set(kNames[<i32>this.shot]);
        this.fill.color = kGold;
        this.name.draw(r, Mathf.min(c.x, this.width - this.name.width * 0.5 - 12), c.y - 90 * k, this.fill, this.ink, 3);
    }

    // How each shot travels, drawn from a small ball.
    private drawIcon(r: Renderer, shot: Shot, color: Color): void {
        let path = this.path;
        path.reset();
        let tip = Vector.xy(0, -13);
        let from = Vector.xy(0, 0);
        this.line.color = color;
        this.line.thickness = 4;
        let bend = shotBend(shot, this.rightFoot);
        if (shot == Shot.curve || shot == Shot.trivela) {
            let wide: f32 = shot == Shot.curve ? 13 : 10;
            path.moveTo(Vector.xy(bend * 3, 11));
            path.quadTo(Vector.xy(-bend * wide, 0), Vector.xy(bend * 4, -8));
            from = Vector.xy(-bend * wide * 0.5, 0);
            tip = Vector.xy(bend * 9, -13);
        } else if (shot == Shot.knuckle) {
            path.moveTo(Vector.xy(0, 11));
            path.lineTo(Vector.xy(-6, 5));
            path.lineTo(Vector.xy(5, 0));
            path.lineTo(Vector.xy(-1, -7));
            from = Vector.xy(5, 0);
            tip = Vector.xy(-4, -14);
        } else if (shot == Shot.power) {
            this.line.thickness = 6;
            path.moveTo(Vector.xy(0, 12));
            path.lineTo(Vector.xy(0, -5));
            from = Vector.xy(0, 0);
            tip = Vector.xy(0, -15);
        } else {
            path.moveTo(Vector.xy(-11, 9));
            path.quadTo(Vector.xy(-2, -20), Vector.xy(8, 3));
            from = Vector.xy(4, -5);
            tip = Vector.xy(12, 10);
        }
        r.drawPath(path, this.line);
        path.reset();
        let d = (tip - from).normalized();
        let n = Vector.xy(-d.y, d.x);
        let size: f32 = shot == Shot.power ? 10 : 7.5;
        path.moveTo(tip);
        path.lineTo(tip - d * size + n * size * 0.85);
        path.lineTo(tip - d * size - n * size * 0.85);
        path.close();
        if (shot == Shot.trivela) {
            // The outside of the boot: a bar beside the ball.
            box(path, bend * 11, 9, 3);
        }
        this.fill.color = color;
        r.drawPath(path, this.fill);
    }

    private drawFoot(r: Renderer): void {
        let k = this.k;
        let x = 20 * k;
        let y = this.height - 70 * k;
        let w = 52 * k;
        let h = 46 * k;
        let path = this.path;
        path.reset();
        rect(path, x - 5, y - 5, w * 2 + 10, h + 10);
        this.fill.color = kInk;
        r.drawPath(path, this.fill);
        for (let i = 0; i < 2; i++) {
            let on = (i == 1) == this.rightFoot;
            path.reset();
            rect(path, x + <f32>i * w + (i == 1 ? <f32>1.5 : 0), y, w - 1.5, h);
            this.fill.color = on ? kGold : kPanel;
            r.drawPath(path, this.fill);
            this.fill.color = on ? kInk : kDim;
            let label = i == 0 ? this.left : this.right;
            label.draw(r, x + (<f32>i + 0.5) * w + 1, y + h * 0.5 + 9, this.fill, this.ink, 0);
        }
        this.fill.color = kCream;
        this.foot.draw(r, x + w, y - 14 * k, this.fill, this.ink, 3);
    }

    private drawResult(r: Renderer): void {
        let t = clampf(this.resultAge / 0.22, 0, 1);
        let s = 1 + (1 - t) * (1 - t) * 1.1 - Mathf.sin(t * Mathf.PI) * 0.12;
        let size = Mathf.min(1, this.width / 380);
        let cx = this.width * 0.5;
        let cy = this.height * 0.165;
        this.big.set(this.result);
        r.save();
        r.transform(Mat2D.withTranslation(cx, cy));
        r.transform(Mat2D.withScale(s * size, s * size));
        this.fill.color = kInk;
        this.big.draw(r, 0, 32, this.fill, this.ink, 9);
        this.fill.color = this.resultColor;
        this.big.draw(r, 0, 25, this.fill, this.ink, 7);
        r.restore();
        if (t >= 1 && this.detail.length > 0) {
            this.mid.set(this.detail);
            this.fill.color = kCream;
            this.mid.draw(r, cx, cy + 62 * size, this.fill, this.ink, 4);
        }
    }
}

export function powerColor(p: f32): Color {
    return p < 0.5 ? Color.lerp(kTeal, kGold, p * 2) : Color.lerp(kGold, kCoral, p * 2 - 1);
}

function box(p: Path, x: f32, y: f32, half: f32): void {
    rect(p, x - half, y - half, half * 2, half * 2);
}

function rect(p: Path, x: f32, y: f32, w: f32, h: f32): void {
    p.moveTo(Vector.xy(x, y));
    p.lineTo(Vector.xy(x + w, y));
    p.lineTo(Vector.xy(x + w, y + h));
    p.lineTo(Vector.xy(x, y + h));
    p.close();
}

function polygon(radius: f32, sides: i32): Path {
    let p = new Path();
    for (let i = 0; i < sides; i++) {
        let a = <f32>i * Mathf.PI * 2 / <f32>sides;
        let v = Vector.xy(Mathf.cos(a) * radius, Mathf.sin(a) * radius);
        if (i == 0) {
            p.moveTo(v);
        } else {
            p.lineTo(v);
        }
    }
    p.close();
    return p;
}
