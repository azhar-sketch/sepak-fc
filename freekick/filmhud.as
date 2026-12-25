// What is written over the films, the screen before a match with its buttons,
// and the contract, which is signed with a finger.
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font } from "rive/text";
import { Vector } from "rive/vector";
import { Day, Deal, Film, Reel } from "./film";
import { Game } from "./game";
import { kGrounds } from "./grounds";
import { Hud, Label, kCoral, kGold, kInk, kNavy, kPaper, kPaperLow, kTeal, rect, smooth } from "./hud";
import { kKits } from "./kit";
import { clampf } from "./physics";
import { kBosses, kRatings } from "./roster";

// Buttons.
export enum Tap { none = 0, skip = 1, go = 2, wipe = 3, paper = 4, kit = 10, rival = 11, sheets = 12, start = 13, career = 14 }

export const kCup: string = "SEPAK FC CUP";
const kGrey: Color = 0xFF8A86A0;

// How a club did since the game was opened.
export class Record {
    form: string = "";   // W, D or L for each match, the latest last
    goals: i32 = 0;

    add(us: i32, them: i32): void {
        this.form += us > them ? "W" : us < them ? "L" : "D";
        this.goals += us;
    }
}

// Out of a hundred: to win, and to draw.
export function odds(ours: i32, theirs: i32): StaticArray<i32> {
    let win = <i32>clampf(39 + <f32>(ours - theirs) * 2.2, 8, 70);
    return [win, 26, 74 - win];
}

export class FilmHud {
    event: string = kCup;      // what is played for
    career: string = "MY CAREER";
    records: Array<Record> = [];
    private font: Font;
    private bold: Font;
    private labels: Array<Label> = [];
    private heavy: Array<bool> = [];
    private used: i32 = 0;
    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private path: Path = new Path();
    private spots: Array<f32> = [];    // x, y, half width and half height of each button
    private taps: Array<Tap> = [];
    // The name on the contract: points, and where a line begins.
    private inkX: Array<f32> = [];
    private inkY: Array<f32> = [];
    private inkUp: Array<bool> = [];
    private written: f32 = 0;
    private writing: bool = false;
    private page: Vector = Vector.xy(0, 0);

    constructor(font: Font, bold: Font) {
        this.font = font;
        this.bold = bold;
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
        for (let i = 0; i < kKits.length; i++) {
            this.records.push(new Record());
        }
    }

    // ---- Writing ----

    // The next line of text; the same ones come in the same order every frame.
    private take(value: string, size: f32, bold: bool): Label {
        let i = this.used++;
        if (i >= this.labels.length) {
            this.labels.push(new Label(bold ? this.bold : this.font, size));
            this.heavy.push(bold);
        } else if (this.heavy[i] != bold || this.labels[i].style.size != size) {
            this.labels[i] = new Label(bold ? this.bold : this.font, size);
            this.heavy[i] = bold;
        }
        let l = this.labels[i];
        l.set(value);
        return l;
    }

    // Centred on x, or with `side` -1 from x on, 1 up to x; no wider than `most`.
    private say(r: Renderer, value: string, x: f32, y: f32, size: f32, color: Color, bold: bool = false, most: f32 = 999, side: i32 = 0, edge: f32 = 0): f32 {
        let l = this.take(value, size, bold);
        let k = Mathf.min(1, most / Mathf.max(l.width, 1));
        let w = l.width * k;
        r.save();
        r.transform(Mat2D.withTranslation(x - <f32>side * w * 0.5, y));
        r.transform(Mat2D.withScale(k, k));
        this.fill.color = color;
        this.line.color = kInk;
        l.draw(r, 0, 0, this.fill, this.line, edge);
        r.restore();
        return w;
    }

    private box(r: Renderer, x: f32, y: f32, w: f32, h: f32, color: Color): void { // about its middle
        this.path.reset();
        rect(this.path, x - w * 0.5, y - h * 0.5, w, h);
        this.fill.color = color;
        r.drawPath(this.path, this.fill);
    }

    private spot(tap: Tap, x: f32, y: f32, w: f32, h: f32): void {
        this.taps.push(tap);
        this.spots.push(x);
        this.spots.push(y);
        this.spots.push(w * 0.5);
        this.spots.push(h * 0.5);
    }

