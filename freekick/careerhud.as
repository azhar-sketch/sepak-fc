// The papers on the desk of a career: pages of torn paper over a room in 3D,
// what is written on them, their buttons, and what those do to the life.
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font, Text, TextOrigin, TextRunStyle, TextSizing } from "rive/text";
import { Vector } from "rive/vector";
import {
    Career, kBoots, kCars, kClubs, kCuts, kFaceKinds, kFinal, kHouses, kRoles, kSemi, kBeards, kCalendar, kSkinTones, kSources, many, money,
} from "./career";
import { odds } from "./filmhud";
import { kGrounds } from "./grounds";
import { Hud, Label, dot, kCoral, kGold, kInk, kNavy, kPaper, kPaperLow, kTeal, rect, smooth } from "./hud";
import { kKits } from "./kit";
import { clampf } from "./physics";
import { kRatings, kRosters } from "./roster";
import { kHomeMen } from "./career";
import { kHairNames } from "./hair";

export enum Page {
    home = 0, news = 1, league = 2, city = 3, phone = 4, me = 5,
    create = 6, keys = 7, shop = 8, press = 9, report = 10, end = 11, sure = 12,
}
// What the rest of the game has to do now.
export enum Order { none = 0, play = 1, train = 2, sign = 3, look = 4, leave = 5, sound = 6 }

const kGrey: Color = 0xFF6E688A;
const kLine: Color = 0x331E2A52;
const kTabs: Array<string> = ["Home", "News", "League", "City", "Phone", "Me"];
const kSubs: Array<string> = ["Table", "Goals", "Matches", "Squad"];
const kDrills: Array<string> = ["Penalties", "Corners", "Free kicks", "1 v 1"];
const kPosts: Array<string> = ["Training", "Match", "Food", "Selfie"];
const kKeys: Array<string> = ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"];
const kFaceNames: Array<string> = ["Oval", "Round", "Square", "Long", "Heart", "Lean"];
const kBeardNames: Array<string> = ["Clean", "Stubble", "Short", "Full", "Goatee", "Moustache", "Boxed"];
const kSkinNames: Array<string> = ["Porcelain", "Peach", "Honey", "Caramel", "Cocoa", "Ebony"];
const kRows: Array<string> = ["Position", "Club", "Number", "Skin", "Hair", "Beard", "Face"];

function goals(n: i32): string { return n.toString() + (n == 1 ? " goal" : " goals"); }

// Lines of text in a column, kept while they are being drawn.
class Column {
    text: Text = new Text();
    high: f32 = 0;
    used: i32 = 0;

    constructor(font: Font, value: string, size: f32, wide: f32) {
        let style = new TextRunStyle(font);
        style.size = size;
        this.text.origin = TextOrigin.top;
        this.text.sizing = TextSizing.autoHeight;
        this.text.maxWidth = wide;
        this.text.append(value, style);
        let b = this.text.bounds();
        this.high = b.v1.y - b.v0.y;
    }
}
class Word {
    used: i32 = 0;
    constructor(public label: Label) {}
}

export class Desk {
    life: Career = new Career();
    page: Page = Page.home;
    back: Page = Page.home;    // from a page without a tab
    sub: i32 = 0;              // of the league
    goods: i32 = 0;            // of the shops
    place: i32 = 0;            // in the city: 0 the street, 1 the mamak, 2 his bed
    drill: i32 = 0;            // to train
    pick: i32 = 0;             // the offer that was taken
    editing: bool = false;     // his looks, and not a new man
    scroll: f32 = 0;
    dirty: bool = false;       // something has changed that should be kept
    order: Order = Order.none;
    seed: u32 = 1;
    held: i32 = -1;            // the button under the finger
    age: f32 = 0;              // of the page
    private told: string = "";
    private toldAge: f32 = 9;

    private font: Font;
    private bold: Font;
    private words: Map<string, Word> = new Map<string, Word>();
    private columns: Map<string, Column> = new Map<string, Column>();
    private frame: i32 = 0;
    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private path: Path = new Path();
    private spots: Array<f32> = [];
    private ids: Array<i32> = [];
    // The layout: units, where the paper begins and ends, and the pen.
    private k: f32 = 1;
    private left: f32 = 0;
    private tall: f32 = 844;
    private top: f32 = 340;
    private low: f32 = 780;
    private y: f32 = 0;
    private long: f32 = 0;     // of what is on the page
    private clipped: bool = false;

    constructor(font: Font, bold: Font) {
        this.font = font;
        this.bold = bold;
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
    }

    // ---- Writing ----

    private say(r: Renderer, value: string, x: f32, y: f32, size: f32, color: Color, bold: bool = false, most: f32 = 999, side: i32 = 0, edge: f32 = 0): f32 {
        if (value.length == 0) {
            return 0;
        }
        let key = (bold ? "b" : "n") + size.toString() + value;
        let w: Word;
        if (this.words.has(key)) {
            w = this.words.get(key);
        } else {
            w = new Word(new Label(bold ? this.bold : this.font, size));
            w.label.set(value);
            this.words.set(key, w);
        }
        w.used = this.frame;
        let k = Mathf.min(1, most / Mathf.max(w.label.width, 1));
        let wide = w.label.width * k;
        r.save();
        r.transform(Mat2D.withTranslation(x - <f32>side * wide * 0.5, y));
        r.transform(Mat2D.withScale(k, k));
        this.fill.color = color;
        this.line.color = kInk;
        w.label.draw(r, 0, 0, this.fill, this.line, edge);
        r.restore();
        return wide;
    }

    // A paragraph from its top left corner; returns how high it is.
    private tell(r: Renderer, value: string, x: f32, y: f32, size: f32, wide: f32, color: Color): f32 {
        let key = size.toString() + "/" + wide.toString() + "/" + value;
        let c: Column;
        if (this.columns.has(key)) {
            c = this.columns.get(key);
        } else {
            c = new Column(this.font, value, size, wide);
            this.columns.set(key, c);
        }
        c.used = this.frame;
        r.save();
        r.transform(Mat2D.withTranslation(x, y));
        this.fill.color = color;
        c.text.draw(r, this.fill);
        r.restore();
        return c.high;
    }

    private forget(): void {
        if (this.frame % 240 != 0) {
            return;
        }
        let k = this.words.keys();
        for (let i = 0; i < k.length; i++) {
            if (this.words.get(k[i]).used < this.frame - 200) {
                this.words.delete(k[i]);
            }
        }
        let c = this.columns.keys();
        for (let i = 0; i < c.length; i++) {
            if (this.columns.get(c[i]).used < this.frame - 200) {
                this.columns.delete(c[i]);
            }
        }
    }

