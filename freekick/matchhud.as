// What a match writes on the screen: score, clock, whom you can reach, where he
// is going, the finger's streak, a small map, and a card at every whistle.
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Paint, PaintStyle, StrokeCap, StrokeJoin } from "rive/paint";
import { Path } from "rive/path";
import { Renderer } from "rive/renderer";
import { Font } from "rive/text";
import { Vector } from "rive/vector";
import { Camera } from "./camera";
import { Game } from "./game";
import { Hud, Label, dot, kCoral, kGold, kInk, kNavy, kShade, kTeal, rect, smooth } from "./hud";
import { kKits } from "./kit";
import { Card, Man, Restart, Stage, kLong, kWide } from "./match";
import { Order, kShootFrom } from "./pilot";
import { clampf } from "./physics";

const kGreen: Color = 0xFF7BE05A;
const kOrange: Color = 0xFFFF9A3D;
const kGrey: Color = 0xFFB9BECB;    // offside if he got it now
const kYellowCard: Color = 0xFFFFD21F;
const kRedCard: Color = 0xFFE21F2B;

export class MatchHud {
    private fill: Paint = new Paint();
    private line: Paint = new Paint();
    private path: Path = new Path();
    private score: Label;
    private mine: Label;
    private theirs: Label;
    private clock: Label;
    private say: Label;
    private hint: Label;
    private title: Label;
    private ourMan: Label;
    private theirMan: Label;
    private rows: Array<Label> = [];
    private card: f32 = 0;
    private seen: f32 = 0;     // of the score and the map
    private time: f32 = 0;

    constructor(font: Font, bold: Font) {
        this.score = new Label(bold, 34);
        this.mine = new Label(font, 21);
        this.theirs = new Label(font, 21);
        this.clock = new Label(font, 19);
        this.say = new Label(font, 21);
        this.hint = new Label(font, 19);
        this.title = new Label(bold, 58);
        this.ourMan = new Label(font, 17);
        this.theirMan = new Label(font, 17);
        for (let i = 0; i < 18; i++) {
            this.rows.push(new Label(font, 23));
        }
        this.fill.style = PaintStyle.fill;
        this.line.style = PaintStyle.stroke;
        this.line.join = StrokeJoin.round;
        this.line.cap = StrokeCap.round;
    }

    // The button that stops the match, top right.
    pauseAt(h: Hud, p: Vector): bool {
        return p.x > h.width - 58 * h.k && p.y < 74 * h.k;
    }

    advance(dt: f32, g: Game): void {
        this.time += dt;
        let m = g.match;
        let card = m.stage == Stage.half || m.stage == Stage.over;
        this.card += clampf((card ? <f32>1 : 0) - this.card, -dt * 5, dt * 3.5);
        this.seen += clampf((g.playing ? <f32>1 : 0) - this.seen, -dt * 6, dt * 5);
    }

    draw(r: Renderer, h: Hud, g: Game): void {
        let m = g.match;
        let film = h.cinema > 0.02;
        if (this.seen > 0.01 && !film && g.drill == 0 && !g.view.swapped) {
            r.save();
            r.transform(Mat2D.withTranslation(0, (this.seen - 1) * 120 * h.k));
            this.drawScore(r, h, g);
            r.restore();
        }
        if (g.playing && !film && !g.piece.on && m.stage != Stage.half && m.stage != Stage.over) {
            if (m.stage == Stage.play || m.stage == Stage.dead) {
                if (g.view.close < 0.1) {
                    this.drawMen(r, h, g);
                }
                this.drawFinger(r, g);
            }
            this.drawMap(r, h, g);
            this.drawHint(r, h, g);
        }
        if (this.card > 0.01) {
            this.drawCard(r, h, g);
        }
    }

    // The score stays up in the scenes the match goes to.
    strip(r: Renderer, h: Hud, g: Game): void {
        this.drawScore(r, h, g, false);
    }