    // Which button is under a point; the last one drawn is on top.
    at(p: Vector): Tap {
        for (let i = this.taps.length - 1; i >= 0; i--) {
            if (Mathf.abs(p.x - this.spots[i * 4]) <= this.spots[i * 4 + 2] && Mathf.abs(p.y - this.spots[i * 4 + 1]) <= this.spots[i * 4 + 3]) {
                return this.taps[i];
            }
        }
        return Tap.none;
    }

    // ---- The contract ----

    clear(): void {
        this.inkX = [];
        this.inkY = [];
        this.inkUp = [];
        this.written = 0;
        this.writing = false;
    }

    press(p: Vector): void {
        this.writing = true;
        this.dot(p, true);
    }

    drag(p: Vector): void {
        if (this.writing && this.at(p) == Tap.paper) {
            let n = this.inkX.length - 1;
            let d = n >= 0 ? p - this.page - Vector.xy(this.inkX[n], this.inkY[n]) : Vector.xy(9, 9);
            if (d.length() > 2) {
                this.written += this.inkUp.length > 0 ? d.length() : 0;
                this.dot(p, false);
            }
        }
    }

    lift(): void { this.writing = false; }

    private dot(p: Vector, up: bool): void {
        this.inkX.push(p.x - this.page.x);
        this.inkY.push(p.y - this.page.y);
        this.inkUp.push(up);
    }

    get named(): bool { return this.written > 60; }

    // ---- Before a match ----

    drawHub(r: Renderer, h: Hud, g: Game): void {
        this.begin();
        let k = h.k;
        let w = h.width / k;
        let tall = h.height / k;
        let mid = w * 0.5;
        r.save();
        r.transform(Mat2D.withScale(k, k));
        let ours = g.view.kits[0];
        let theirs = g.view.kits[1];
        let ground = kGrounds[ours];
        // The cup, and where it is played for.
        h.slip(r, mid, 45, Mathf.min(w - 24, 366), 42, kNavy);
        this.cup(r, mid - Mathf.min(w - 24, 366) * 0.5 + 24, 45);
        this.say(r, this.event, mid + 10, 55, 27, kGold, true);
        h.slip(r, mid - 92, 113, 172, 36);
        this.say(r, ground.name, mid - 92, 112, 19, kNavy, false, 156);
        this.say(r, ground.town, mid - 92, 126, 13, 0xFF5C5678, false, 156);
        h.slip(r, mid - 92, 158, 172, 42, kTeal);
        this.say(r, this.career, mid - 92, 167, 25, kPaper, true, 156);
        this.spot(Tap.career, mid - 92, 158, 178, 48);
        let wide = w > tall * 1.1;
        let out: f32 = wide ? Mathf.min(mid * 0.62, 330) : 118;
        let high: f32 = wide ? tall * 0.42 : 238;
        for (let s = 0; s < 2; s++) {
            let to: f32 = s == 0 ? -1 : 1;
            let club = s == 0 ? ours : theirs;
            let x = mid + to * out;
            h.locker.badge(r, club, x, high, 104);
            h.slip(r, x + 38, high + 40, 36, 25, kNavy);
            this.say(r, kRatings[club].toString(), x + 38, high + 49, 25, kGold, true);
            this.say(r, kKits[club].name, x, high + 77, 26, kPaper, true, 150, 0, 3);
            this.form(r, this.records[club].form, x, high + 95);
        }
        // Shirts, the line-ups, the odds and the way in.
        let low = tall - 116;
        this.shirt(r, h, Tap.kit, "Your team", ours, mid - Mathf.min(mid - 48, 147), low - 50);
        this.shirt(r, h, Tap.rival, "Opponent", theirs, mid + Mathf.min(mid - 48, 147), low - 50);
        this.lineUp(r, h, g, mid, low - 54);
        this.chances(r, mid, low + 8, Mathf.min(w - 40, 350), ours, theirs);
        let beat = 1 + 0.018 * Mathf.sin(h.time * 3.2);
        r.save();
        r.transform(Mat2D.withTranslation(mid, tall - 56));
        r.transform(Mat2D.withScale(beat, beat));
        h.slip(r, 0, 0, 268, 62, kCoral);
        this.say(r, "KICK OFF", 0, 14, 42, kPaper, true, 250, 0, 3);
        r.restore();
        this.spot(Tap.start, mid, tall - 56, 280, 70);
        r.restore();
    }