    private box(r: Renderer, x: f32, y: f32, w: f32, h: f32, color: Color): void { // from its corner
        this.path.reset();
        rect(this.path, x, y, w, h);
        this.fill.color = color;
        r.drawPath(this.path, this.fill);
    }

    private rule(r: Renderer, y: f32): void { this.box(r, 20, y, 350, 1.5, kLine); }

    private spot(id: i32, x: f32, y: f32, w: f32, h: f32): void { // from its corner
        if (this.clipped) {
            let b = Mathf.min(y + h, this.low);
            y = Mathf.max(y, this.top);
            h = b - y;
            if (h < 8) {
                return;
            }
        }
        this.ids.push(id);
        this.spots.push(x);
        this.spots.push(y);
        this.spots.push(w);
        this.spots.push(h);
    }

    // What is under a point of the screen, or -1.
    at(p: Vector): i32 {
        let x = (p.x - this.left) / this.k;
        let y = p.y / this.k;
        for (let i = this.ids.length - 1; i >= 0; i--) {
            let j = i * 4;
            if (x >= this.spots[j] && x <= this.spots[j] + this.spots[j + 2] && y >= this.spots[j + 1] && y <= this.spots[j + 1] + this.spots[j + 3]) {
                return this.ids[i];
            }
        }
        return -1;
    }

    // The finger drags the paper.
    drag(by: f32): void {
        this.scroll = clampf(this.scroll - by / this.k, 0, Mathf.max(0, this.long - (this.low - this.top)));
    }

    go(p: Page): void {
        this.page = p;
        this.place = 0;
        this.scroll = 0;
        this.age = 0;
        this.long = 0;
    }

    private button(r: Renderer, h: Hud, id: i32, text: string, x: f32, y: f32, w: f32, tall: f32, color: Color, size: f32 = 22, ink: Color = kPaper, bold: bool = false): void {
        let down = this.held == id ? <f32>2 : 0;
        h.slip(r, x + w * 0.5, y + tall * 0.5 + down, w, tall, color);
        this.say(r, text, x + w * 0.5, y + tall * 0.5 + size * (bold ? <f32>0.36 : 0.30) + down, size, ink, bold, w - 14);
        this.spot(id, x - 3, y - 4, w + 6, tall + 8);
    }

    private meter(r: Renderer, x: f32, y: f32, w: f32, part: f32, color: Color, back: Color = 0x33FFFFFF): void {
        this.box(r, x, y, w, 8, back);
        this.box(r, x, y, w * clampf(part, 0.02, 1), 8, color);
    }

    // ---- Little drawings ----

    // 0 a cone, 1 a ball in a net, 2 food, 3 a cup, 4 a boot, 5 a shirt, 6 a key, 7 a car, 8 a bed, 9 a bag of money.
    private icon(r: Renderer, h: Hud, i: i32, x: f32, y: f32, s: f32): void {
        r.save();
        r.transform(Mat2D.withTranslation(x, y));
        r.transform(Mat2D.withScale(s, s));
        let p = this.path;
        switch (i) {
            case 0: {
                this.shape(r, [0, -13, 9, 9, -9, 9], kCoral);
                this.shape(r, [-3.4, -4.5, 3.4, -4.5, 5.4, 0.5, -5.4, 0.5], kPaper);
                this.box(r, -13, 9, 26, 4, 0xFFB93A22);
                break;
            }
            case 1: {
                this.box(r, -14, -11, 28, 2.6, kPaper);
                this.box(r, -14, -11, 2.6, 22, kPaper);
                this.box(r, 11.4, -11, 2.6, 22, kPaper);
                for (let j = 0; j < 4; j++) {
                    this.box(r, -7.5 + <f32>j * 5, -9, 1, 20, 0x88FFFFFF);
                    this.box(r, -12, -5 + <f32>j * 5, 24, 1, 0x88FFFFFF);
                }
                p.reset();
                dot(p, 3, 4, 6);
                this.fill.color = kPaper;
                r.drawPath(p, this.fill);
                p.reset();
                dot(p, 3, 4, 2.4);
                this.fill.color = kNavy;
                r.drawPath(p, this.fill);
                break;
            }
            case 2: {
                p.reset();
                dot(p, -3, 4, 9.5);
                this.fill.color = kPaper;
                r.drawPath(p, this.fill);
                p.reset();
                dot(p, -3, 4, 6.8);
                this.fill.color = 0xFFE7B25A;
                r.drawPath(p, this.fill);
                this.shape(r, [6, -12, 14, -12, 13, 2, 7, 2], 0xFFC97A3E);
                this.box(r, 6, -13, 8, 3, 0xFFF6E3C0);
                break;
            }
            case 3: {
                this.shape(r, [-9, -12, 9, -12, 7, -2, 2, 2, 2, 7, 7, 11, -7, 11, -2, 7, -2, 2, -7, -2], kGold);
                this.box(r, -6, -9, 3, 7, 0x88FFFFFF);
                break;
            }
            case 4: {
                this.shape(r, [-11, -9, -3, -8, 2, -1, 12, 2, 13, 7, -11, 7], 0xFF000000 | <u32>(this.life.boots == 3 ? 0xF7C23C : 0x2FC9C0));
                this.box(r, -11, 7, 24, 2.4, kNavy);
                for (let j = 0; j < 4; j++) {
                    this.box(r, -9 + <f32>j * 6, 9.4, 2.4, 3, kNavy);
                }
                break;
            }
            case 5: r.transform(Mat2D.withScale(0.72, 0.72)); h.locker.shirt(r, kKits[this.life.club], 0, -2); break;
            case 6: {
                this.shape(r, [-13, 0, 0, -12, 13, 0, 10, 0, 10, 11, -10, 11, -10, 0], kCoral);
                this.box(r, -3, 2, 6, 9, kPaper);
                break;
            }
            case 7: {
                this.shape(r, [-14, 1, -9, 0, -5, -7, 6, -7, 10, 0, 14, 2, 14, 7, -14, 7], kCoral);
                this.shape(r, [-6, 0, -3.6, -5, 5, -5, 7.6, 0], 0xFFBFE4F2);
                p.reset();
                dot(p, -8, 7, 4);
                dot(p, 8, 7, 4);
                this.fill.color = kNavy;
                r.drawPath(p, this.fill);
                break;
            }
            case 8: {
                this.box(r, -13, -8, 3, 17, 0xFF8A5A34);
                this.box(r, -10, 0, 23, 6, kTeal);
                this.box(r, -10, -4, 8, 4, kPaper);
                this.box(r, 11, 0, 2.6, 9, 0xFF8A5A34);
                break;
            }
            default: {
                p.reset();
                dot(p, 0, 3, 9);
                this.fill.color = kGold;
                r.drawPath(p, this.fill);
                this.shape(r, [-4, -11, 4, -11, 2.6, -5, -2.6, -5], kGold);
                this.say(r, "RM", 0, 6.6, 10, kNavy, true);
                break;
            }
        }
        r.restore();
    }