    private drawScore(r: Renderer, h: Hud, g: Game, stop: bool = true): void {
        let m = g.match;
        let k = h.k;
        let cx = h.width * 0.5;
        r.save();
        r.transform(Mat2D.withTranslation(cx, 40 * k));
        r.transform(Mat2D.withScale(k, k));
        let half: f32 = 124;
        h.slip(r, 0, 0, half * 2, 42);
        for (let s = 0; s < 2; s++) {
            let kit = kKits[g.view.kits[s]];
            let at: f32 = s == 0 ? -half + 12 : half - 12;
            let p = this.path;
            p.reset();
            rect(p, at - 7, -21, 14, 42);
            this.fill.color = 0xFF000000 | kit.shirt;
            r.drawPath(p, this.fill);
            let name = s == 0 ? this.mine : this.theirs;
            name.set(kit.name);
            this.fill.color = kNavy;
            let w = Mathf.min(1, 66 / Mathf.max(name.width, 1));
            r.save();
            r.transform(Mat2D.withTranslation(s == 0 ? <f32>-67 : 67, 7));
            r.transform(Mat2D.withScale(w, w));
            name.draw(r, 0, 0, this.fill, this.line, 0);
            r.restore();
            // The cards so far, hanging under his side's name.
            let n = m.yellows[s] + m.reds[s];
            for (let i = 0; i < n; i++) {
                let x = (s == 0 ? <f32>-1 : 1) * (104 - <f32>i * 12);
                this.drawCardAt(r, x, 27, 8, 11, i < m.yellows[s] ? kYellowCard : kRedCard);
            }
        }
        let p = this.path;
        p.reset();
        rect(p, -32, -21, 64, 42);
        this.fill.color = kNavy;
        r.drawPath(p, this.fill);
        this.score.set(m.goals[0].toString() + " - " + m.goals[1].toString());
        this.fill.color = 0xFFFFFFFF;
        this.score.draw(r, 0, 12, this.fill, this.line, 0);
        this.clock.set((<i32>m.minute).toString() + "'");
        h.slip(r, 0, 34, 50, 25, kGold);
        this.fill.color = kNavy;
        this.clock.draw(r, 0, 40, this.fill, this.line, 0);
        // What the referee says.
        if (stop && m.sayAge < 1.8 && m.say.length > 0) {
            let t = smooth(clampf(m.sayAge / 0.18, 0, 1)) * (1 - smooth(clampf((m.sayAge - 1.5) / 0.3, 0, 1)));
            this.say.set(m.say);
            r.save();
            r.transform(Mat2D.withTranslation(0, 74));
            r.transform(Mat2D.withScale(t, 1));
            let shown = m.stage == Stage.dead && m.card != Card.none && m.age >= m.cardAt;
            h.slip(r, 0, 0, this.say.width + (shown ? <f32>70 : 34), 34);
            this.fill.color = kCoral;
            this.say.draw(r, shown ? <f32>14 : 0, 7, this.fill, this.line, 0);
            if (shown) {
                this.drawCardAt(r, -this.say.width * 0.5 - 10, 0, 15, 21, m.card == Card.yellow ? kYellowCard : kRedCard);
            }
            r.restore();
        }
        r.restore();
        if (!stop) {
            return;
        }
        // Stop.
        let x = h.width - 30 * k;
        h.slip(r, x, 40 * k, 38 * k, 38 * k);
        p.reset();
        rect(p, x - 8 * k, 32 * k, 5.5 * k, 16 * k);
        rect(p, x + 2.5 * k, 32 * k, 5.5 * k, 16 * k);
        this.fill.color = kNavy;
        r.drawPath(p, this.fill);
    }

    private drawCardAt(r: Renderer, x: f32, y: f32, w: f32, h: f32, color: Color): void {
        let p = this.path;
        p.reset();
        rect(p, x - w * 0.5, y - h * 0.5, w, h);
        this.line.color = kInk;
        this.line.thickness = 2.4;
        r.drawPath(p, this.line);
        this.fill.color = color;
        r.drawPath(p, this.fill);
    }

    // An arrow over a man's head, `size` points wide, pointing down at him.
    private mark(r: Renderer, c: Camera, m: Man, size: f32, color: Color): void {
        let v = c.project(Vector.xyz(m.x, 2.18, m.z));
        if (v.x < -20 || v.x > c.width + 20 || v.y < 60 || v.y > c.height + 10) {
            return;
        }
        let p = this.path;
        p.reset();
        p.moveTo(Vector.xy(v.x - size, v.y - size * 1.1));
        p.lineTo(Vector.xy(v.x, v.y - size * 0.72));
        p.lineTo(Vector.xy(v.x + size, v.y - size * 1.1));
        p.lineTo(Vector.xy(v.x, v.y + size * 0.35));
        p.close();
        this.line.color = kInk;
        this.line.thickness = Mathf.max(size * 0.42, 2.4);
        r.drawPath(p, this.line);
        this.fill.color = color;
        r.drawPath(p, this.fill);
    }