    private begin(): void {
        this.used = 0;
        this.taps = [];
        this.spots = [];
    }

    // Buttons are laid out in units of the controls' size.
    under(h: Hud, p: Vector): Tap { return this.at(p * (1 / h.k)); }

    private shirt(r: Renderer, h: Hud, tap: Tap, title: string, kit: i32, x: f32, y: f32): void {
        h.slip(r, x, y, 78, 82, kPaper);
        r.save();
        r.transform(Mat2D.withTranslation(x, y));
        r.transform(Mat2D.withScale(1.35, 1.35));
        h.locker.shirt(r, kKits[kit], 0, -2);
        r.restore();
        this.say(r, title, x, y - 47, 17, kPaper, false, 90, 0, 2.5);
        // An arrow, for there is more.
        this.path.reset();
        this.path.moveTo(Vector.xy(x + 27, y + 22));
        this.path.lineTo(Vector.xy(x + 33, y + 28));
        this.path.lineTo(Vector.xy(x + 27, y + 34));
        this.line.color = kCoral;
        this.line.thickness = 4;
        r.drawPath(this.path, this.line);
        this.spot(tap, x, y - 6, 90, 104);
    }

    private lineUp(r: Renderer, h: Hud, g: Game, x: f32, y: f32): void {
        let w: f32 = 172;
        h.slip(r, x, y + 8, w, 74, kNavy);
        for (let s = 0; s < 2; s++) {
            let to: f32 = s == 0 ? -1 : 1;
            let kit = g.view.kit(s);
            this.box(r, x + to * w * 0.25, y - 4, w * 0.5 - 7, 40, 0xFF000000 | kit.shirt);
            let n = s == 0 ? g.view.mine : 11 + 7;
            let p = g.view.player(n);
            let ink = kit.shirt == 0x7CC6F2 ? kNavy : 0xFFFFFFFF;
            let number = <i32>g.view.actors[n].number;
            this.say(r, number.toString(), x + to * w * 0.25, y + 2, 21, ink, true, 70);
            this.say(r, p != null ? p.name : s == 0 ? "You" : "Captain", x + to * w * 0.25, y + 13, 14, ink, false, 74);
        }
        h.slip(r, x, y - 5, 28, 22, kGold);
        this.say(r, "VS", x, y + 2, 18, kNavy, true);
        this.say(r, "LINE-UP", x, y + 37, 22, kPaper, true);
        this.spot(Tap.sheets, x, y + 6, w, 80);
    }

    private chances(r: Renderer, x: f32, y: f32, w: f32, ours: i32, theirs: i32): void {
        let p = odds(kRatings[ours], kRatings[theirs]);
        let from = x - w * 0.5;
        let names: Array<string> = ["Win ", "Draw ", "Lose "];
        let colors: Array<Color> = [kTeal, kPaperLow, kCoral];
        for (let i = 0; i < 3; i++) {
            let part = w * <f32>p[i] / 100;
            this.box(r, from + part * 0.5, y, part - 3, 24, colors[i]);
            this.say(r, (part < 58 ? "" : names[i]) + p[i].toString() + "%", from + part * 0.5, y + 6, 17, i == 1 ? kNavy : kPaper, false, part - 6);
            from += part;
        }
    }

    // The last five, or dashes for those not yet played.
    private form(r: Renderer, all: string, x: f32, y: f32): void {
        for (let i = 0; i < 5; i++) {
            let at = all.length - 5 + i;
            let c = at >= 0 ? all.charAt(at) : "-";
            let color = c == "W" ? kTeal : c == "L" ? kCoral : c == "D" ? kGrey : 0xD91E2A52;
            let cx = x + (<f32>i - 2) * 19;
            this.box(r, cx, y, 17, 17, color);
            this.say(r, c, cx, y + 6, 17, kPaper, true);
        }
    }