    private shape(r: Renderer, v: Array<f32>, color: Color): void {
        let p = this.path;
        p.reset();
        p.moveTo(Vector.xy(v[0], v[1]));
        for (let i = 2; i < v.length; i += 2) {
            p.lineTo(Vector.xy(v[i], v[i + 1]));
        }
        p.close();
        this.fill.color = color;
        r.drawPath(p, this.fill);
    }

    // ---- The whole thing ----

    advance(dt: f32): void {
        this.age += dt;
        this.toldAge += dt;
        if (this.life.note.length > 0) {
            this.told = this.life.note;
            this.toldAge = 0;
            this.life.note = "";
        }
    }

    draw(r: Renderer, h: Hud): void {
        this.frame++;
        this.forget();
        this.ids = [];
        this.spots = [];
        let wide = h.width > h.height;
        this.k = Mathf.min(h.width / 390, h.height / (wide ? <f32>600 : 640));
        this.tall = h.height / this.k;
        this.left = wide ? Mathf.min(h.width * 0.012, 90) : (h.width - 390 * this.k) * 0.5;
        let page = this.page;
        let tabs = page <= Page.me;
        this.low = this.tall - (tabs ? <f32>72 : 14);
        this.top = wide ? (page == Page.create || page == Page.keys ? <f32>16 : 92)
            : page == Page.create ? this.tall - 446 : page == Page.keys ? this.tall - 300 : page == Page.sure || page == Page.press ? this.tall * 0.52 : Mathf.max(this.tall * 0.42, 250);
        if (!tabs && !wide && this.long > 0) { // no more paper than is written on
            this.top = Mathf.max(this.top, this.low - this.long);
        }
        r.save();
        r.transform(Mat2D.withTranslation(this.left, 0));
        r.transform(Mat2D.withScale(this.k, this.k));
        if (wide) { // a dark strip for it to lie on
            this.box(r, -this.left / this.k - 2, 0, 386 + this.left / this.k, this.tall, kNavy);
        }
        // The paper comes up from below.
        let up = 1 - smooth(clampf(this.age / 0.22, 0, 1));
        if (page != Page.create && page != Page.keys) {
            this.head(r, h);
        }
        r.save();
        r.transform(Mat2D.withTranslation(0, up * 40));
        let mid = (this.top + this.low) * 0.5;
        h.slip(r, 195, mid, 374, this.low - this.top + 16, kPaper);
        this.path.reset();
        rect(this.path, 6, this.top, 378, this.low - this.top);
        r.clipPath(this.path);
        this.clipped = true;
        this.y = this.top + 8 - this.scroll;
        let from = this.y;
        switch (page) {
            case Page.home: this.home(r, h); break;
            case Page.news: this.papers(r, h); break;
            case Page.league: this.league(r, h); break;
            case Page.city: this.city(r, h); break;
            case Page.phone: this.phone(r, h); break;
            case Page.me: this.me(r, h); break;
            case Page.create: this.create(r, h); break;
            case Page.keys: this.keys(r, h); break;
            case Page.shop: this.shop(r, h); break;
            case Page.press: this.press(r, h); break;
            case Page.report: this.report(r, h); break;
            case Page.end: this.finale(r, h); break;
            default: this.sure(r, h); break;
        }
        this.clipped = false;
        this.long = this.y - from + 16;
        r.restore();
        this.drag(0);
        let room = this.low - this.top;
        if (this.long > room + 4) { // how far down the page is
            let part = room / this.long;
            this.box(r, 377, this.top + 4 + (room - 8) * (this.scroll / this.long), 4, (room - 8) * part, 0x661E2A52);
        }
        if (tabs) {
            this.bar(r, h);
        }
        if (this.toldAge < 2.4) {
            let u = smooth(clampf(this.toldAge / 0.2, 0, 1)) * smooth(clampf((2.4 - this.toldAge) / 0.3, 0, 1));
            r.save();
            r.transform(Mat2D.withTranslation(0, (1 - u) * -160));
            h.slip(r, 195, 118, 340, 40, kGold);
            this.say(r, this.told, 195, 125, 21, kNavy, false, 318);
            r.restore();
        }
        r.restore();
    }

    // Who he is, how good, how tired and how rich.
    private head(r: Renderer, h: Hud): void {
        let c = this.life;
        h.slip(r, 195, 44, 374, 70, kNavy);
        h.locker.badge(r, c.club, 38, 44, 46);
        this.say(r, c.name, 68, 36, 27, kPaper, true, 150, -1);
        this.say(r, "Season " + c.season.toString() + "  Week " + <string>(Mathf.min(<f32>(c.week + 1), <f32>kCalendar.length) as i32).toString(), 68, 54, 16, 0xFFB9BCD8, false, 150, -1);
        this.meter(r, 68, 62, 150, <f32>c.energy / 100, c.energy > 50 ? kTeal : c.energy > 25 ? kGold : kCoral);
        this.say(r, "OVR", 246, 30, 14, 0xFFB9BCD8, true);
        this.say(r, c.power.toString(), 246, 62, 38, kGold, true);
        this.say(r, money(c.cash), 370, 37, 23, kPaper, true, 96, 1);
        this.say(r, many(c.fans) + " fans", 370, 58, 16, 0xFFB9BCD8, false, 96, 1);
    }

    private bar(r: Renderer, h: Hud): void {
        let y = this.tall - 36;
        h.slip(r, 195, y, 374, 48, kNavy);
        for (let i = 0; i < 6; i++) {
            let x = 8 + 62.3 * (<f32>i + 0.5);
            let on = <i32>this.page == i;
            if (on) {
                h.slip(r, x, y, 58, 38, kCoral);
            }
            this.say(r, kTabs[i], x, y + 7, 20, on ? kPaper : 0xFFC9CBE2, false, 54);
            let news = i == 4 ? this.life.offers.length : i == 0 && !this.life.asked ? 1 : 0;
            if (news > 0) {
                this.path.reset();
                dot(this.path, x + 24, y - 17, 8);
                this.fill.color = kGold;
                r.drawPath(this.path, this.fill);
                this.say(r, news.toString(), x + 24, y - 12.5, 13, kNavy, true);
            }
            this.spot(1 + i, x - 31, y - 26, 62, 56);
        }
    }

    // A title, and the pen goes on under it.
    private title(r: Renderer, text: string, more: string = ""): void {
        this.say(r, text, 22, this.y + 22, 25, kNavy, true, 230, -1);
        this.say(r, more, 368, this.y + 21, 17, kGrey, false, 200, 1);
        this.y += 34;
    }

