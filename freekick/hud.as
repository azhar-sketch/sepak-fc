// The flat layer over the scene: aim arrow, shot wheel, foot switch, result.
import { Context } from "rive/host";
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font, Text, TextOrigin, TextRunStyle } from "rive/text";
import { Vector } from "rive/vector";
import { Desk } from "./careerhud";
import { DuelHud } from "./duelhud";
import { FilmHud } from "./filmhud";
import { MatchHud } from "./matchhud";
import { PieceHud } from "./piecehud";
import { Look } from "./kit";
import { Locker } from "./locker";
import { Shot, clampf, shotBend } from "./physics";

export const kInk: Color = 0xFF2A1B2E;
export const kNavy: Color = 0xFF1E2A52;
export const kPaper: Color = 0xFFFFF7E2;
export const kPaperLow: Color = 0xFFF3E4C0;
export const kShade: Color = 0x4D1A1230;
export const kTeal: Color = 0xFF1E9A95;
export const kCoral: Color = 0xFFF0593A;
export const kGold: Color = 0xFFFFC93C;
const kShots: i32 = 5;
const kNames: Array<string> = ["Curve", "Knuckle", "Power", "Chip", "Trivela"];

// Text kept between frames and laid out again only when it changes.
export class Label {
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
        let box = this.text.bounds();
        this.width = box.v1.x - box.v0.x;
    }

    // Centred on x, with an inked edge when `edge` is above 0.
    draw(r: Renderer, x: f32, y: f32, fill: Paint, ink: Paint, edge: f32): void {
        r.save();
        r.transform(Mat2D.withTranslation(x - this.width * 0.5, y));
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
    hair: Label;
    run: Label;
    party: Label;
    play: Label;         // the scene
    tags: bool = true;
    sound: bool = true;  // is on
    hintText: string = "Pull back anywhere, let go to shoot";
    choosing: bool = true; // wheel and foot are of use
    duel: DuelHud;
    match: MatchHud;
    piece: PieceHud;
    locker: Locker;
    film: FilmHud;
    desk: Desk;
    count: string = "";  // of a drill
    private counted: Label;
    before: bool = false; // the screen before a match: of the tags only the scene
    kit: i32 = 0;
    look: Look = new Look();
    cinema: f32 = 0;     // 0 to 1: bars like in a film
    wipe: f32 = 0;       // 2 coming in, 1 over everything, 0 gone
    move: string = "";   // the celebration now on
    private moveAge: f32 = 0;
    private moveName: Label;
    ten: Label;
    private partyTitle: Label;
    private playTitle: Label;
    hairTitle: Label;    // the hair of your own man, or a club's player
    private runTitle: Label;
    private pop: f32 = 1;
    k: f32 = 1; // size of the controls

    constructor(font: Font, bold: Font) {
        this.big = new Label(bold, 104);
        this.mid = new Label(font, 25);
        this.small = new Label(font, 21);
        this.name = new Label(font, 25);
        this.left = new Label(font, 25);
        this.right = new Label(font, 25);
        this.foot = new Label(font, 17);
        this.hair = new Label(font, 23);
        this.run = new Label(font, 23);
        this.hairTitle = new Label(font, 17);
        this.runTitle = new Label(font, 17);
        this.party = new Label(font, 23);
        this.partyTitle = new Label(font, 17);
        this.partyTitle.set("Celebration");
        this.play = new Label(font, 23);
        this.playTitle = new Label(font, 17);
        this.playTitle.set("Scene");
        this.duel = new DuelHud(font);
        this.match = new MatchHud(font, bold);
        this.piece = new PieceHud(font, bold);
        this.locker = new Locker(font);
        this.film = new FilmHud(font, bold);
        this.desk = new Desk(font, bold);
        this.counted = new Label(bold, 26);
        this.moveName = new Label(font, 34);
        this.ten = new Label(bold, 40);
        this.ten.set("10");
        this.hairTitle.set("Hair");
        this.runTitle.set("Run-up");
        this.left.set("Left");
        this.right.set("Right");
        this.foot.set("Kicking foot");
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
        this.ink.style = PaintStyle.stroke;
        this.ink.join = StrokeJoin.round;
        this.ink.color = kInk;
        this.build();
    }

    static create(context: Context): Hud? {
        let font = context.font("CaveatBrush");
        let bold = context.font("BarlowCondensedBlackItalic");
        return font == null || bold == null ? null : new Hud(font, bold);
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
        let outer = 70 * this.k;
        let inner = 23 * this.k;
        let gap = 1.4 * this.k;
        this.wedges = [];
        for (let i = 0; i < kShots; i++) {
            let half = Mathf.PI / <f32>kShots;
            let mid = this.slice(i);
            let p = new Path();
            for (let s = 0; s <= 14; s++) {
                let a = mid - half + gap / outer + (half - gap / outer) * 2 * <f32>s / 14;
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
        this.rim = torn(outer + 9 * this.k, 72, 2.2 * this.k);
        this.hub = polygon(16 * this.k, 28);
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
        return p.x < 158 * k && p.x > 6 * k && p.y > this.height - 78 * k && p.y < this.height - 14 * k;
    }

    // The paper tag under a point: 1 hair, 2 run-up, 3 celebration, 4 scene, negative on its left
    // half, which goes back; 0 for none.
    tagAt(p: Vector): i32 {
        let k = this.k;
        for (let i = this.before ? 3 : 0; i < 4; i++) {
            let x = p.x - this.tagX(i);
            let y = p.y - this.tagY(i);
            if (Mathf.abs(x) < 88 * k && y > -34 * k && y < 23 * k) {
                return (i + 1) * (x < 0 ? -1 : 1);
            }
        }
        return 0;
    }

    // The button that turns the sound off and on, under the tags.
    soundAt(p: Vector): bool {
        return p.x > this.width - 60 * this.k && Mathf.abs(p.y - 168 * this.k) < 28 * this.k;
    }

    private drawSound(r: Renderer): void {
        let k = this.k;
        r.save();
        r.transform(Mat2D.withTranslation(this.width - 30 * k, 168 * k));
        r.transform(Mat2D.withScale(k, k));
        this.slip(r, 0, 0, 38, 38);
        let p = this.path;
        p.reset();
        p.moveTo(Vector.xy(-12, -4));
        p.lineTo(Vector.xy(-7, -4));
        p.lineTo(Vector.xy(-0.5, -10));
        p.lineTo(Vector.xy(-0.5, 10));
        p.lineTo(Vector.xy(-7, 4));
        p.lineTo(Vector.xy(-12, 4));
        p.close();
        this.fill.color = kNavy;
        r.drawPath(p, this.fill);
        p.reset();
        if (this.sound) {
            for (let i = 0; i < 2; i++) {
                let w = 4.5 + <f32>i * 5;
                for (let j = 0; j <= 8; j++) {
                    let a = (<f32>j / 8 - 0.5) * 1.9;
                    let q = Vector.xy(0.5 + Mathf.cos(a) * w, Mathf.sin(a) * w);
                    if (j == 0) {
                        p.moveTo(q);
                    } else {
                        p.lineTo(q);
                    }
                }
            }
        } else {
            p.moveTo(Vector.xy(4, -4.5));
            p.lineTo(Vector.xy(12, 4.5));
            p.moveTo(Vector.xy(12, -4.5));
            p.lineTo(Vector.xy(4, 4.5));
        }
        this.line.color = this.sound ? kNavy : kCoral;
        this.line.thickness = 2.6;
        r.drawPath(p, this.line);
        r.restore();
    }

    private tagX(i: i32): f32 {
        return this.width * 0.5 + (i % 2 == 0 ? <f32>-92 : 92) * this.k;
    }

    private tagY(i: i32): f32 {
        return (i < 2 ? <f32>50 : 113) * this.k;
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
        this.moveAge = this.move.length > 0 ? this.moveAge + dt : 0;
        this.wipe = this.wipe > 1 ? Mathf.max(1, this.wipe - dt * 4.6) : Mathf.max(0, this.wipe - dt * 3.4);
        this.controls += clampf(want - this.controls, -dt * 7, dt * 7);
    }

    show(result: string, detail: string, color: Color): void {
        this.result = result;
        this.detail = detail;
        this.resultColor = color;
        this.resultAge = 0;
    }

    draw(r: Renderer): void {
        this.drawCinema(r);
        if (this.aiming) {
            this.drawPull(r);
            this.drawArrow(r);
        }
        if (this.controls > 0.01) {
            r.save();
            r.transform(Mat2D.withTranslation(0, (1 - this.controls) * 210 * this.k));
            if (this.choosing) {
                this.drawWheel(r);
                this.drawFoot(r);
            }
            if (this.tags && !this.before) {
                this.locker.drawDoor(r, this, this.ink, this.kit);
            }
            r.restore();
            r.save();
            r.transform(Mat2D.withTranslation(0, (this.controls - 1) * 150 * this.k));
            if (this.tags) {
                if (!this.before) {
                    this.drawTag(r, 0, this.hairTitle, this.hair);
                    this.drawTag(r, 1, this.runTitle, this.run);
                    this.drawTag(r, 2, this.partyTitle, this.party);
                }
                this.drawTag(r, 3, this.playTitle, this.play, kGold);
                this.drawSound(r);
            }
            r.restore();
        }
        this.locker.draw(r, this, this.ink, this.kit, this.look);
        if (this.count.length > 0 && this.cinema < 0.02) {
            this.counted.set(this.count);
            r.save();
            r.transform(Mat2D.withScale(this.k, this.k));
            this.slip(r, 62, 40, 96, 40, kNavy);
            this.fill.color = kGold;
            this.counted.draw(r, 62, 49.5, this.fill, this.ink, 0);
            r.restore();
        }
        if (this.hint && this.locker.open <= 0 && !this.aiming && this.result.length == 0) {
            this.small.set(this.hintText);
            let w = this.small.width + 34;
            let y = 166 * this.k + Mathf.sin(this.time * 2.4) * 2;
            this.slip(r, this.width * 0.5, y, w, 36);
            this.fill.color = kNavy;
            this.small.draw(r, this.width * 0.5, y + 7, this.fill, this.ink, 0);
        }
        if (this.result.length > 0) {
            this.drawResult(r);
        }
        this.drawWipe(r);
    }

    // Bars above and below, and the name of the move by the lower one.
    private drawCinema(r: Renderer): void {
        let path = this.path;
        if (this.cinema > 0.002) {
            let h = this.height * 0.062 * this.cinema;
            path.reset();
            rect(path, 0, 0, this.width, h);
            rect(path, 0, this.height - h, this.width, h);
            this.fill.color = 0xFF120D1C;
            r.drawPath(path, this.fill);
        }
        if (this.moveAge <= 0) {
            return;
        }
        this.moveName.set(this.move);
        let k = this.k;
        let t = smooth(clampf(this.moveAge / 0.35, 0, 1));
        let w = this.moveName.width + 34;
        r.save();
        r.transform(Mat2D.withTranslation(22 * k - (1 - t) * (w + 110) * k, this.height * 0.885));
        r.transform(Mat2D.withScale(k, k));
        r.transform(Mat2D.withRotation(-0.035));
        this.slip(r, 32, 0, 64, 52, kCoral);
        this.slip(r, 62 + w * 0.5, 0, w, 46);
        this.fill.color = 0xFFFFFFFF;
        this.ten.draw(r, 30, 14, this.fill, this.ink, 0);
        this.fill.color = kNavy;
        this.moveName.draw(r, 62 + w * 0.5, 11, this.fill, this.ink, 0);
        r.restore();
    }

    // Slanted sheets of paper that cross the screen between two shots.
    private drawWipe(r: Renderer): void {
        if (this.wipe <= 0) {
            return;
        }
        let lean = this.height * 0.22;
        let edge = this.width * 0.16;
        let half = this.width * 0.5 + lean * 0.5 + edge * 2;
        let go = 1 - this.wipe;
        let x = this.width * 0.5 + go * Mathf.abs(go) * (half + this.width * 0.5 + lean * 0.5);
        let colors: Array<Color> = [kCoral, kPaper, kTeal];
        for (let i = 0; i < 3; i++) {
            let h = half - <f32>i * edge * 0.5;
            let path = this.path;
            path.reset();
            path.moveTo(Vector.xy(x - h + lean * 0.5, 0));
            path.lineTo(Vector.xy(x + h + lean * 0.5, 0));
            path.lineTo(Vector.xy(x + h - lean * 0.5, this.height));
            path.lineTo(Vector.xy(x - h - lean * 0.5, this.height));
            path.close();
            this.fill.color = colors[i];
            r.drawPath(path, this.fill);
        }
    }

    // What he wears or does, with an arrow to either side to change it.
    private drawTag(r: Renderer, i: i32, title: Label, value: Label, color: Color = kPaper): void {
        let k = this.k;
        r.save();
        r.transform(Mat2D.withTranslation(this.tagX(i), this.tagY(i)));
        r.transform(Mat2D.withScale(k, k));
        this.slip(r, 0, 0, 172, 36, color);
        let path = this.path;
        path.reset();
        for (let s = -1; s <= 1; s += 2) {
            let x = <f32>s * 72;
            path.moveTo(Vector.xy(x - <f32>s * 3, -7));
            path.lineTo(Vector.xy(x + <f32>s * 4, 0));
            path.lineTo(Vector.xy(x - <f32>s * 3, 7));
        }
        this.line.color = kCoral;
        this.line.thickness = 4;
        r.drawPath(path, this.line);
        this.fill.color = kNavy;
        value.draw(r, 0, 7.5, this.fill, this.ink, 0);
        this.fill.color = kPaper;
        this.ink.color = kInk;
        title.draw(r, 0, -24, this.fill, this.ink, 2.5);
        r.restore();
    }

    // A slip of torn paper with its shadow.
    slip(r: Renderer, cx: f32, cy: f32, w: f32, h: f32, color: Color = kPaper): void {
        let path = this.path;
        path.reset();
        paper(path, cx - w * 0.5, cy - h * 0.5 + 3, w, h);
        this.fill.color = kShade;
        r.drawPath(path, this.fill);
        path.reset();
        paper(path, cx - w * 0.5, cy - h * 0.5, w, h);
        this.fill.color = color;
        r.drawPath(path, this.fill);
    }

    // A dotted line from where the finger landed to where it is.
    private drawPull(r: Renderer): void {
        let d = this.finger - this.grab;
        let len = d.length();
        let path = this.path;
        path.reset();
        dot(path, this.grab.x, this.grab.y, 8);
        let n = <i32>(len / 14);
        for (let i = 1; i <= n; i++) {
            let p = this.grab + d * (<f32>i / <f32>(n + 1));
            dot(path, p.x, p.y, 2.6);
        }
        this.fill.color = 0xD9FFF7E2;
        r.drawPath(path, this.fill);
    }

    // One brush stroke from the ball, away from the finger. It bows out and
    // back as the shot will, ends where it is aimed, and dashes of light run along it.
    private drawArrow(r: Renderer): void {
        let length = 70 + this.power * 175;
        let side = Vector.xy(-this.dir.y, this.dir.x);
        let bend = shotBend(this.shot, this.rightFoot) * length * 0.20;
        let start = this.root + this.dir * 24;
        let path = this.path;
        path.reset();
        let body = length - 26;
        let steps = 16;
        // Up the left edge, round the head, down the right one.
        for (let i = 0; i <= steps; i++) {
            let at = body * <f32>i / <f32>steps;
            let e = this.edge(start, side, bend, length, at, -1);
            if (i == 0) {
                path.moveTo(e);
            } else {
                path.lineTo(e);
            }
        }
        let neck = this.along(start, side, bend, length, body);
        let ahead = (this.along(start, side, bend, length, length) - neck).normalized();
        let across = Vector.xy(-ahead.y, ahead.x);
        path.lineTo(neck - across * 25 - ahead * 7);
        path.quadTo(neck - across * 8 + ahead * 16, neck + ahead * 40);
        path.quadTo(neck + across * 8 + ahead * 16, neck + across * 25 - ahead * 7);
        for (let i = steps; i >= 0; i--) {
            path.lineTo(this.edge(start, side, bend, length, body * <f32>i / <f32>steps, 1));
        }
        path.close();
        r.save();
        r.transform(Mat2D.withTranslation(3, 5));
        this.fill.color = kShade;
        r.drawPath(path, this.fill);
        r.restore();
        this.ink.color = kInk;
        this.ink.thickness = 7;
        r.drawPath(path, this.ink);
        this.fill.color = powerColor(this.power);
        r.drawPath(path, this.fill);
        path.reset();
        let march = this.time * 1.5 - Mathf.floor(this.time * 1.5);
        for (let i = 0; i < 4; i++) {
            let a = (<f32>i + march) * body / 4;
            let b = Mathf.min(a + body * 0.11, body);
            if (a > 6 && b - a > 3) {
                path.moveTo(this.along(start, side, bend, length, a));
                path.lineTo(this.along(start, side, bend, length, b));
            }
        }
        this.line.color = 0xCCFFFFFF;
        this.line.thickness = 4;
        r.drawPath(path, this.line);
    }

    // An edge of the stroke: thin at the ball, a little uneven.
    private edge(start: Vector, side: Vector, bend: f32, length: f32, at: f32, hand: f32): Vector {
        let t = at / length;
        let w = 3.5 + 8.5 * t + Mathf.sin(at * 0.21 + hand) * 0.8;
        return this.along(start, side, bend, length, at) + side * (hand * w);
    }

    private along(start: Vector, side: Vector, bend: f32, length: f32, at: f32): Vector {
        let t = at / length;
        return start + this.dir * at + side * (-bend * 4 * t * (1 - t));
    }

    private drawWheel(r: Renderer): void {
        let k = this.k;
        let c = this.wheel;
        r.save();
        r.transform(Mat2D.withTranslation(c.x, c.y));
        r.save();
        r.transform(Mat2D.withTranslation(0, 4 * k));
        this.fill.color = kShade;
        r.drawPath(this.rim, this.fill);
        r.restore();
        this.fill.color = kPaper;
        r.drawPath(this.rim, this.fill);
        for (let i = 0; i < kShots; i++) {
            let on = i == <i32>this.shot;
            let a = this.slice(i);
            let push = on ? (2 + 5 * Mathf.sin(this.pop * Mathf.PI)) * k : 0;
            r.save();
            r.transform(Mat2D.withTranslation(Mathf.cos(a) * push, Mathf.sin(a) * push));
            this.fill.color = on ? kTeal : kPaperLow;
            r.drawPath(this.wedges[i], this.fill);
            r.transform(Mat2D.withTranslation(Mathf.cos(a) * 48 * k, Mathf.sin(a) * 48 * k));
            r.transform(Mat2D.withScale(k, k));
            this.drawIcon(r, <Shot>i, on ? kPaper : kNavy);
            r.restore();
        }
        this.fill.color = kCoral;
        r.drawPath(this.hub, this.fill);
        this.line.color = kPaper;
        this.line.thickness = 2.5 * k;
        r.drawPath(this.hub, this.line);
        r.restore();
        this.name.set(kNames[<i32>this.shot]);
        let w = this.name.width + 26;
        let x = Mathf.min(c.x, this.width - w * 0.5 - 8);
        let y = c.y - 103 * k;
        r.save();
        r.transform(Mat2D.withTranslation(x, y));
        r.transform(Mat2D.withRotation(-0.04));
        this.slip(r, 0, 0, w, 34, kGold);
        this.fill.color = kNavy;
        this.name.draw(r, 0, 8, this.fill, this.ink, 0);
        r.restore();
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
            this.line.thickness = 5.5;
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
        let w = 62 * k;
        let h = 42 * k;
        let x = 16 * k;
        let y = this.height - 42 * k;
        this.slip(r, x + w, y, w * 2 + 12 * k, h + 10 * k);
        let path = this.path;
        path.reset();
        paper(path, x + (this.rightFoot ? w : 0) + 1, y - h * 0.5, w - 2, h);
        this.fill.color = kTeal;
        r.drawPath(path, this.fill);
        for (let i = 0; i < 2; i++) {
            let on = (i == 1) == this.rightFoot;
            this.fill.color = on ? kPaper : 0xFF8B84A0;
            r.save();
            r.transform(Mat2D.withTranslation(x + (<f32>i + 0.5) * w, y));
            r.transform(Mat2D.withScale(k, k));
            (i == 0 ? this.left : this.right).draw(r, 0, 8, this.fill, this.ink, 0);
            r.restore();
        }
        this.fill.color = kPaper;
        this.ink.color = kInk;
        this.foot.draw(r, x + w, y - h * 0.5 - 13 * k, this.fill, this.ink, 2.5);
    }

    // The result as a slanted title: white, a dark blue edge, a colour behind.
    private drawResult(r: Renderer): void {
        let t = clampf(this.resultAge / 0.20, 0, 1);
        let s = 1 + (1 - t) * (1 - t) * 1.3 - Mathf.sin(t * Mathf.PI) * 0.10;
        this.big.set(this.result + "!");
        let size = Mathf.min(1.15, (this.width - 56) / Mathf.max(this.big.width, 1));
        let cx = this.width * 0.5;
        // In a celebration it makes room for the scorer.
        let gone = smooth(clampf((this.resultAge - 1.35) / 0.35, 0, 1)) * (this.cinema > 0 ? <f32>1 : 0);
        let cy = this.height * (0.155 - 0.34 * gone);
        r.save();
        r.transform(Mat2D.withTranslation(cx, cy));
        r.transform(Mat2D.withRotation(-0.085));
        r.transform(Mat2D.withScale(s * size, s * size));
        this.ink.color = kNavy;
        this.fill.color = kNavy;
        this.big.draw(r, 5, 43, this.fill, this.ink, 10);
        this.fill.color = this.resultColor;
        this.ink.color = this.resultColor;
        this.big.draw(r, 4, 40, this.fill, this.ink, 3);
        this.ink.color = kNavy;
        this.fill.color = 0xFFFFFFFF;
        this.big.draw(r, 0, 34, this.fill, this.ink, 4.5);
        r.restore();
        if (t >= 1 && this.detail.length > 0) {
            this.mid.set(this.detail);
            let grow = smooth(clampf((this.resultAge - 0.2) / 0.15, 0, 1));
            r.save();
            r.transform(Mat2D.withTranslation(cx, cy + 74 * size));
            r.transform(Mat2D.withRotation(-0.085));
            r.transform(Mat2D.withScale(grow, 1));
            this.slip(r, 0, 0, this.mid.width + 32, 36);
            this.fill.color = kNavy;
            this.mid.draw(r, 0, 8.5, this.fill, this.ink, 0);
            r.restore();
        }
    }
}

export function smooth(t: f32): f32 {
    return t * t * (3 - 2 * t);
}

// A rectangle torn by hand, clockwise.
function paper(p: Path, x: f32, y: f32, w: f32, h: f32): void {
    let nx = <i32>Mathf.max(w / 9, 3);
    let ny = <i32>Mathf.max(h / 9, 2);
    let k = 0;
    for (let i = 0; i <= nx; i++) {
        let v = Vector.xy(x + w * <f32>i / <f32>nx, y + tear(k++));
        if (i == 0) {
            p.moveTo(v);
        } else {
            p.lineTo(v);
        }
    }
    for (let i = 1; i <= ny; i++) {
        p.lineTo(Vector.xy(x + w + tear(k++), y + h * <f32>i / <f32>ny));
    }
    for (let i = nx - 1; i >= 0; i--) {
        p.lineTo(Vector.xy(x + w * <f32>i / <f32>nx, y + h + tear(k++)));
    }
    for (let i = ny - 1; i > 0; i--) {
        p.lineTo(Vector.xy(x + tear(k++), y + h * <f32>i / <f32>ny));
    }
    p.close();
}

function tear(k: i32): f32 {
    return Mathf.sin(<f32>k * 2.7) * 0.9 + Mathf.sin(<f32>k * 7.3 + 1) * 0.7;
}

export function dot(p: Path, x: f32, y: f32, radius: f32): void {
    for (let i = 0; i < 12; i++) {
        let a = <f32>i * Mathf.PI / 6;
        let v = Vector.xy(x + Mathf.cos(a) * radius, y + Mathf.sin(a) * radius);
        if (i == 0) {
            p.moveTo(v);
        } else {
            p.lineTo(v);
        }
    }
    p.close();
}

export function torn(radius: f32, sides: i32, depth: f32): Path {
    let p = new Path();
    for (let i = 0; i < sides; i++) {
        let a = <f32>i * Mathf.PI * 2 / <f32>sides;
        let r = radius + tear(i) * depth * 0.5;
        let v = Vector.xy(Mathf.cos(a) * r, Mathf.sin(a) * r);
        if (i == 0) {
            p.moveTo(v);
        } else {
            p.lineTo(v);
        }
    }
    p.close();
    return p;
}

export function powerColor(p: f32): Color {
    return p < 0.5 ? Color.lerp(kTeal, kGold, p * 2) : Color.lerp(kGold, kCoral, p * 2 - 1);
}

function box(p: Path, x: f32, y: f32, half: f32): void {
    rect(p, x - half, y - half, half * 2, half * 2);
}

export function rect(p: Path, x: f32, y: f32, w: f32, h: f32): void {
    p.moveTo(Vector.xy(x, y));
    p.lineTo(Vector.xy(x + w, y));
    p.lineTo(Vector.xy(x + w, y + h));
    p.lineTo(Vector.xy(x, y + h));
    p.close();
}

export function polygon(radius: f32, sides: i32): Path {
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