    // His name under his feet, if he is somebody.
    private who(r: Renderer, h: Hud, g: Game, m: Man): void {
        let text = g.view.nameOf(m.id);
        let c = g.camera;
        let v = c.project(Vector.xyz(m.x, 0, m.z));
        if (text.length == 0 || v.x < -20 || v.x > c.width + 20 || v.y < 60 || v.y > c.height - 20) {
            return;
        }
        let name = m.side == 0 ? this.ourMan : this.theirMan;
        name.set(text);
        this.line.color = kInk;
        this.fill.color = 0xFFFFFFFF;
        r.save();
        r.transform(Mat2D.withTranslation(v.x, v.y + 20 * h.k));
        r.transform(Mat2D.withScale(h.k, h.k));
        name.draw(r, 0, 0, this.fill, this.line, 3);
        r.restore();
    }

    private dots(r: Renderer, c: Camera, x0: f32, z0: f32, x1: f32, z1: f32, color: Color): void {
        let dx = x1 - x0;
        let dz = z1 - z0;
        let n = <i32>Mathf.min(Mathf.sqrt(dx * dx + dz * dz) / 0.8, 40);
        let p = this.path;
        p.reset();
        let run = this.time * 1.6 - Mathf.floor(this.time * 1.6);
        for (let i = 0; i < n; i++) {
            let t = (<f32>i + run) / <f32>n;
            let v = c.project(Vector.xyz(x0 + dx * t, 0.03, z0 + dz * t));
            dot(p, v.x, v.y, clampf(62 / v.z, 1.6, 4.2));
        }
        this.fill.color = color;
        r.drawPath(p, this.fill);
        let v = c.project(Vector.xyz(x1, 0.03, z1));
        this.line.color = color;
        this.line.thickness = 2.6;
        p.reset();
        let w = clampf(300 / v.z, 7, 18);
        for (let i = 0; i <= 20; i++) {
            let a = <f32>i / 20 * Mathf.PI * 2;
            let q = Vector.xy(v.x + Mathf.cos(a) * w, v.y + Mathf.sin(a) * w * 0.5);
            if (i == 0) {
                p.moveTo(q);
            } else {
                p.lineTo(q);
            }
        }
        r.drawPath(p, this.line);
    }

    private drawMen(r: Renderer, h: Hud, g: Game): void {
        let m = g.match;
        let c = g.camera;
        let k = h.k;
        let o = m.owner;
        let on = g.pilot.active;
        let ours = o != null ? o.side == 0 : m.holding == 0;
        if (ours) {
            let from = o != null ? o : m.aim;
            if (on && from != null) {
                for (let i = 1; i < 11; i++) {
                    let to = m.men[i];
                    if (to !== from && !to.out && to.gap(from.x, from.z) < 34) {
                        this.mark(r, c, to, 5.4 * k, !m.lawful && m.beyond(to) > 0 ? kGrey : m.lane(0, from.x, from.z, to.x, to.z) > 1.3 ? kGreen : kOrange);
                    }
                }
            }
            if (o != null) {
                if (m.goFor > 0 && m.restart == Restart.none && on) {
                    this.dots(r, c, o.x, o.z, m.goX, m.goZ, kGold);
                }
                this.mark(r, c, o, 10 * k, kGold);
                this.who(r, h, g, o);
            } else if (m.aim != null) {
                this.mark(r, c, m.aim!, 8 * k, kGold);
                this.who(r, h, g, m.aim!);
            }
        } else {
            if (o != null) {
                this.mark(r, c, o, 10 * k, kCoral);
                this.who(r, h, g, o);
            }
            let help: Man? = m.huntFor > 0 && m.helper >= 0 ? m.men[m.helper] : m.nearest(0, m.ball.pos.x, m.ball.pos.z);
            if (help != null) {
                if (m.huntFor > 0) {
                    this.dots(r, c, help.x, help.z, m.huntX, m.huntZ, m.hunt > 0 ? kCoral : kTeal);
                }
                this.mark(r, c, help, 8 * k, 0xFF4FC3F7);
                if (o == null || o.gap(help.x, help.z) > 2.5) {
                    this.who(r, h, g, help);
                }
            }
        }
    }