    // ---- Home ----

    private home(r: Renderer, h: Hud): void {
        let c = this.life;
        let f = c.next;
        if (f == null) {
            this.title(r, "A WEEK OFF", "Out of the cup");
            this.y += this.tell(r, "The others play for the cup this week. Put your feet up: a week without a match brings some of your strength back.", 22, this.y, 18, 346, kNavy) + 12;
            this.button(r, h, 12, "NEXT WEEK", 60, this.y, 270, 54, kCoral, 32, kPaper, true);
            this.y += 72;
        } else {
            let away = f.away == c.club;
            let foe = f.other(c.club);
            this.title(r, f.round == kSemi ? "CUP SEMI-FINAL" : f.round == kFinal ? "THE CUP FINAL" : "LEAGUE ROUND " + (f.round + 1).toString(), (away ? "Away, " : "Home, ") + kGrounds[f.home].name);
            let y = this.y + 34;
            h.locker.badge(r, c.club, 66, y, 72);
            h.locker.badge(r, foe, 324, y, 72);
            this.say(r, c.clubName(c.club), 66, y + 54, 18, kNavy, false, 108);
            this.say(r, c.clubName(foe), 324, y + 54, 18, kNavy, false, 108);
            this.say(r, "VS", 195, y + 2, 34, kCoral, true);
            this.say(r, this.nth(c.place) + "  v  " + this.nth(c.order.indexOf(foe) + 1), 195, y + 24, 17, kGrey);
            let p = odds(kRatings[c.club], kRatings[foe]);
            let x: f32 = 108;
            let colors: Array<Color> = [kTeal, 0xFFD9CDAE, kCoral];
            for (let i = 0; i < 3; i++) {
                let part = 174 * <f32>p[i] / 100;
                this.box(r, x, y + 34, part - 2, 20, colors[i]);
                this.say(r, part > 22 ? p[i].toString() + "%" : "", x + part * 0.5, y + 49.5, 15, i == 1 ? kNavy : kPaper);
                x += part;
            }
            this.y += 104;
            let fit = c.hurt == 0 && c.energy >= 15;
            if (fit) {
                this.button(r, h, 10, "PLAY", 20, this.y, 232, 56, kCoral, 38, kPaper, true);
                this.button(r, h, 11, "Skip it", 264, this.y + 4, 106, 48, kNavy, 23);
            } else {
                this.button(r, h, 11, "WATCH FROM THE STANDS", 20, this.y, 350, 52, kNavy, 25, kPaper, true);
                this.say(r, c.hurt > 0 ? "He is injured this week" : "Too tired to play. Rest in the city", 195, this.y + 70, 18, kCoral);
                this.y += 18;
            }
            this.y += 72;
        }
        if (!c.asked) {
            h.slip(r, 195, this.y + 20, 350, 40, kGold);
            this.say(r, "The press wants a word", 34, this.y + 27, 21, kNavy, false, 240, -1);
            this.say(r, "Answer", 356, this.y + 27, 21, 0xFFB03A22, false, 90, 1);
            this.spot(13, 20, this.y - 2, 350, 46);
            this.y += 52;
        }
        if (c.offers.length > 0) {
            h.slip(r, 195, this.y + 20, 350, 40, kTeal);
            this.say(r, c.offers.length == 1 ? "A club has made an offer" : c.offers.length.toString() + " clubs have made offers", 34, this.y + 27, 21, kPaper, false, 250, -1);
            this.say(r, "Phone", 356, this.y + 27, 21, kGold, false, 90, 1);
            this.spot(5, 20, this.y - 2, 350, 46);
            this.y += 52;
        }
        this.pair(r, "Coach's trust", c.trust.toString() + "%", "Contract", "RM" + c.wage.toString() + "K a week, " + c.years.toString() + (c.years == 1 ? " year" : " years"));
        this.pair(r, "This season", goals(c.goals) + " in " + c.apps.toString(), "Form", c.form.length > 0 ? c.form.slice(<i32>Mathf.max(0, <f32>(c.form.length - 5))) : "-");
        if (c.news.length > 0) {
            this.story(r, 0, false);
        }
    }

    private nth(n: i32): string { return n.toString() + (n == 1 ? "st" : n == 2 ? "nd" : n == 3 ? "rd" : "th"); }

    // Two facts side by side.
    private pair(r: Renderer, a: string, av: string, b: string, bv: string): void {
        this.rule(r, this.y);
        this.say(r, a, 22, this.y + 19, 15, kGrey, false, 160, -1);
        this.say(r, av, 22, this.y + 40, 21, kNavy, false, 164, -1);
        this.say(r, b, 200, this.y + 19, 15, kGrey, false, 160, -1);
        this.say(r, bv, 200, this.y + 40, 21, kNavy, false, 168, -1);
        this.y += 50;
    }

    // ---- The papers ----

    private when(w: i32): string { return w / 100 == this.life.season ? "Week " + (w % 100 + 1).toString() : "Season " + (w / 100).toString(); }

    private story(r: Renderer, i: i32, whole: bool): void {
        let s = this.life.news[i];
        let from = kSources[s.source];
        this.rule(r, this.y);
        let y = this.y + 10;
        this.box(r, 20, y, 5, 16, 0xFF000000 | from.color);
        this.say(r, from.name, 32, y + 13, 16, 0xFF000000 | from.color, false, 130, -1);
        this.say(r, "sure " + from.sure.toString() + "%   " + this.when(s.week), 368, y + 13, 14, kGrey, false, 150, 1);
        let high = this.tell(r, s.head, 20, y + 18, 22, whole ? <f32>348 : 348, kNavy);
        y += 20 + high;
        if (whole) {
            y += this.tell(r, s.body, 20, y, 17, 348, 0xFF4A4668) + 4;
        } else {
            this.spot(2, 14, this.y, 360, high + 30);
        }
        this.y = y + 8;
    }

    private papers(r: Renderer, h: Hud): void {
        this.title(r, "NEWS", "What the town talks about");
        for (let i = 0; i < this.life.news.length; i++) {
            this.story(r, i, true);
        }
    }

    // ---- The league ----

    private league(r: Renderer, h: Hud): void {
        for (let i = 0; i < 4; i++) {
            let x = 20 + <f32>i * 88.5;
            this.button(r, h, 20 + i, kSubs[i], x, this.y + 2, 84, 32, i == this.sub ? kTeal : kPaperLow, 19, i == this.sub ? kPaper : kNavy);
        }
        this.y += 46;
        if (this.sub == 0) {
            this.table(r, h);
        } else if (this.sub == 1) {
            this.scorers(r, h);
        } else if (this.sub == 2) {
            this.matches(r, h);
        } else {
            this.squad(r, h);
        }
    }