    private cup(r: Renderer, x: f32, y: f32): void {
        let p = this.path;
        p.reset();
        p.moveTo(Vector.xy(x - 9, y - 11));
        p.lineTo(Vector.xy(x + 9, y - 11));
        p.quadTo(Vector.xy(x + 9, y + 2), Vector.xy(x + 2, y + 4));
        p.lineTo(Vector.xy(x + 2, y + 8));
        p.lineTo(Vector.xy(x + 7, y + 12));
        p.lineTo(Vector.xy(x - 7, y + 12));
        p.lineTo(Vector.xy(x - 2, y + 8));
        p.lineTo(Vector.xy(x - 2, y + 4));
        p.quadTo(Vector.xy(x - 9, y + 2), Vector.xy(x - 9, y - 11));
        p.close();
        this.fill.color = kGold;
        r.drawPath(p, this.fill);
        p.reset();
        for (let s: f32 = -1; s < 2; s += 2) {
            p.moveTo(Vector.xy(x + s * 9, y - 8));
            p.quadTo(Vector.xy(x + s * 16, y - 6), Vector.xy(x + s * 6, y + 1));
        }
        this.line.color = kGold;
        this.line.thickness = 2.4;
        r.drawPath(p, this.line);
    }

    // ---- Over the films ----

    draw(r: Renderer, h: Hud, f: Film): void {
        this.begin();
        if (!f.on) {
            return;
        }
        if (f.reel == Reel.day && f.shot >= Day.ours && f.shot <= Day.both) {
            this.tags(r, h, f);
        }
        if (f.reel == Reel.deal && (f.shot == Deal.sign || f.shot == Deal.again)) {
            this.autograph(r, f);
        }
        if (f.reel == Reel.deal && f.shot == Deal.tifo) {
            this.banner(r, f);
        }
        if (f.gone > 0) {
            this.box(r, h.width * 0.5, h.height * 0.5, h.width + 4, h.height + 4, <u32>(f.gone * 255) << 24 | 0x0B0813);
        }
        let k = h.k;
        r.save();
        r.transform(Mat2D.withScale(k, k));
        let w = h.width / k;
        let tall = h.height / k;
        if (f.reel == Reel.day) {
            this.overDay(r, h, f, w, tall);
        } else {
            this.overDeal(r, h, f, w, tall);
        }
        // Out of it all.
        h.slip(r, w - 44, 38, 68, 32);
        this.say(r, "Skip", w - 52, 45, 21, kNavy);
        this.path.reset();
        for (let i = 0; i < 2; i++) {
            let x = w - 30 + <f32>i * 7;
            this.path.moveTo(Vector.xy(x, 32));
            this.path.lineTo(Vector.xy(x + 5, 38));
            this.path.lineTo(Vector.xy(x, 44));
        }
        this.line.color = kCoral;
        this.line.thickness = 3;
        r.drawPath(this.path, this.line);
        this.spot(Tap.skip, w - 44, 38, 88, 60);
        r.restore();
    }

    // A small plate in the corner: a badge and two lines.
    private plate(r: Renderer, h: Hud, club: i32, small: string, big: string): void {
        let l = this.take(big, 27, true);
        let over = this.take(small, 15, false);
        let w = Mathf.min(Mathf.max(l.width, over.width), 190) + 66;
        h.slip(r, 12 + w * 0.5, 42, w, 46, kNavy);
        h.locker.badge(r, club, 38, 42, 42);
        this.say(r, small, 64, 34, 15, kGold, false, 190, -1);
        this.say(r, big, 64, 56, 27, kPaper, true, 190, -1);
    }

    private overDay(r: Renderer, h: Hud, f: Film, w: f32, tall: f32): void {
        let g = f.game;
        let ours = g.view.kits[0];
        let theirs = g.view.kits[1];
        let mid = w * 0.5;
        if (f.shot <= Day.low) {
            this.plate(r, h, ours, this.event == kCup ? "FINAL" : this.event, kKits[ours].name.toUpperCase());
        } else if (f.shot == Day.tunnel) {
            this.plate(r, h, ours, f.ground.name, kKits[ours].name.toUpperCase());
        } else if (f.shot == Day.title) {
            // A dark band comes in from the left.
            let t = smooth(clampf((f.age - 0.3) / 0.5, 0, 1));
            let y: f32 = 214;
            r.save();
            r.transform(Mat2D.withTranslation((t - 1) * (w + 60), 0));
            this.path.reset();
            this.path.moveTo(Vector.xy(-60, y - 104));
            this.path.lineTo(Vector.xy(w + 60, y - 120));
            this.path.lineTo(Vector.xy(w + 60, y + 112));
            this.path.lineTo(Vector.xy(-60, y + 128));
            this.path.close();
            this.fill.color = 0xE6161C3C;
            r.drawPath(this.path, this.fill);
            this.line.color = kCoral;
            this.line.thickness = 5;
            r.drawPath(this.path, this.line);
            this.say(r, this.event, mid, y - 68, 38, kGold, true);
            this.say(r, f.ground.name + ", " + f.ground.town, mid, y - 44, 20, kPaper, false, w - 40);
            h.locker.badge(r, ours, mid - 104, y + 18, 96);
            h.locker.badge(r, theirs, mid + 104, y + 18, 96);
            this.say(r, "VS", mid, y + 36, 52, kCoral, true);
            this.say(r, kKits[ours].name.toUpperCase(), mid - 104, y + 92, 25, kPaper, true, 160);
            this.say(r, kKits[theirs].name.toUpperCase(), mid + 104, y + 92, 25, kPaper, true, 160);
            r.restore();
        } else {
            this.sheet(r, h, f, w, tall);
        }
    }