    // A brush streak where the finger went.
    private drawFinger(r: Renderer, g: Game): void {
        let l = g.pilot;
        let n = l.path.length;
        if (l.trail <= 0 || n < 2 || (l.leading && l.down)) {
            return;
        }
        let p = this.path;
        for (let s = 0; s < 2; s++) {
            p.reset();
            for (let side = 0; side < 2; side++) {
                for (let j = 0; j < n; j++) {
                    let i = side == 0 ? j : n - 1 - j;
                    let a = l.path[i > 0 ? i - 1 : 0];
                    let b = l.path[i < n - 1 ? i + 1 : n - 1];
                    let d = b - a;
                    let len = Mathf.max(d.length(), 0.01);
                    let w = (1 + 6.5 * <f32>i / <f32>(n - 1)) * l.trail + (s == 0 ? <f32>2.4 : 0);
                    w *= side == 0 ? 1 : -1;
                    let q = Vector.xy(l.path[i].x - d.y / len * w, l.path[i].y + d.x / len * w);
                    if (side == 0 && j == 0) {
                        p.moveTo(q);
                    } else {
                        p.lineTo(q);
                    }
                }
            }
            p.close();
            this.fill.color = s == 0 ? kInk : kGold;
            r.drawPath(p, this.fill);
        }
    }

    // The whole pitch, small, at the bottom.
    private drawMap(r: Renderer, h: Hud, g: Game): void {
        let m = g.match;
        let k = h.k * 1.25;
        let w = kWide * 2 * k;
        let l = kLong * k;
        let x = 14 * h.k + w * 0.5;
        let y = h.height - 16 * h.k - l;
        let p = this.path;
        p.reset();
        rect(p, x - w * 0.5 - 4, y - 4, w + 8, l + 8);
        this.fill.color = 0x8C1A2A3A;
        r.drawPath(p, this.fill);
        p.reset();
        rect(p, x - w * 0.5, y, w, l);
        p.moveTo(Vector.xy(x - w * 0.5, y + l * 0.5));
        p.lineTo(Vector.xy(x + w * 0.5, y + l * 0.5));
        rect(p, x - 13.5 * k, y, 27 * k, 11.5 * k);
        rect(p, x - 13.5 * k, y + l - 11.5 * k, 27 * k, 11.5 * k);
        this.line.color = 0x80FFFFFF;
        this.line.thickness = 1;
        r.drawPath(p, this.line);
        for (let s = 1; s >= 0; s--) {
            p.reset();
            for (let i = s * 11; i < s * 11 + 11; i++) {
                let a = m.men[i];
                if (a.out) {
                    continue;
                }
                dot(p, x + a.x * k, y + a.z * k, 2.7 * h.k);
            }
            let kit = kKits[g.view.kits[s]];
            this.line.color = kInk;
            this.line.thickness = 1.6;
            r.drawPath(p, this.line);
            this.fill.color = 0xFF000000 | kit.shirt;
            r.drawPath(p, this.fill);
        }
        p.reset();
        for (let i = 0; i < 3; i++) {
            let a = g.view.refs.crew.men[i];
            dot(p, x + a.x * k, y + a.z * k, 1.9 * h.k);
        }
        this.fill.color = 0xFF16161C;
        r.drawPath(p, this.fill);
        p.reset();
        dot(p, x + clampf(m.ball.pos.x, -kWide - 1, kWide + 1) * k, y + clampf(m.ball.pos.z, -2, kLong + 2) * k, 2.5 * h.k);
        this.line.color = kInk;
        r.drawPath(p, this.line);
        this.fill.color = 0xFFFFFFFF;
        r.drawPath(p, this.fill);
    }

    // What the finger can do now, or what it just did.
    private drawHint(r: Renderer, h: Hud, g: Game): void {
        let m = g.match;
        let l = g.pilot;
        let o = m.owner;
        let text = "";
        if (m.stage == Stage.goal) {
            return;
        }
        if (l.sayAge < 0.9) {
            text = l.say;
        } else if (l.order != Order.none) {
            text = "Next touch";
        } else if (!l.active) {
            text = "They play by themselves. Tap to take over";
        } else if (o != null && o.side == 0) {
            if (m.restart != Restart.none || m.hands) {
                text = "Tap a team mate to play it to him";
            } else if (o.z < kShootFrom) {
                text = "Swipe at goal: shoot. Bow it: curl";
            } else {
                text = "Tap: pass. Hold: run. Tap him: skill";
            }
        } else if (o != null && !m.hands && m.restart == Restart.none) {
            text = "Tap him: tackle. Swipe: slide";
        }
        if (text.length == 0) {
            return;
        }
        this.hint.set(text);
        let left = 14 * h.k + kWide * 2.5 * h.k + 12;
        let room = h.width - left - 10;
        let s = Mathf.min(h.k, (room - 26) / Mathf.max(this.hint.width, 1));
        r.save();
        r.transform(Mat2D.withTranslation(left + room * 0.5, h.height - 34 * h.k));
        r.transform(Mat2D.withScale(s, s));
        h.slip(r, 0, 0, this.hint.width + 26, 34);
        this.fill.color = kNavy;
        this.hint.draw(r, 0, 6.5, this.fill, this.line, 0);
        r.restore();
    }