    private table(r: Renderer, h: Hud): void {
        let c = this.life;
        let heads: Array<string> = ["P", "W", "D", "L", "+/-", "Pts"];
        for (let i = 0; i < 6; i++) {
            this.say(r, heads[i], this.columnX(i), this.y + 12, 15, kGrey);
        }
        this.y += 20;
        let order = c.order;
        for (let i = 0; i < kClubs; i++) {
            let k = order[i];
            let t = k * 5;
            let y = this.y;
            if (k == c.club) {
                this.box(r, 14, y, 362, 36, 0x44FFC93C);
            }
            this.say(r, (i + 1).toString(), 26, y + 25, 21, i == 0 ? kTeal : kNavy, true);
            h.locker.badge(r, k, 52, y + 18, 28);
            this.say(r, c.clubName(k), 72, y + 25, 21, kNavy, false, 106, -1);
            let w = c.table[t];
            let d = c.table[t + 1];
            let l = c.table[t + 2];
            let m = c.margin(k);
            let v: Array<string> = [(w + d + l).toString(), w.toString(), d.toString(), l.toString(), (m > 0 ? "+" : "") + m.toString(), c.points(k).toString()];
            for (let j = 0; j < 6; j++) {
                this.say(r, v[j], this.columnX(j), y + 25, j == 5 ? 23 : 19, kNavy, j == 5);
            }
            this.y += 37;
        }
        if (c.results.length > 0) {
            this.y += 8;
            this.title(r, "LAST ROUND");
            for (let i = 0; i < c.results.length; i++) {
                let v = c.results[i].split("^");
                this.score(r, h, <i32>parseInt(v[0]), <i32>parseInt(v[1]), v[2] + " - " + v[3]);
            }
        }
    }
    private columnX(i: i32): f32 { return i < 4 ? 196 + <f32>i * 30 : i == 4 ? 318 : 356; }

    private score(r: Renderer, h: Hud, a: i32, b: i32, text: string): void {
        this.rule(r, this.y);
        let y = this.y + 18;
        this.say(r, this.life.clubName(a), 128, y + 6, 19, kNavy, false, 104, 1);
        h.locker.badge(r, a, 146, y, 26);
        this.say(r, text, 195, y + 7, 22, kNavy, true, 64);
        h.locker.badge(r, b, 244, y, 26);
        this.say(r, this.life.clubName(b), 262, y + 6, 19, kNavy, false, 104, -1);
        this.y += 36;
    }

    private scorers(r: Renderer, h: Hud): void {
        let c = this.life;
        this.title(r, "MOST GOALS", "League and cup");
        let top = c.scorers(12);
        if (top.length == 0) {
            this.y += this.tell(r, "Nobody has scored yet. Be the first.", 22, this.y, 19, 340, kNavy) + 10;
        }
        for (let i = 0; i < top.length; i++) {
            let y = this.y;
            let who = top[i];
            if (who < 0) {
                this.box(r, 14, y, 362, 32, 0x44FFC93C);
            }
            this.say(r, (i + 1).toString(), 28, y + 23, 20, i == 0 ? kTeal : kNavy, true);
            h.locker.badge(r, who < 0 ? c.club : who / 11, 58, y + 16, 26);
            this.say(r, c.nameOf(who), 80, y + 23, 21, kNavy, false, 220, -1);
            this.say(r, c.goalsOf(who).toString(), 354, y + 24, 24, kNavy, true, 60, 1);
            this.y += 33;
        }
    }

    private matches(r: Renderer, h: Hud): void {
        let c = this.life;
        this.title(r, "THE SEASON", "Twelve weeks");
        for (let w = 0; w < kCalendar.length; w++) {
            let y = this.y;
            let f = c.fixture(w);
            let gone = w < c.week;
            if (w == c.week) {
                this.box(r, 14, y, 362, 34, 0x44FFC93C);
            }
            let ink = gone ? kGrey : kNavy;
            this.say(r, (w + 1).toString(), 28, y + 24, 19, ink, true);
            let cup = kCalendar[w] >= kSemi;
            if (cup) {
                this.icon(r, h, 3, 54, y + 17, 0.8);
            }
            if (f == null) {
                this.say(r, cup ? (kCalendar[w] == kFinal ? "Cup final" : "Cup semi-final") + (c.cupRun < 0 ? ", without you" : ", if you get there") : "No match", 74, y + 24, 19, ink, false, 280, -1);
            } else {
                let foe = f.other(c.club);
                h.locker.badge(r, foe, cup ? 84 : 58, y + 17, 26);
                this.say(r, c.clubName(foe), cup ? 104 : 80, y + 24, 20, ink, false, 170, -1);
                this.say(r, gone ? "Played" : f.home == c.club ? "Home" : "Away", 354, y + 24, 18, ink, false, 80, 1);
            }
            this.y += 35;
        }
    }

    private squad(r: Renderer, h: Hud): void {
        let c = this.life;
        this.title(r, c.clubName(c.club).toUpperCase(), "Team rating " + kRatings[c.club].toString());
        let places: Array<string> = ["GK", "LB", "CB", "CB", "RB", "CM", "CM", "CM", "LW", "ST", "RW"];
        let men = kRosters[c.club];
        for (let i = 0; i < 11; i++) {
            let y = this.y;
            let mine = i == c.slot;
            if (mine) {
                this.box(r, 14, y, 362, 31, 0x44FFC93C);
            }
            this.say(r, places[i], 34, y + 22, 18, kTeal, true);
            this.say(r, (mine ? c.number : men.length > 0 ? men[i].number : i + 1).toString(), 74, y + 22, 20, kNavy, true);
            this.say(r, mine ? c.name : men.length > 0 ? men[i].name : kHomeMen[i], 98, y + 22, 21, kNavy, false, 200, -1);
            let g = mine ? c.goals : c.scored[c.club * 11 + i];
            this.say(r, g > 0 ? goals(g) : "", 360, y + 22, 17, kGrey, false, 80, 1);
            this.y += 32;
        }
    }

    // ---- The city ----

    private card(r: Renderer, h: Hud, id: i32, art: i32, name: string, note: string, can: bool, act: string): void {
        this.rule(r, this.y);
        let y = this.y + 6;
        h.slip(r, 44, y + 23, 46, 44, kNavy);
        this.icon(r, h, art, 44, y + 23, 1.2);
        this.say(r, name, 78, y + 20, 22, kNavy, false, 190, -1);
        this.say(r, note, 78, y + 39, 15.5, kGrey, false, 200, -1);
        this.button(r, h, can ? id : -1, act, 288, y + 6, 82, 34, can ? kCoral : 0xFFCDC2A6, 19, can ? kPaper : kGrey);
        this.y += 58;
    }

