// The locker: a sheet of paper from below with the shirts, sleeves, tape and
// socks to pick from, while he stands above it and lets himself be turned.
import { Image, ImageFilter, ImageSampler, ImageWrap } from "rive/image";
import { Mat2D } from "rive/mat2d";
import { BlendMode, Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font } from "rive/text";
import { Vector } from "rive/vector";
import { Hud, Label, kCoral, kGold, kInk, kNavy, kPaper, kPaperLow, kTeal, rect, smooth } from "./hud";
import { Kit, Look, kKits, kSleeveNames, kSockNames, kWrapNames } from "./kit";

const kTall: f32 = 312;   // of the sheet
const kLeft: f32 = -84;   // where the choices begin, right of their names
const kWide: f32 = 262;
const kRowY: StaticArray<f32> = [-226, -154, -98, -42];

// What was touched: a row and a place in it.
export enum Rack { none = -1, sheet = -2, done = 100, before = 101, after = 102, shirt = 0, sleeve = 10, wrap = 20, socks = 30 }

export class Locker {
    open: f32 = 0; // 0 away, 1 up
    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private path: Path = new Path();
    badges: Image? = null; // six in a row, as in kKits
    private sampler: ImageSampler = ImageSampler(ImageWrap.clamp, ImageWrap.clamp, ImageFilter.bilinear);
    private title: Label;
    private done: Label;
    private tag: Label;
    who: string = "";      // name and number of the club's man, or a haircut
    private person: Label;
    private rows: Array<Label> = [];
    private names: Array<Array<Label>> = [];

    constructor(font: Font) {
        this.title = new Label(font, 28);
        this.done = new Label(font, 24);
        this.done.set("Done");
        this.tag = new Label(font, 17);
        this.tag.set("Kit");
        this.person = new Label(font, 27);
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
        let titles = ["Sleeves", "Wrist tape", "Socks"];
        let all = [kSleeveNames, kWrapNames, kSockNames];
        for (let i = 0; i < 3; i++) {
            let t = new Label(font, 21);
            t.set(titles[i]);
            this.rows.push(t);
            let list: Array<Label> = [];
            for (let j = 0; j < all[i].length; j++) {
                let l = new Label(font, 21);
                l.set(all[i][j]);
                list.push(l);
            }
            this.names.push(list);
        }
    }

    // On a wide screen the sheet stands to the right of him, not below.
    aside(hud: Hud): bool {
        return hud.width > hud.height * 1.1;
    }

    // How much of the screen the sheet covers from below, in points.
    tall(hud: Hud): f32 {
        return this.aside(hud) ? 0 : (kTall + 46) * hud.k;
    }

    // The middle of its lower edge.
    private foot(hud: Hud): Vector {
        return this.aside(hud) ? Vector.xy(hud.width - 212 * hud.k, hud.height * 0.5 + kTall * 0.5 * hud.k)
            : Vector.xy(hud.width * 0.5, hud.height);
    }

    private door(hud: Hud): Vector {
        return Vector.xy(45 * hud.k, 238 * hud.k);
    }

    // The button that opens it.
    doorAt(hud: Hud, p: Vector): bool {
        let d = p - this.door(hud);
        return Mathf.abs(d.x) < 34 * hud.k && Mathf.abs(d.y) < 36 * hud.k;
    }

    at(hud: Hud, p: Vector): i32 {
        let foot = this.foot(hud);
        let x = (p.x - foot.x) / hud.k;
        let y = (p.y - foot.y) / hud.k;
        if (y < -kTall && y > -kTall - 52 && Mathf.abs(x) < 130) {
            return x < 0 ? Rack.before : Rack.after;
        }
        if (y < -kTall || y > 10 || Mathf.abs(x) > 195) {
            return Rack.none;
        }
        if (y < -kTall + 50) {
            return x > 88 ? Rack.done : Rack.sheet;
        }
        if (Mathf.abs(y - kRowY[0]) < 36) {
            let i = <i32>Mathf.floor((x + 180) / 60);
            return i >= 0 && i < kKits.length ? <i32>Rack.shirt + i : Rack.sheet;
        }
        for (let r = 1; r < 4; r++) {
            if (Mathf.abs(y - kRowY[r]) < 27 && x > kLeft) {
                let n = this.names[r - 1].length;
                return r * 10 + <i32>Mathf.min((x - kLeft) / kWide * <f32>n, <f32>n - 1);
            }
        }
        return Rack.sheet;
    }

    drawDoor(r: Renderer, hud: Hud, ink: Paint, kit: i32): void {
        let c = this.door(hud);
        r.save();
        r.transform(Mat2D.withTranslation(c.x, c.y));
        r.transform(Mat2D.withScale(hud.k, hud.k));
        hud.slip(r, 0, 0, 56, 58, kGold);
        this.shirt(r, kKits[kit], 0, -2);
        this.fill.color = kPaper;
        ink.color = kInk;
        this.tag.draw(r, 0, -35, this.fill, ink, 2.5);
        r.restore();
    }