    private drawCard(r: Renderer, h: Hud, g: Game): void {
        let m = g.match;
        let t = smooth(this.card);
        let p = this.path;
        p.reset();
        rect(p, 0, 0, h.width, h.height);
        this.fill.color = (<u32>(110 * t) << 24) | 0x1A1230;
        r.drawPath(p, this.fill);
        r.save();
        r.transform(Mat2D.withTranslation(h.width * 0.5, h.height * 0.5 - 20 * h.k + (1 - t) * h.height * 0.6));
        r.transform(Mat2D.withScale(h.k, h.k));
        let over = m.stage == Stage.over;
        h.slip(r, 0, 0, 316, 330);
        let band = over ? (m.goals[0] > m.goals[1] ? kTeal : m.goals[0] < m.goals[1] ? kCoral : kGold) : kTeal;
        h.slip(r, 0, -150, 250, 52, band);
        this.title.set(over ? g.verdict.toUpperCase() : "HALF-TIME");
        this.fill.color = 0xFFFFFFFF;
        let s = Mathf.min(0.8, 222 / Mathf.max(this.title.width, 1));
        r.save();
        r.transform(Mat2D.withTranslation(0, -150 + 21 * s));
        r.transform(Mat2D.withScale(s, s));
        this.title.draw(r, 0, 0, this.fill, this.line, 0);
        r.restore();
        this.fill.color = kNavy;
        this.score.set(m.goals[0].toString() + " - " + m.goals[1].toString());
        r.save();
        r.transform(Mat2D.withTranslation(0, -72));
        r.transform(Mat2D.withScale(1.7, 1.7));
        this.score.draw(r, 0, 0, this.fill, this.line, 0);
        r.restore();
        this.mine.set(kKits[g.view.kits[0]].name);
        this.theirs.set(kKits[g.view.kits[1]].name);
        this.mine.draw(r, -104, -82, this.fill, this.line, 0);
        this.theirs.draw(r, 104, -82, this.fill, this.line, 0);
        let all = Mathf.max(m.kept[0] + m.kept[1], 0.1);
        let own = <i32>Mathf.round(m.kept[0] / all * 100);
        this.row(r, 0, "Possession", own.toString() + "%", (100 - own).toString() + "%");
        this.row(r, 1, "Shots", m.shots[0].toString(), m.shots[1].toString());
        this.row(r, 2, "Passes", m.reached[0].toString() + "/" + m.passes[0].toString(), m.reached[1].toString() + "/" + m.passes[1].toString());
        this.row(r, 3, "Fouls", m.fouls[0].toString(), m.fouls[1].toString());
        this.row(r, 4, "Offsides", m.offsides[0].toString(), m.offsides[1].toString());
        this.row(r, 5, "Cards", (m.yellows[0] + m.reds[0]).toString(), (m.yellows[1] + m.reds[1]).toString());
        this.hint.set(over ? "Tap for another match" : "Tap for the second half");
        h.slip(r, 0, 150, this.hint.width + 34, 34, kGold);
        this.fill.color = kNavy;
        this.hint.draw(r, 0, 156.5, this.fill, this.line, 0);
        r.restore();
    }

    private row(r: Renderer, i: i32, name: string, a: string, b: string): void {
        let y = -36 + <f32>i * 30;
        let p = this.path;
        p.reset();
        rect(p, -136, y + 9, 272, 1.5);
        this.fill.color = kShade;
        r.drawPath(p, this.fill);
        this.fill.color = kNavy;
        this.rows[i * 3].set(name);
        this.rows[i * 3 + 1].set(a);
        this.rows[i * 3 + 2].set(b);
        this.rows[i * 3].draw(r, 0, y, this.fill, this.line, 0);
        this.rows[i * 3 + 1].draw(r, -104, y, this.fill, this.line, 0);
        this.rows[i * 3 + 2].draw(r, 104, y, this.fill, this.line, 0);
    }
}