    private city(r: Renderer, h: Hud): void {
        let c = this.life;
        this.title(r, "TRAINING", c.hurt > 0 ? "Injured, no training" : (2 - c.trained).toString() + " left this week, energy -12");
        for (let i = 0; i < 4; i++) {
            this.button(r, h, c.canTrain ? 30 + i : -1, kDrills[i], 20 + <f32>(i % 2) * 177, this.y + <f32><i32>(i / 2) * 46, 172, 38, c.canTrain ? kTeal : 0xFFCDC2A6, 21, c.canTrain ? kPaper : kGrey);
        }
        this.y += 100;
        this.card(r, h, 34, 8, kHouses[c.house].name, c.rested ? "Slept well this week" : "Sleep in, energy +" + (18 + kHouses[c.house].good / 2).toString(), !c.rested, "Rest");
        this.card(r, h, 35, 2, "Mamak corner", c.ate ? "Full until next week" : "Roti canai, energy +12", !c.ate, "Eat");
        this.card(r, h, 38, 4, "Boot shop", "On his feet: " + kBoots[c.boots].name, true, "Look");
        this.card(r, h, 37, 7, "Showroom", c.car > 0 ? "He drives: " + kCars[c.car].name : "He walks to training", true, "Look");
        this.card(r, h, 36, 6, "Property", "Better beds, more energy each week", true, "Look");
    }

    private shop(r: Renderer, h: Hud): void {
        let c = this.life;
        let list = c.shop(this.goods);
        this.title(r, this.goods == 0 ? "PROPERTY" : this.goods == 1 ? "SHOWROOM" : "BOOT SHOP", "You have " + money(c.cash));
        let has = c.has(this.goods);
        for (let i = 1; i < list.length; i++) {
            let t = list[i];
            let mine = i == has;
            let old = i < has;
            this.rule(r, this.y);
            let y = this.y + 6;
            this.say(r, t.name, 22, y + 20, 23, old ? kGrey : kNavy, false, 230, -1);
            this.say(r, t.note, 22, y + 39, 16, kGrey, false, 240, -1);
            let can = !mine && !old && c.cash >= t.cost * 10;
            this.button(r, h, can ? 40 + i : -1, mine ? "Yours" : old ? "Sold" : money(t.cost * 10), 276, y + 6, 94, 34, mine ? kTeal : can ? kCoral : 0xFFCDC2A6, 20, mine || can ? kPaper : kGrey);
            this.y += 56;
        }
        this.y += 6;
        this.button(r, h, 49, "Back", 130, this.y, 130, 40, kNavy, 22);
        this.y += 50;
    }

    // ---- His phone ----

    private phone(r: Renderer, h: Hud): void {
        let c = this.life;
        if (c.offers.length > 0) {
            this.title(r, "SHAH, YOUR AGENT", "Offers go cold after a while");
            for (let i = 0; i < c.offers.length; i++) {
                let o = c.offers[i];
                this.rule(r, this.y);
                let y = this.y + 6;
                h.locker.badge(r, o.club, 46, y + 26, 50);
                this.say(r, c.clubName(o.club) + (o.club == c.club ? ", again" : ""), 80, y + 19, 22, kNavy, false, 170, -1);
                this.say(r, "RM" + o.wage.toString() + "K a week, " + o.years.toString() + " years", 80, y + 40, 18, kTeal, false, 220, -1);
                this.say(r, "Rating " + kRatings[o.club].toString(), 368, y + 19, 16, kGrey, false, 90, 1);
                this.button(r, h, 60 + i, "Sign", 80, y + 52, 86, 34, kCoral, 20);
                this.button(r, h, 65 + i, "Ask for more", 174, y + 52, 110, 34, kNavy, 19);
                this.button(r, h, 70 + i, "No", 292, y + 52, 76, 34, kPaperLow, 20, kNavy);
                this.y += 102;
            }
        }
        this.title(r, "INSTABOLA", many(c.fans) + " followers");
        if (c.posted) {
            this.say(r, "You have posted this week", 22, this.y + 14, 17, kGrey, false, 300, -1);
            this.y += 28;
        } else {
            for (let i = 0; i < 4; i++) {
                this.button(r, h, 50 + i, kPosts[i], 20 + <f32>i * 88.5, this.y, 84, 34, kTeal, 19);
            }
            this.y += 46;
        }
        for (let i = 0; i < c.feed.length; i++) {
            let p = c.feed[i];
            this.rule(r, this.y);
            let y = this.y + 8;
            let tint: Array<Color> = [0xFF2E7D5B, 0xFF1F9A94, 0xFF8A5A34, 0xFF2C3560, 0xFFB03A22, 0xFF1E2A52, 0xFF3A6FC4, 0xFF6B4A86];
            this.box(r, 20, y, 74, 74, tint[p.art % 8]);
            this.icon(r, h, p.art, 57, y + 37, 1.9);
            this.say(r, "@" + p.who, 104, y + 14, 17, kTeal, false, 180, -1);
            this.say(r, this.when(p.week), 368, y + 14, 14, kGrey, false, 80, 1);
            let high = this.tell(r, p.text, 104, y + 18, 18, 264, kNavy);
            this.heart(r, 111, y + Mathf.max(high + 32, 64));
            this.say(r, many(p.likes), 122, y + Mathf.max(high + 37, 69), 16, kGrey, false, 100, -1);
            this.y += Mathf.max(high + 50, 90);
        }
    }

    private heart(r: Renderer, x: f32, y: f32): void {
        let p = this.path;
        p.reset();
        dot(p, x - 3, y - 2, 3.6);
        dot(p, x + 3, y - 2, 3.6);
        this.fill.color = kCoral;
        r.drawPath(p, this.fill);
        this.shape(r, [x - 6.2, y, x + 6.2, y, x, y + 7], kCoral);
    }

    // ---- Himself ----

    private me(r: Renderer, h: Hud): void {
        let c = this.life;
        this.title(r, c.number.toString() + "  " + c.name.toUpperCase(), kRoles[c.role] + ", " + c.age.toString());
        let whole = c.ovr / 10;
        let most = c.pot / 10;
        this.say(r, "OVR " + whole.toString() + " of " + most.toString(), 22, this.y + 12, 17, kNavy, false, 120, -1);
        this.meter(r, 140, this.y + 4, 228, <f32>(whole - 40) / <f32>(most - 40), kTeal, kLine);
        this.y += 24;
        this.pair(r, "Worth", money(c.worth * 10), "Wage", "RM" + c.wage.toString() + "K a week");
        this.pair(r, "Goals", c.allGoals.toString() + " in " + c.allApps.toString() + " matches", "For his country", c.caps.toString() + (c.caps == 1 ? " cap" : " caps"));
        this.pair(r, "Leagues and cups", c.leagues.toString() + " and " + c.cups.toString(), "Awards", c.awards.toString());
        this.pair(r, "Home", kHouses[c.house].name, "Car and boots", kCars[c.car].name + ", " + kBoots[c.boots].name);
        this.y += 4;
        this.button(r, h, 160, "Change his looks", 20, this.y, 172, 40, kTeal, 20);
        this.button(r, h, 161, "Main menu", 198, this.y, 172, 40, kNavy, 20);
        this.y += 50;
        this.button(r, h, 170, h.sound ? "Sound is on" : "Sound is off", 20, this.y, 172, 36, kPaperLow, 18, kNavy);
        this.button(r, h, 162, "End this career", 198, this.y, 172, 36, kPaperLow, 18, 0xFFB03A22);
        this.y += 44;
    }