    // The card over the board: whose it is, how they stand and who leads them.
    private sheet(r: Renderer, h: Hud, f: Film, w: f32, tall: f32): void {
        let g = f.game;
        let mid = w * 0.5;
        let both = f.shot == Day.both;
        let wide = Mathf.min(w - 24, 420);
        this.box(r, mid - 38, 38, wide - 84, 34, kCoral);
        this.say(r, this.event, mid - 38, 48, 26, kPaper, true);
        for (let s = 0; s < 2; s++) {
            if (!both && s != (f.shot == Day.ours ? 0 : 1)) {
                continue;
            }
            let club = g.view.kits[s];
            let y: f32 = both && s == 1 ? 152 : 98;
            h.slip(r, mid, y, wide, both ? 48 : 62);
            let x = mid - wide * 0.5;
            h.locker.badge(r, club, x + 34, y, both ? 44 : 58);
            let name = this.say(r, kKits[club].name.toUpperCase(), x + 70, y + (both ? <f32>9 : 2), both ? 26 : 30, kNavy, true, 190, -1);
            this.box(r, x + 70 + name + 40, y + (both ? <f32>0 : -8), 58, 22, 0xFF000000 | kKits[club].shirt);
            this.say(r, "4-3-3", x + 70 + name + 40, y + (both ? <f32>8 : 0), 22, club == 2 ? kNavy : kPaper, true);
            if (!both) {
                this.say(r, "Manager  " + kBosses[club].name, x + 70, y + 23, 19, 0xFF5C5678, false, 220, -1);
            }
        }
    }

    // Everybody's number and name at his feet.
    private tags(r: Renderer, h: Hud, f: Film): void {
        let v = f.game.view;
        let both = f.shot == Day.both;
        let k = h.k * (both ? <f32>0.82 : 1);
        for (let i = 0; i < 22; i++) {
            if (!v.seen[i]) {
                continue;
            }
            let at = clampf((f.age - 0.55 - <f32>(i % 11) * 0.09) / 0.2, 0, 1);
            if (both) {
                at = 1;
            }
            if (at <= 0) {
                continue;
            }
            let a = v.actors[i];
            let to: f32 = both || i < 11 ? 1 : -1;
            let p = f.camera.project(Vector.xyz(a.x, 0.05, a.z + to * 0.55));
            let real = v.player(i);
            let name = real != null ? real.name : i == v.mine ? "You" : "";
            let mine = i == v.mine;
            let club = v.kits[i / 11];
            r.save();
            r.transform(Mat2D.withTranslation(p.x, p.y + 10 * k));
            r.transform(Mat2D.withScale(k, k * at));
            let l = this.take(name, 16, false);
            let w = name.length > 0 ? Mathf.min(l.width, 76) + 8 : 0;
            let all = w + 21;
            this.box(r, 0, 1.5, all + 2, 19, 0x66120D1C);
            this.box(r, -all * 0.5 + 10.5, 0, 21, 18, club == 2 ? kNavy : club == 0 ? kTeal : i % 11 == 0 ? kInk : 0xFF000000 | kKits[club].shirt);
            this.say(r, (<i32>a.number).toString(), -all * 0.5 + 10.5, 6, 17, kPaper, true);
            if (w > 0) {
                this.box(r, 10.5, 0, w, 18, mine ? kGold : kPaper);
                this.say(r, name, 10.5, 5, 16, kNavy, false, 76);
            }
            r.restore();
        }
    }