    draw(r: Renderer, hud: Hud, ink: Paint, kit: i32, look: Look): void {
        if (this.open <= 0) {
            return;
        }
        r.save();
        let foot = this.foot(hud);
        let away = 1 - smooth(this.open);
        r.transform(this.aside(hud) ? Mat2D.withTranslation(foot.x + away * 430 * hud.k, foot.y)
            : Mat2D.withTranslation(foot.x, foot.y + away * (kTall + 20) * hud.k));
        r.transform(Mat2D.withScale(hud.k, hud.k));
        hud.slip(r, 0, -kTall * 0.5 + 10, this.aside(hud) ? 396 : hud.width / hud.k + 20, kTall + 20);
        // Who he is, on a strip above the sheet.
        hud.slip(r, 0, -kTall - 24, 236, 42, kGold);
        this.path.reset();
        for (let s = -1; s <= 1; s += 2) {
            let x = <f32>s * 100;
            this.path.moveTo(Vector.xy(x - <f32>s * 4, -kTall - 33));
            this.path.lineTo(Vector.xy(x + <f32>s * 5, -kTall - 24));
            this.path.lineTo(Vector.xy(x - <f32>s * 4, -kTall - 15));
        }
        this.line.color = kCoral;
        this.line.thickness = 4.5;
        r.drawPath(this.path, this.line);
        this.person.set(this.who);
        this.fill.color = kNavy;
        this.person.draw(r, 0, -kTall - 15, this.fill, ink, 0);
        this.title.set(kKits[kit].name);
        this.fill.color = kNavy;
        this.badge(r, kit, -146, -kTall + 4, 88);
        this.fill.color = kNavy;
        this.title.draw(r, -94 + this.title.width * 0.5, -kTall + 36, this.fill, ink, 0);
        hud.slip(r, 137, -kTall + 28, 82, 36, kCoral);
        this.fill.color = kPaper;
        this.done.draw(r, 137, -kTall + 36, this.fill, ink, 0);
        for (let i = 0; i < kKits.length; i++) {
            let x = -150 + <f32>i * 60;
            if (i == kit) {
                hud.slip(r, x, kRowY[0], 54, 60, kGold);
            }
            this.shirt(r, kKits[i], x, kRowY[0] - 2);
        }
        let on: StaticArray<i32> = [<i32>look.sleeve, <i32>look.wrap, <i32>look.socks];
        for (let i = 0; i < 3; i++) {
            let y = kRowY[i + 1];
            this.fill.color = kNavy;
            this.rows[i].draw(r, -176 + this.rows[i].width * 0.5, y + 7, this.fill, ink, 0);
            let list = this.names[i];
            let w = kWide / <f32>list.length;
            hud.slip(r, kLeft + kWide * 0.5, y, kWide + 6, 44, kPaperLow);
            for (let j = 0; j < list.length; j++) {
                let x = kLeft + (<f32>j + 0.5) * w;
                if (j == on[i]) {
                    hud.slip(r, x, y, w - 4, 38, kTeal);
                }
                this.fill.color = j == on[i] ? kPaper : 0xFF5C5678;
                list[j].draw(r, x, y + 7, this.fill, ink, 0);
            }
        }
        r.restore();
    }

    private badge(r: Renderer, i: i32, x: f32, y: f32, size: f32): void {
        let image = this.badges;
        if (image == null || image.width == 0) {
            return;
        }
        let k = size / <f32>image.height;
        r.save();
        r.transform(Mat2D.withTranslation(x - size * 0.5, y - size * 0.5));
        this.path.reset();
        rect(this.path, 0, 0, size, size);
        r.clipPath(this.path);
        r.transform(Mat2D.withTranslation(-<f32>i * size, 0));
        r.transform(Mat2D.withScale(k, k));
        r.drawImage(image, this.sampler, BlendMode.srcOver, 1);
        r.restore();
    }

    // A small shirt with its shorts.
    private shirt(r: Renderer, kit: Kit, x: f32, y: f32): void {
        r.save();
        r.transform(Mat2D.withTranslation(x, y));
        let p = this.path;
        this.piece(r, [-11, -16, -21, -5, -14, 2, -9, -4], kit.sleeve);
        this.piece(r, [11, -16, 21, -5, 14, 2, 9, -4], kit.sleeve);
        this.piece(r, [-10, 9, 10, 9, 12, 22, 2, 22, 0, 16, -2, 22, -12, 22], kit.shorts);
        this.piece(r, [-11, -17, -5, -18, 0, -13, 5, -18, 11, -17, 11, 10, -11, 10], kit.shirt);
        p.reset();
        p.moveTo(Vector.xy(-5, -18));
        p.lineTo(Vector.xy(0, -13));
        p.lineTo(Vector.xy(5, -18));
        if (kit.pattern == 1) {
            p.moveTo(Vector.xy(-9, -8));
            p.lineTo(Vector.xy(9, 5));
        }
        this.line.color = 0xFF000000 | kit.trim;
        this.line.thickness = 3;
        r.drawPath(p, this.line);
        r.restore();
    }

    private piece(r: Renderer, at: Array<f32>, color: u32): void {
        let p = this.path;
        p.reset();
        for (let i = 0; i < at.length; i += 2) {
            let v = Vector.xy(at[i], at[i + 1]);
            if (i == 0) {
                p.moveTo(v);
            } else {
                p.lineTo(v);
            }
        }
        p.close();
        this.line.color = kInk;
        this.line.thickness = 3;
        r.drawPath(p, this.line);
        this.fill.color = 0xFF000000 | color;
        r.drawPath(p, this.fill);
    }
}