    private sure(r: Renderer, h: Hud): void {
        this.title(r, "END THIS CAREER?");
        this.y += this.tell(r, "Everything " + this.life.name + " has done will be gone for good, and you begin again with a new man.", 22, this.y, 20, 346, kNavy) + 18;
        this.button(r, h, 164, "No, play on", 20, this.y, 200, 48, kTeal, 24);
        this.button(r, h, 163, "Yes, end it", 230, this.y, 140, 48, kCoral, 22);
        this.y += 60;
    }

    // ---- A new man ----

    private value(row: i32): string {
        let c = this.life;
        switch (row) {
            case 0: return kRoles[c.role];
            case 1: return c.clubName(c.club) + "  " + kRatings[c.club].toString();
            case 2: return c.number.toString();
            case 3: return kSkinNames[c.skin];
            case 4: return kHairNames[<i32>kCuts[c.hair]];
            case 5: return kBeardNames[c.beard];
            default: return kFaceNames[c.face];
        }
    }

    private turn(row: i32, by: i32): void {
        let c = this.life;
        switch (row) {
            case 0: c.role = (c.role + by + 3) % 3; break;
            case 1: c.club = (c.club + by + kClubs) % kClubs; break;
            case 2: c.number = (c.number - 1 + by + 99) % 99 + 1; break;
            case 3: c.skin = (c.skin + by + kSkinTones.length) % kSkinTones.length; break;
            case 4: c.hair = (c.hair + by + kCuts.length) % kCuts.length; break;
            case 5: c.beard = (c.beard + by + kBeards.length) % kBeards.length; break;
            default: c.face = (c.face + by + kFaceKinds.length) % kFaceKinds.length; break;
        }
    }

    private create(r: Renderer, h: Hud): void {
        this.title(r, this.editing ? "HIS LOOKS" : "A NEW CAREER", this.editing ? "" : "18 years old, OVR 62");
        h.slip(r, 195, this.y + 17, 350, 36, kPaperLow);
        this.say(r, "Name", 32, this.y + 24, 18, kGrey, false, 80, -1);
        this.say(r, this.life.name.length > 0 ? this.life.name : "Tap to write", 230, this.y + 25, 23, this.life.name.length > 0 ? kNavy : kCoral, false, 220);
        this.spot(121, 20, this.y - 2, 350, 40);
        this.y += 44;
        for (let i = this.editing ? 2 : 0; i < 7; i++) {
            let y = this.y + 17;
            this.say(r, kRows[i], 32, y + 7, 18, kGrey, false, 90, -1);
            this.say(r, this.value(i), 230, y + 7, 22, kNavy, false, 180);
            for (let s = 0; s < 2; s++) {
                let x: f32 = s == 0 ? 126 : 334;
                let to: f32 = s == 0 ? -1 : 1;
                h.slip(r, x, y, 40, 34, this.held == 100 + i * 2 + s ? kGold : kPaperLow);
                this.shape(r, s == 1 ? [x - 5, y - 8, x + 7, y, x - 5, y + 8] : [x + 5, y - 8, x + 5, y + 8, x - 7, y], kCoral);
                this.spot(100 + i * 2 + s, x - 28, y - 20, 56, 40);
            }
            this.y += 40;
        }
        this.y += 6;
        if (this.editing) {
            this.button(r, h, 122, "DONE", 90, this.y, 210, 50, kCoral, 32, kPaper, true);
        } else {
            this.button(r, h, 122, "Back", 20, this.y + 3, 96, 44, kNavy, 22);
            this.button(r, h, 120, "SIGN FOR " + this.life.clubName(this.life.club).toUpperCase(), 126, this.y, 244, 50, kCoral, 28, kPaper, true);
        }
        this.y += 54;
    }

    private keys(r: Renderer, h: Hud): void {
        let name = this.life.name;
        h.slip(r, 195, this.y + 20, 340, 42, 0xFFFFFFFF);
        let w = this.say(r, name, 195, this.y + 29, 27, kNavy, false, 310);
        if (h.time % 1 < 0.5) {
            this.box(r, 197 + w * 0.5, this.y + 6, 2, 28, kCoral);
        }
        this.y += 52;
        for (let i = 0; i < 3; i++) {
            let row = kKeys[i];
            let x = 195 - <f32>row.length * 18;
            for (let j = 0; j < row.length; j++) {
                let code = row.charCodeAt(j);
                this.button(r, h, 130 + code, row.charAt(j), x + <f32>j * 36 + 2, this.y, 32, 44, kPaperLow, 24, kNavy);
            }
            this.y += 52;
        }
        this.button(r, h, 251, "Delete", 20, this.y, 92, 44, kNavy, 21);
        this.button(r, h, 130 + 32, "Space", 120, this.y, 130, 44, kPaperLow, 21, kNavy);
        this.button(r, h, 252, "Done", 258, this.y, 112, 44, kCoral, 24);
        this.y += 50;
    }

    private type(code: i32): void {
        let n = this.life.name;
        if (n.length >= 12 || (code == 32 && (n.length == 0 || n.endsWith(" ")))) {
            return;
        }
        let c = String.fromCharCode(code);
        this.life.name = n + (n.length == 0 || n.endsWith(" ") ? c : c.toLowerCase());
    }

    // ---- After a match ----