    private overDeal(r: Renderer, h: Hud, f: Film, w: f32, tall: f32): void {
        let mid = w * 0.5;
        let name = f.star != null ? f.star!.name : "You";
        let club = kKits[f.club].name;
        if (f.shot == Deal.locker) {
            this.plate(r, h, f.from, "LEAVES", kKits[f.from].name.toUpperCase());
            let t = smooth(clampf((f.age - 0.7) / 0.45, 0, 1));
            let y = tall - 142 + (1 - t) * 320;
            let old = this.records[f.from];
            let cw = Mathf.min(w - 24, 366);
            h.slip(r, mid, y, cw, 244, kNavy);
            this.say(r, "END OF AN ERA", mid, y - 78, 42, kGold, true);
            this.say(r, kKits[f.from].name, mid, y - 54, 21, 0xFFB9C6E8);
            let won = 0;
            for (let i = 0; i < old.form.length; i++) {
                won += old.form.charAt(i) == "W" ? 1 : 0;
            }
            let numbers: Array<i32> = [old.form.length, won, old.goals];
            let words: Array<string> = ["matches", "won", "goals"];
            for (let i = 0; i < 3; i++) {
                let x = mid + (<f32>i - 1) * 104;
                this.say(r, numbers[i].toString(), x, y - 16, 38, kPaper, true);
                this.say(r, words[i], x, y + 2, 17, 0xFFB9C6E8);
            }
            this.say(r, old.form.length > 0 ? "The fans will not forget him." : "A new chapter starts today.", mid, y + 32, 21, kPaper, false, cw - 30);
            this.button(r, h, Tap.go, "CONTINUE", mid, y + 78, cw - 40, kCoral);
        } else if (f.shot <= Deal.again) {
            this.plate(r, h, f.club, "JUST LANDED", name.toUpperCase());
        } else if (f.shot == Deal.press) {
            this.plate(r, h, f.club, "SIGNING DAY", club.toUpperCase());
            let p = f.camera.project(Vector.xyz(-0.86, 1.56, -0.3));
            let x = p.x / h.k;
            let y = p.y / h.k - 18;
            h.slip(r, Mathf.max(x, 62), y, 108, 26, kCoral);
            this.say(r, "Manager " + kBosses[f.club].name, Mathf.max(x, 62), y + 6, 17, kPaper, false, 98);
        } else if (f.shot == Deal.contract) {
            this.contract(r, h, f, mid, tall, name, club);
        } else if (f.shot < Deal.tifo) {
            this.plate(r, h, f.club, "NEW SIGNING", name.toUpperCase());
        } else {
            let t = smooth(clampf((f.age - 1.6) / 0.45, 0, 1));
            let y = tall - 134 + (1 - t) * 320;
            let cw = Mathf.min(w - 24, 366);
            this.plate(r, h, f.club, "NEW SIGNING", name.toUpperCase());
            h.slip(r, mid, y, cw, 228, kNavy);
            this.say(r, "WELCOME TO " + club.toUpperCase(), mid, y - 72, 32, kGold, true, cw - 30);
            this.say(r, kGrounds[f.club].name + " is full tonight", mid, y - 48, 20, 0xFFB9C6E8, false, cw - 30);
            this.say(r, kGrounds[f.club].holds, mid, y - 4, 50, kPaper, true);
            this.say(r, "in the stands for number " + (<i32>f.cast.me.number).toString(), mid, y + 18, 20, kPaper);
            this.button(r, h, Tap.go, "CHANGING ROOM", mid, y + 70, cw - 40, kCoral);
        }
    }

    private button(r: Renderer, h: Hud, tap: Tap, word: string, x: f32, y: f32, w: f32, color: Color, ink: Color = kPaper): void {
        h.slip(r, x, y, w, 50, color);
        this.say(r, word, x, y + 10, 29, ink, true, w - 16);
        this.spot(tap, x, y, w + 8, 58);
    }

    private contract(r: Renderer, h: Hud, f: Film, mid: f32, tall: f32, name: string, club: string): void {
        this.box(r, mid, tall * 0.5, mid * 2 + 4, tall + 4, 0xB3140F24);
        let come = 1 - smooth(clampf(f.age / 0.45, 0, 1));
        let y = tall * 0.5 - 12 + come * tall;
        let w = Mathf.min(mid * 2 - 32, 350);
        let high: f32 = 330;
        this.say(r, "SIGN THE CONTRACT", mid, y - high * 0.5 - 40, 38, kGold, true, w);
        this.say(r, "Write your name with your finger", mid, y - high * 0.5 - 16, 20, kPaper);
        h.slip(r, mid, y, w, high);
        let left = mid - w * 0.5 + 24;
        h.locker.badge(r, f.club, left + 20, y - 126, 50);
        this.say(r, club + " and " + name, left + 54, y - 128, 22, kNavy, false, w - 110, -1);
        this.say(r, "agree on number " + (<i32>f.cast.me.number).toString() + " and a lot of goals.", left + 54, y - 108, 16, 0xFF5C5678, false, w - 110, -1);
        let lines: Array<f32> = [1, 0.94, 0.62, 1, 0.80];
        for (let i = 0; i < lines.length; i++) {
            let long = (w - 48) * lines[i];
            this.box(r, left + long * 0.5, y - 78 + <f32>i * 13 + (i > 2 ? <f32>8 : 0), long, 3, 0xFFD9CBA6);
        }
        // The line to sign on.
        let base = y + 104;
        for (let i = 0; i < 24; i++) {
            this.box(r, left + 20 + (<f32>i + 0.5) * (w - 72) / 24, base, (w - 72) / 24 * 0.6, 2.4, kNavy);
        }
        this.say(r, "x", left + 6, base + 3, 26, kCoral);
        this.say(r, "signature", mid, base + 20, 15, 0xFF5C5678);
        this.page = Vector.xy(mid, y);
        this.spot(Tap.paper, mid, y + 40, w, high - 90);
        let n = this.inkX.length;
        if (n > 0) {
            let p = this.path;
            p.reset();
            for (let i = 0; i < n; i++) {
                let q = Vector.xy(mid + this.inkX[i], y + this.inkY[i]);
                if (this.inkUp[i]) {
                    p.moveTo(q);
                    p.lineTo(q + Vector.xy(0.5, 0.5));
                } else {
                    p.lineTo(q);
                }
            }
            this.line.color = 0xFF1B1D3A;
            this.line.thickness = 5;
            r.drawPath(p, this.line);
        }
        let low = y + high * 0.5 + 44;
        this.button(r, h, Tap.wipe, "CLEAR", mid - w * 0.25 - 4, low, w * 0.5 - 8, kPaperLow, kCoral);
        this.button(r, h, Tap.go, "CONTINUE", mid + w * 0.25 + 4, low, w * 0.5 - 8, this.named ? kCoral : 0xFF6A6480, this.named ? kPaper : 0xFFA6A0B8);
    }

    // His name grows on the shirt that is held out to him.
    private autograph(r: Renderer, f: Film): void {
        let n = <i32>(clampf((f.age - 0.3) / 2.2, 0, 1) * 46);
        if (n < 2) {
            return;
        }
        let p = this.path;
        p.reset();
        for (let i = 0; i < n; i++) {
            let t = <f32>i / 45;
            let across = -0.10 + 0.20 * t + 0.022 * Mathf.sin(t * 40);
            let up = 1.27 + 0.045 * Mathf.sin(t * 31) * (1 - 0.5 * t) + 0.03 * t;
            let q = f.camera.project(f.tifo.point(-across, up - 0.10, -0.035));
            if (i == 0) {
                p.moveTo(Vector.xy(q.x, q.y));
            } else {
                p.lineTo(Vector.xy(q.x, q.y));
            }
        }
        this.line.color = kInk;
        this.line.thickness = 3.4;
        r.drawPath(p, this.line);
    }

    // His name over the number on the great shirt in the stand.
    private banner(r: Renderer, f: Film): void {
        let shirt = f.tifo;
        let a = f.camera.project(shirt.point(0.12, 1.332, -0.035));
        let b = f.camera.project(shirt.point(-0.12, 1.332, -0.035));
        let along = Vector.xy(b.x - a.x, b.y - a.y);
        let w = along.length();
        let name = f.star != null ? f.star!.name.toUpperCase() : "YOU";
        let kit = kKits[f.club];
        r.save();
        r.transform(Mat2D.withTranslation((a.x + b.x) * 0.5, (a.y + b.y) * 0.5));
        r.transform(Mat2D.withRotation(Mathf.atan2(along.y, along.x)));
        this.say(r, name, 0, w * 0.10, w * 0.30, 0xFF000000 | kit.number, true, w * 1.05);
        r.restore();
    }
}