    private report(r: Renderer, h: Hud): void {
        let c = this.life;
        let us = c.lastUs;
        let them = c.lastThem;
        this.title(r, c.lastWon == 1 ? "THROUGH ON PENALTIES" : c.lastWon == 2 ? "OUT ON PENALTIES" : us > them ? "A WIN" : us < them ? "A DEFEAT" : "A DRAW", c.lastRating > 0 ? "Rating " + c.stars : "He did not play");
        let y = this.y + 30;
        h.locker.badge(r, c.club, 76, y, 70);
        h.locker.badge(r, c.lastOther, 314, y, 70);
        this.say(r, us.toString() + " - " + them.toString(), 195, y + 18, 54, kNavy, true, 140);
        this.y += 76;
        if (c.lastRating > 0) {
            this.pair(r, "His goals", c.lastMine.toString(), "OVR now", (c.ovr / 10).toString() + "." + (c.ovr % 10).toString());
        }
        this.pair(r, "Wage paid", "RM" + c.wage.toString() + "K", "Coach's trust", c.trust.toString() + "%");
        for (let i = 1; i < c.results.length; i++) {
            let v = c.results[i].split("^");
            this.score(r, h, <i32>parseInt(v[0]), <i32>parseInt(v[1]), v[2] + " - " + v[3]);
        }
        this.y += 10;
        this.button(r, h, 90, "CONTINUE", 60, this.y, 270, 52, kCoral, 32, kPaper, true);
        this.y += 60;
    }

    private press(r: Renderer, h: Hud): void {
        let q = this.life.ask;
        this.title(r, "PRESS CONFERENCE");
        this.y += this.tell(r, "\"" + q.text + "\"", 22, this.y, 23, 346, kNavy) + 14;
        for (let i = 0; i < 3; i++) {
            this.button(r, h, 80 + i, q.answers[i].text, 20, this.y, 350, 46, i == 0 ? kTeal : i == 1 ? kNavy : kCoral, 20);
            this.y += 54;
        }
    }

    private finale(r: Renderer, h: Hud): void {
        let c = this.life;
        let s = c.end;
        if (s == null) {
            return;
        }
        this.title(r, "SEASON " + c.season.toString() + " IS OVER", "You came " + this.nth(s.place));
        this.fact(r, h, s.champion, "League champion", c.clubName(s.champion));
        this.fact(r, h, s.cup, "Cup winner", c.clubName(s.cup));
        this.fact(r, h, -1, "Golden boot", s.boot + ", " + s.bootGoals.toString());
        this.fact(r, h, -1, "Player of the season", s.best);
        this.pair(r, "Your season", goals(s.goals) + " in " + s.apps.toString(), "OVR", (s.grew >= 0 ? "+" : "-") + (abs(s.grew) / 10).toString() + "." + (abs(s.grew) % 10).toString());
        if (s.prizes.length > 0) {
            this.title(r, "FOR YOUR SHELF");
            for (let i = 0; i < s.prizes.length; i++) {
                this.icon(r, h, 3, 38, this.y + 12, 0.9);
                this.say(r, s.prizes[i], 60, this.y + 19, 21, kTeal, false, 300, -1);
                this.y += 32;
            }
        }
        this.y += 10;
        if (!s.farewell) {
            this.button(r, h, 91, "NEXT SEASON", 60, this.y, 270, 52, kCoral, 32, kPaper, true);
        } else {
            this.y += this.tell(r, "He is " + c.age.toString() + " and his knees have had enough. " + c.allGoals.toString() + " goals. What a life.", 22, this.y, 20, 346, kNavy) + 10;
            this.button(r, h, 92, "HANG UP THE BOOTS", 40, this.y, 310, 52, kCoral, 30, kPaper, true);
        }
        this.y += 60;
    }

    private fact(r: Renderer, h: Hud, club: i32, what: string, who: string): void {
        this.rule(r, this.y);
        if (club >= 0) {
            h.locker.badge(r, club, 40, this.y + 19, 30);
        } else {
            this.icon(r, h, what == "Golden boot" ? 4 : 5, 40, this.y + 19, 0.9);
        }
        this.say(r, what, 64, this.y + 25, 17, kGrey, false, 140, -1);
        this.say(r, who, 368, this.y + 26, 22, kNavy, false, 160, 1);
        this.y += 38;
    }

    // ---- What the buttons do ----

    tap(id: i32): void {
        let c = this.life;
        this.dirty = true;
        if (id < 0) {
            this.dirty = false;
        } else if (id >= 1 && id <= 6) {
            this.go(<Page>(id - 1));
            this.dirty = false;
        } else if (id == 10) {
            this.order = Order.play;
        } else if (id == 11) {
            c.sim();
            this.go(Page.report);
        } else if (id == 12) {
            c.rest();
            this.go(c.end != null ? Page.end : Page.home);
        } else if (id == 13) {
            this.go(Page.press);
        } else if (id >= 20 && id < 24) {
            this.sub = id - 20;
            this.scroll = 0;
        } else if (id >= 30 && id < 34) {
            this.drill = id - 30;
            this.order = Order.train;
        } else if (id == 34) {
            c.sleep();
            this.place = 2;
        } else if (id == 35) {
            c.eat();
            this.place = 1;
        } else if (id >= 36 && id < 39) {
            this.goods = id - 36;
            this.go(Page.shop);
        } else if (id == 49) {
            this.go(Page.city);
        } else if (id > 40 && id < 49) {
            if (c.buy(this.goods, id - 40)) {
                this.order = Order.look;
            }
        } else if (id >= 50 && id < 54) {
            c.post(id - 50);
        } else if (id >= 60 && id < 65) {
            this.pick = id - 60;
            this.order = Order.sign;
        } else if (id >= 65 && id < 70) {
            c.bargain(id - 65);
        } else if (id >= 70 && id < 75) {
            c.offers.splice(id - 70, 1);
        } else if (id >= 80 && id < 83) {
            c.answer(id - 80);
            this.go(Page.home);
        } else if (id == 90) {
            this.go(c.end != null ? Page.end : c.asked ? Page.home : Page.press);
        } else if (id == 91) {
            c.anew();
            this.go(Page.home);
        } else if (id == 92 || id == 163) {
            c.retire();
            this.order = Order.leave;
        } else if (id >= 100 && id < 114) {
            this.turn((id - 100) / 2, id % 2 == 0 ? -1 : 1);
            this.order = Order.look;
        } else if (id == 120) {
            c.start(c.name, c.club, this.seed);
            this.order = Order.sign;
            this.go(Page.home);
        } else if (id == 121) {
            this.go(Page.keys);
        } else if (id == 122) {
            if (this.editing) {
                this.editing = false;
                this.go(Page.me);
            } else {
                this.order = Order.leave;
            }
        } else if (id == 251) {
            c.name = c.name.slice(0, <i32>Mathf.max(0, <f32>(c.name.length - 1)));
        } else if (id == 252) {
            c.name = c.name.trim();
            this.go(Page.create);
        } else if (id == 160) {
            this.editing = true;
            this.go(Page.create);
        } else if (id == 161) {
            this.order = Order.leave;
        } else if (id == 162) {
            this.go(Page.sure);
        } else if (id == 164) {
            this.go(Page.me);
        } else if (id == 170) {
            this.order = Order.sound;
        } else if (id >= 130 && id < 251) {
            this.type(id - 130);
        }
    }
}
