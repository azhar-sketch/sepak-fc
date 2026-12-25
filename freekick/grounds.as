// The home of each club, after the real one: which stand is where, how many
// tiers it has, its corners, its roof and what stands out of it. One builder
// makes them all from the plans below. Far away on the screen is always the
// home end: the Matthew Harding Stand, the Kop, the Stretford End, the South
// Stand and the Clock End.
import { Vector } from "rive/vector";
import { boards, buildFlags } from "./arena";
import { kLong } from "./match";
import { Mesh, pack, rgb } from "./mesh";
import { Sign, kSignRatio, kSignSpan } from "./signs";
import { buildGoal, kFanStride } from "./stadium";

const kX: f32 = 28.2;              // where the first row begins, at the side
const kZ0: f32 = -6.6;             // behind the goal far away
const kZ1: f32 = kLong + 6.6;      // and behind the near one
const kSeat: f32 = 0.585;
const kHead: f32 = 2.3;            // headroom over the last row

// The stuff a wall is made of, as fsSet() in shaders/scene.wgsl knows it.
export enum Stuff {
    plain = 1, board = 2, hangings = 3, seats = 4, roof = 5, glass = 6, brick = 7, sign = 8, badge = 9, houses = 10,
    floor = 11, road = 12, flag = 13, clock = 14, louvers = 15, lamp = 16, stairs = 17,
}

// Colours of a sign.
export enum Ink { white = 0, gold = 1, red = 2, blue = 3, navy = 4 }

class Tier {
    // Where it begins, how high, its rows, and the depth and height of one.
    constructor(public out: f32, public y: f32, public rows: i32, public deep: f32 = 0.82, public high: f32 = 0.46) {}
    get end(): f32 { return this.out + <f32>this.rows * this.deep; }
    get top(): f32 { return this.y + <f32>(this.rows - 1) * this.high; }
}

class Side {
    sign: Sign = Sign.none;      // on the front of its highest tier
    // How far in the roof comes, and how much lower or higher it is there.
    constructor(public tiers: Array<Tier>, public roof: f32 = 1.5, public dip: f32 = -1.6) {}
    get last(): Tier { return this.tiers[this.tiers.length - 1]; }
    get back(): f32 { return this.last.end + 0.6; }
    get top(): f32 { return this.last.top + kHead; }
    named(s: Sign): Side {
        this.sign = s;
        return this;
    }
}

export class Ground {
    round: f32 = 6;        // radius of the corners at the grass
    cut: i32 = 0;          // rows the top tier loses towards the corners
    level: bool = false;   // the roof stays level all the same
    roofed: bool = true;
    seat: u32 = 0x2A4FB0;
    roof: u32 = 0xD9DDE2;
    edge: u32 = 0xF4F1E8;  // of the roof
    wall: u32 = 0x9A5A44;  // outside
    skin: Stuff = Stuff.brick;
    front: u32 = 0x2C3560; // the walls under the first row and between tiers
    ink: Ink = Ink.white;
    outside: Sign = Sign.none;
    chants: Array<Sign> = [];  // on the boards round the grass
    colors: Array<u32> = [];   // of the boards
    tunnel: i32 = 2;           // the side it is in: 0 far, 2 right, 4 near, 6 left
    tunnelAt: f32 = 0;         // metres from the middle of that side
    shirts: Array<u32> = [];   // what the people wear, the club's own first
    sides: Array<Side> = [];   // far, its right corner, right, corner, near, corner, left, corner

    constructor(public name: string, public town: string, public holds: string) {}
}

function low(rows: i32): Tier { return new Tier(0, 0.95, rows); }

function homely(): Ground {
    let g = new Ground("Padang Kampung", "Home town", "9,000");
    let s = new Side([new Tier(0, 0.95, 11, 0.82, 0.50)]);
    g.round = 2.2;
    g.roofed = false;
    g.seat = 0xC9BFA8;
    g.wall = 0x32406F;
    g.skin = Stuff.hangings;
    g.outside = Sign.home;
    g.chants = [Sign.home];
    g.colors = [0x1E9A95, 0xFFF7E2, 0xF0593A, 0x1E2A52, 0xFFC93C, 0x2F6FB5];
    g.shirts = [0x1F8F8C, 0x2BA79B, 0xFFF6E0, 0xF1583B, 0xF7B733, 0xF6E9CC, 0x33507E, 0xE98A55, 0x7A4B7A, 0xF2C968];
    g.sides = [s, s, s, s, s, s, s, s];
    return g;
}

// Four stands of different heights that grew together: three tiers to the
// east, where the players come out, three with two rows of boxes to the west.
function stamford(): Ground {
    let g = new Ground("Stamford Bridge", "London", "40,000");
    g.seat = 0x2451B8;
    g.front = 0x1B3E9C;
    g.roof = 0xC9CFD6;
    g.edge = 0xF4F6F8;
    g.wall = 0xB08A66;
    g.outside = Sign.stamford;
    g.chants = [Sign.chelsea, Sign.blues];
    g.colors = [0x1F4FC8, 0xFFFFFF, 0x18307E, 0x1F4FC8, 0xFFC93C, 0x1F4FC8];
    g.shirts = [0x1F4FC8, 0x2B62DE, 0x18388F, 0xF6F3EA, 0x24283C, 0x8E99AE];
    let corner = new Side([low(11), new Tier(9.0, 8.8, 9, 0.80, 0.62)]);
    let harding = new Side([low(12), new Tier(9.2, 8.8, 13, 0.80, 0.62)]).named(Sign.harding);
    let shed = new Side([low(12), new Tier(9.2, 8.8, 10, 0.80, 0.62)]).named(Sign.shed);
    let east = new Side([low(12), new Tier(9.0, 9.0, 6, 0.80, 0.55), new Tier(13.2, 14.6, 12, 0.80, 0.74)], 3.5, 1.4).named(Sign.chelsea);
    let west = new Side([low(11), new Tier(8.6, 9.8, 5, 0.80, 0.55), new Tier(12.4, 15.4, 14, 0.80, 0.68)], 2.0, -1.8).named(Sign.stamford);
    g.sides = [harding, corner, east, corner, shed, corner, west, corner];
    return g;
}

// One bowl with a roof that rises and falls, hung from masts by cables.
function etihad(): Ground {
    let g = new Ground("Etihad Stadium", "Manchester", "61,000");
    g.round = 8;
    g.cut = 6;
    g.seat = 0x6FB6E6;
    g.front = 0x4C94CC;
    g.roof = 0xDDE6EC;
    g.edge = 0x8ED0F4;
    g.wall = 0xC4CCD4;
    g.skin = Stuff.louvers;
    g.ink = Ink.white;
    g.outside = Sign.etihad;
    g.chants = [Sign.city, Sign.moon];
    g.colors = [0x7CC6F2, 0xFFFFFF, 0x1D2C5E, 0x7CC6F2, 0x4C94CC, 0x1D2C5E];
    g.shirts = [0x7CC6F2, 0x9AD6F8, 0x5AA9DC, 0xF6F3EA, 0x1D2C5E, 0x8E99AE];
    g.tunnel = 2;
    let tiers = [low(12), new Tier(9.4, 8.4, 8, 0.80, 0.56), new Tier(15.4, 15.6, 13, 0.80, 0.68)];
    let end = new Side(tiers, 2.0, -2.2).named(Sign.city);
    let long = new Side(tiers, 2.0, -2.2).named(Sign.etihad);
    let bend = new Side(tiers, 2.0, -2.2);
    g.sides = [end, bend, long, bend, end, bend, long, bend];
    return g;
}

// The Kop is one great slope; the Main Stand towers over the rest in three.
function anfield(): Ground {
    let g = new Ground("Anfield", "Liverpool", "61,000");
    g.seat = 0xB81E2E;
    g.front = 0x8E1524;
    g.roof = 0x8D9298;
    g.edge = 0xC8202F;
    g.wall = 0x9C4A38;
    g.ink = Ink.white;
    g.outside = Sign.alone;
    g.chants = [Sign.liverpool, Sign.alone];
    g.colors = [0xCF1B2F, 0xFFE9B8, 0x7E1224, 0xCF1B2F, 0xCF1B2F, 0xFFFFFF];
    g.shirts = [0xCF1B2F, 0xE0303F, 0xA31526, 0xF6F3EA, 0x2A2430, 0xF2C968];
    g.tunnel = 2;
    let kop = new Side([new Tier(0, 0.95, 27, 0.80, 0.56)], 3.0, -0.6).named(Sign.kop);
    let main = new Side([low(13), new Tier(9.8, 9.6, 7, 0.80, 0.58), new Tier(15.0, 16.6, 17, 0.80, 0.70)], 4.0, 1.2).named(Sign.anfield);
    let dalglish = new Side([low(13), new Tier(10.2, 10.2, 14, 0.80, 0.62)], 2.0, -1.0).named(Sign.liverpool);
    let road = new Side([low(13), new Tier(10.2, 10.6, 17, 0.80, 0.64)], 2.5, -1.0).named(Sign.alone);
    let bend = new Side([low(13)], 2.0, -0.4);
    g.sides = [kop, bend, main, bend, road, bend, dalglish, bend];
    return g;
}

// Three tiers to the north, filled corners beside it, and one low stand to the
// south; white girders carry the roof from above.
function trafford(): Ground {
    let g = new Ground("Old Trafford", "Manchester", "74,000");
    g.seat = 0xC01F28;
    g.front = 0x23202B;
    g.roof = 0xE9EAEA;
    g.edge = 0xF7F7F4;
    g.wall = 0x5E6A78;
    g.skin = Stuff.glass;
    g.outside = Sign.trafford;
    g.chants = [Sign.united, Sign.glory];
    g.colors = [0xE0242C, 0x23202B, 0xFFFFFF, 0xE0242C, 0xFFC93C, 0x23202B];
    g.shirts = [0xE0242C, 0xF03A40, 0xB01820, 0xF6F3EA, 0x23202B, 0xFFC93C];
    g.tunnel = 6;
    g.tunnelAt = 30;
    let end = new Side([low(13), new Tier(9.8, 9.2, 14, 0.80, 0.62)], 2.0, -1.2);
    let stretford = new Side(end.tiers, 2.0, -1.2).named(Sign.stretford);
    let east = new Side(end.tiers, 2.0, -1.2).named(Sign.united);
    let north = new Side([low(13), new Tier(9.4, 9.2, 9, 0.80, 0.58), new Tier(16.0, 16.6, 15, 0.80, 0.72)], 5.0, -2.2).named(Sign.united);
    let south = new Side([new Tier(0, 0.95, 20, 0.82, 0.52)], 2.0, -0.6).named(Sign.trafford);
    let bend = new Side([low(13), new Tier(9.8, 9.2, 13, 0.80, 0.62)], 2.0, -1.2);
    let cornered = new Side([low(14)], 2.0, -0.4);
    g.sides = [stretford, bend, north, bend, east, cornered, south, cornered];
    return g;
}

// A bowl whose top tier dips to the corners under a level ring of a roof,
// held by two great girders from end to end.
function emirates(): Ground {
    let g = new Ground("Emirates Stadium", "London", "60,000");
    g.round = 8;
    g.cut = 9;
    g.level = true;
    g.seat = 0xA8182A;
    g.front = 0xF1EEE6;
    g.roof = 0xE6E8EA;
    g.edge = 0xFFFFFF;
    g.wall = 0x9FB2C0;
    g.skin = Stuff.glass;
    g.ink = Ink.red;
    g.outside = Sign.emirates;
    g.chants = [Sign.arsenal, Sign.gunners];
    g.colors = [0xE3202F, 0xFFFFFF, 0x1D2C5E, 0xE3202F, 0xFFFFFF, 0xE3202F];
    g.shirts = [0xE3202F, 0xF0404A, 0xB81624, 0xFAF8F2, 0x1D2C5E, 0xFAF8F2];
    g.tunnel = 2;
    let tiers = [new Tier(0, 0.95, 15, 0.82, 0.44), new Tier(11.6, 9.0, 6, 0.80, 0.50), new Tier(15.8, 14.8, 17, 0.80, 0.64)];
    let clock = new Side(tiers, 5.0, -3.4).named(Sign.clockEnd);
    let bank = new Side(tiers, 5.0, -3.4).named(Sign.arsenal);
    let long = new Side(tiers, 5.0, -3.4).named(Sign.emirates);
    let bend = new Side(tiers, 5.0, -3.4);
    g.sides = [clock, bend, long, bend, bank, bend, long, bend];
    return g;
}

// In the order of kKits.
export const kGrounds: Array<Ground> = [homely(), stamford(), etihad(), anfield(), trafford(), emirates()];

// ---- Where things are: eight parts, straight and bent by turns, from the
// far end round by the right ----

function away(part: i32, t: f32): Vector { // the way out of the ground
    let quarter = part / 2;
    let a = (<f32>quarter + (part % 2 == 1 ? t : 0)) * Mathf.PI * 0.5;
    return Vector.xyz(Mathf.sin(a), 0, -Mathf.cos(a));
}

// How long a straight part is.
function length(g: Ground, part: i32): f32 {
    return part % 4 == 0 ? 2 * (kX - g.round) : kZ1 - kZ0 - 2 * g.round;
}

export function spot(g: Ground, part: i32, t: f32, out: f32, y: f32): Vector {
    let n = away(part, t);
    let r = g.round;
    if (part % 2 == 0) {
        let along = (t - 0.5) * length(g, part);
        return Vector.xyz(n.x * (kX + out) - n.z * along, y, kLong * 0.5 + n.z * (kLong * 0.5 - kZ0 + out) + n.x * along);
    }
    let cx: f32 = part < 4 ? kX - r : r - kX;
    let cz: f32 = part == 1 || part == 7 ? kZ0 + r : kZ1 - r;
    return Vector.xyz(cx + n.x * (r + out), y, cz + n.z * (r + out));
}

// 1 in the middle of a stand, 0 in the corners.
function swell(part: i32, t: f32): f32 {
    let s = t * 2 - 1;
    return part % 2 == 1 ? 0 : 1 - s * s;
}

function rowsAt(g: Ground, s: Side, i: i32, part: i32, t: f32): i32 {
    let tier = s.tiers[i];
    return i < s.tiers.length - 1 ? tier.rows : tier.rows - <i32>Mathf.round(<f32>g.cut * (1 - swell(part, t)));
}

function topAt(g: Ground, s: Side, part: i32, t: f32): f32 {
    return s.top - (g.level ? 0 : <f32>g.cut * (1 - swell(part, t)) * s.last.high);
}

export class Counts {
    goals: u32 = 0;   // how much of it throws shadows
    play: u32 = 0;    // and how much there is without the near end
}

export function buildGround(m: Mesh, g: Ground, club: i32): Counts {
    let c = new Counts();
    buildGoal(m, false);
    buildGoal(m, true);
    c.goals = <u32>m.index.length;
    let door = spot(g, g.tunnel, 0.5 + g.tunnelAt / length(g, g.tunnel), 0, 0);
    boards(m, g.colors, g.chants, g.tunnel == 2 ? 3 : 2, door.z);
    buildFlags(m, g.colors[0]);
    tunnel(m, g, club);
    let order: Array<i32> = [6, 7, 0, 1, 2, 3, 4, 5];
    for (let i = 0; i < order.length; i++) {
        if (i == 5) {
            girders(m, g, club);
            c.play = <u32>m.index.length;
        }
        part(m, g, order[i], club);
    }
    houses(m);
    return c;
}

function part(m: Mesh, g: Ground, part: i32, club: i32): void {
    let s = g.sides[part];
    let bent = part % 2 == 1;
    let n = bent ? 5 : g.cut > 0 ? 9 : 1;
    let way = bent ? 2 : part % 4 == 0 ? 0 : 1;
    let concrete = rgb(0xB9B4AC);
    for (let i = 0; i < s.tiers.length; i++) {
        let tier = s.tiers[i];
        let shade = i > 0 ? 1 : 0;
        let seats = pack(Stuff.seats, 4, way, shade);
        let light = rgb(g.seat);
        for (let k = 0; k < n; k++) {
            let t0 = <f32>k / <f32>n;
            let t1 = <f32>(k + 1) / <f32>n;
            let rows = rowsAt(g, s, i, part, (t0 + t1) * 0.5);
            // The wall it stands on: glass where the boxes are, then its front.
            let foot: f32 = i == 0 ? 0 : s.tiers[i - 1].top + 0.3;
            let brow = tier.y - (i == 0 ? <f32>0.95 : 1.15);
            if (brow > foot) {
                m.quad(spot(g, part, t0, tier.out, foot), spot(g, part, t1, tier.out, foot), spot(g, part, t1, tier.out, brow), spot(g, part, t0, tier.out, brow),
                    rgb(0x3A4A60), pack(Stuff.glass, 5, way, 1));
            }
            strip(m, g, part, t0, t1, tier.out, brow, tier.out, tier.y + (i == 0 ? <f32>0 : 0.45), rgb(g.front), pack(Stuff.plain, 6, 0, 0));
            for (let r = 0; r < rows; r++) {
                let y = tier.y + <f32>r * tier.high;
                let o = tier.out + <f32>r * tier.deep;
                if (r > 0) {
                    strip(m, g, part, t0, t1, o, y - tier.high, o, y, light, seats);
                }
                strip(m, g, part, t0, t1, o, y, o + tier.deep, y, light, seats);
            }
        }
        // Stairs between the blocks.
        let blocks = blocksIn(g, part);
        for (let b = 0; b <= blocks; b++) {
            let t = <f32>b / <f32>blocks;
            let rows = rowsAt(g, s, i, part, t);
            let half = 0.36 / (bent ? 12 + tier.out : length(g, part));
            let first = 0;
            if (i == 0 && part == g.tunnel && Mathf.abs((t - 0.5) * length(g, part) - g.tunnelAt) < 2.6) { // over the tunnel
                while (first < rows - 1 && tier.out + <f32>first * tier.deep < 5.4 && tier.y + <f32>first * tier.high < 4.0) {
                    first++;
                }
            }
            let near = tier.out + <f32>first * tier.deep;
            let low = tier.y + <f32>first * tier.high + 0.03;
            let far = tier.out + <f32>(rows - 1) * tier.deep;
            let high = tier.y + <f32>(rows - 1) * tier.high + 0.03;
            let a = clamp01(t - half);
            let z = clamp01(t + half);
            m.quad(spot(g, part, a, near, low), spot(g, part, z, near, low), spot(g, part, z, far, high), spot(g, part, a, far, high), concrete, pack(Stuff.stairs, 4, 0, shade));
        }
    }
    if (s.sign != Sign.none && s.tiers.length > 1) {
        let tier = s.last;
        letter(m, g, part, 0.5, tier.out - 0.06, tier.y - 0.36, 1.25, s.sign, g.ink);
    }
    // A stand that is higher than the one beside it shows its end.
    for (let e = 0; e < 2; e++) {
        let beside = g.sides[(part + (e == 0 ? 7 : 1)) % 8];
        if (beside === s || (beside.top >= s.top && beside.back >= s.back) || bent) {
            continue;
        }
        let t: f32 = <f32>e;
        for (let i = 0; i < s.tiers.length; i++) {
            let tier = s.tiers[i];
            for (let r = 0; r < rowsAt(g, s, i, part, t); r++) {
                let o = tier.out + <f32>r * tier.deep;
                let y = tier.y + <f32>r * tier.high;
                let from: f32 = i == 0 ? 0 : tier.y - 1.0;
                m.quad(spot(g, part, t, o, from), spot(g, part, t, o + tier.deep, from), spot(g, part, t, o + tier.deep, y), spot(g, part, t, o, y), rgb(0xCFCBC2), pack(Stuff.plain, 6, 0, 1));
            }
        }
    }
    shell(m, g, s, part, club);
}

// Along a part, from one depth and height to another, but not across the way
// out of the tunnel.
function strip(m: Mesh, g: Ground, part: i32, t0: f32, t1: f32, o0: f32, y0: f32, o1: f32, y1: f32, color: u32, data: u32): void {
    if (part == g.tunnel && o0 < 5.4 && y0 < 4.0) {
        let long = length(g, part);
        let mid = 0.5 + g.tunnelAt / long;
        let a = mid - 2.2 / long;
        let b = mid + 2.2 / long;
        if (t0 < b && t1 > a) {
            if (t0 < a) {
                strip(m, g, part, t0, a, o0, y0, o1, y1, color, data);
            }
            if (t1 > b) {
                strip(m, g, part, b, t1, o0, y0, o1, y1, color, data);
            }
            return;
        }
    }
    m.quad(spot(g, part, t0, o0, y0), spot(g, part, t1, o0, y0), spot(g, part, t1, o1, y1), spot(g, part, t0, o1, y1), color, data);
}

function clamp01(t: f32): f32 { return Mathf.min(Mathf.max(t, 0), 1); }

// The wall outside, the roof, and the name over the way in.
function shell(m: Mesh, g: Ground, s: Side, part: i32, club: i32): void {
    let bent = part % 2 == 1;
    let n = bent ? 6 : g.cut > 0 ? 12 : 1;
    let way = bent ? 2 : part % 4 == 0 ? 0 : 1;
    let edge = rgb(g.edge);
    for (let k = 0; k < n; k++) {
        let t0 = <f32>k / <f32>n;
        let t1 = <f32>(k + 1) / <f32>n;
        let y0 = topAt(g, s, part, t0);
        let y1 = topAt(g, s, part, t1);
        let back = s.back;
        m.quad(spot(g, part, t0, back, 0), spot(g, part, t1, back, 0), spot(g, part, t1, back, y1), spot(g, part, t0, back, y0), rgb(g.wall), pack(g.skin, 5, way, 0));
        if (!g.roofed) {
            m.bar(spot(g, part, t0, back, y0), spot(g, part, t1, back, y1), 0.14, 6, rgb(0xFFC93C), pack(Stuff.plain, 4, 0, 0));
            continue;
        }
        // Up a little from the wall, then in over the seats.
        let d0 = y0 + 0.7;
        let d1 = y1 + 0.7;
        let f0 = d0 + s.dip;
        let f1 = d1 + s.dip;
        let roof = pack(Stuff.roof, 8, way, 0);
        m.quad(spot(g, part, t0, s.roof, f0), spot(g, part, t1, s.roof, f1), spot(g, part, t1, back + 0.9, d1), spot(g, part, t0, back + 0.9, d0), rgb(g.roof), roof);
        m.quad(spot(g, part, t0, s.roof, f0 - 0.75), spot(g, part, t1, s.roof, f1 - 0.75), spot(g, part, t1, s.roof, f1 + 0.05), spot(g, part, t0, s.roof, f0 + 0.05), edge, pack(Stuff.plain, 9, 0, 0));
        m.quad(spot(g, part, t0, back + 0.9, d0 - 0.75), spot(g, part, t1, back + 0.9, d1 - 0.75), spot(g, part, t1, back + 0.9, d1), spot(g, part, t0, back + 0.9, d0), edge, pack(Stuff.plain, 9, 0, 0));
        // Rows of lamps under the front of the roof.
        m.quad(spot(g, part, t0 + 0.1 / <f32>n, s.roof + 0.2, f0 - 0.55), spot(g, part, t1 - 0.1 / <f32>n, s.roof + 0.2, f1 - 0.55), spot(g, part, t1 - 0.1 / <f32>n, s.roof + 0.9, f1 - 0.4), spot(g, part, t0 + 0.1 / <f32>n, s.roof + 0.9, f0 - 0.4), rgb(0xFFF8E0), pack(Stuff.lamp, 9, way, 0));
    }
    if (g.roofed) {
        // The ends of a roof that stands alone.
        for (let e = 0; e < 2; e++) {
            let y = topAt(g, s, part, <f32>e) + 0.7;
            let t: f32 = <f32>e;
            m.quad(spot(g, part, t, s.roof, y + s.dip - 0.75), spot(g, part, t, s.back + 0.9, y - 0.75), spot(g, part, t, s.back + 0.9, y), spot(g, part, t, s.roof, y + s.dip), edge, pack(Stuff.plain, 9, 0, 0));
        }
    }
    if (part % 4 == 0 || part == g.tunnel) {
        letter(m, g, part, 0.5, s.back + 1.0, Mathf.min(s.top * 0.72, 13), 2.6, g.outside, g.ink, false);
        badge(m, g, part, 0.5, s.back + 1.0, Mathf.min(s.top * 0.72, 13) - 4.6, 5.2, club, false);
        // Doors.
        for (let d = -3; d <= 3; d++) {
            let t = 0.5 + <f32>d * 0.075;
            m.quad(spot(g, part, t - 0.022, s.back + 0.05, 0), spot(g, part, t + 0.022, s.back + 0.05, 0), spot(g, part, t + 0.022, s.back + 0.05, 3.0), spot(g, part, t - 0.022, s.back + 0.05, 3.0), rgb(g.front), pack(Stuff.plain, 6, 0, 0));
        }
    }
}

// A line of letters `tall` metres high; to be read from the grass, or from outside.
export function letter(m: Mesh, g: Ground, part: i32, t: f32, out: f32, y: f32, tall: f32, sign: Sign, ink: Ink, inside: bool = true): void {
    let half = tall * kSignRatio * kSignSpan[sign] * 0.5 / length(g, part);
    let s: f32 = inside ? 1 : -1;
    write(m, spot(g, part, t - s * half, out, y - tall * 0.5), spot(g, part, t + s * half, out, y - tall * 0.5), tall, sign, ink);
}

// The same between two points, which are its lower corners.
export function write(m: Mesh, a: Vector, b: Vector, tall: f32, sign: Sign, ink: Ink): void {
    face(m, a, b, tall, <u32>(kSignSpan[sign] * 255), pack(Stuff.sign, 6, sign, ink));
}

export function badge(m: Mesh, g: Ground, part: i32, t: f32, out: f32, y: f32, size: f32, club: i32, inside: bool): void {
    let half = (inside ? size : -size) * 0.5 / length(g, part);
    face(m, spot(g, part, t - half, out, y - size * 0.5), spot(g, part, t + half, out, y - size * 0.5), size, 255, pack(Stuff.badge, 6, club, 0));
}

// A standing board that carries its place in a picture instead of a colour.
export function face(m: Mesh, a: Vector, b: Vector, tall: f32, wide: u32, data: u32): void {
    let up = Vector.xyz(0, tall, 0);
    let n = Vector.cross3(b - a, up).normalized();
    let i = m.vertex(a, n, 0xFF00, data);
    m.vertex(b, n, 0xFF00 | wide, data);
    m.vertex(b + up, n, wide, data);
    m.vertex(a + up, n, 0, data);
    m.tri(i, i + 1, i + 2);
    m.tri(i, i + 2, i + 3);
}

// A box between two corners.
export function box(m: Mesh, a: Vector, b: Vector, color: u32, data: u32): void {
    let p: Array<Vector> = [];
    for (let i = 0; i < 8; i++) {
        p.push(Vector.xyz((i & 1) != 0 ? b.x : a.x, (i & 2) != 0 ? b.y : a.y, (i & 4) != 0 ? b.z : a.z));
    }
    let c = rgb(color);
    m.quad(p[4], p[5], p[7], p[6], c, data);
    m.quad(p[1], p[0], p[2], p[3], c, data);
    m.quad(p[5], p[1], p[3], p[7], c, data);
    m.quad(p[0], p[4], p[6], p[2], c, data);
    m.quad(p[6], p[7], p[3], p[2], c, data);
    m.quad(p[0], p[1], p[5], p[4], c, data);
}

// ---- The players' way out, with a bench to either side ----

// The place in front of the mouth of the tunnel.
export function mouth(g: Ground, out: f32): Vector {
    return spot(g, g.tunnel, 0.5 + g.tunnelAt / length(g, g.tunnel), out, 0);
}

// The way someone walks who comes out of it, as Actor.facing.
export function outward(g: Ground): f32 {
    let n = away(g.tunnel, 0.5);
    return Mathf.atan2(-n.x, -n.z);
}

function tunnel(m: Mesh, g: Ground, club: i32): void {
    let k = g.tunnel;
    let long = length(g, k);
    let mid = 0.5 + g.tunnelAt / long;
    let w = 1.9 / long;
    let deep: f32 = 5.4;
    let high: f32 = 2.9;
    let near: f32 = -0.9;
    let side = rgb(g.front == 0xF1EEE6 ? 0xC8202F : g.front);
    let dark = rgb(0x14141E);
    let data = pack(Stuff.plain, 10, 0, 0);
    let inner = pack(Stuff.lamp, 11, 0, 0);
    for (let s: f32 = -1; s < 2; s += 2) {
        let t = mid + s * w;
        let e = mid + s * (w + 0.35 / long);
        m.quad(spot(g, k, t, near, 0), spot(g, k, t, deep, 0), spot(g, k, t, deep, high), spot(g, k, t, near, high), rgb(0x2B2E3E), inner);
        m.quad(spot(g, k, e, near, 0), spot(g, k, e, deep, 0), spot(g, k, e, deep, high + 0.8), spot(g, k, e, near, high + 0.8), side, data);
        m.quad(spot(g, k, t, near, 0), spot(g, k, e, near, 0), spot(g, k, e, near, high + 0.8), spot(g, k, t, near, high + 0.8), side, data);
        // A bench under a bent roof, behind the line.
        for (let i = 0; i < 6; i++) {
            let a = mid + s * (4.2 + <f32>i * 1.1) / long;
            let b = mid + s * (4.2 + <f32>i * 1.1 + 0.95) / long;
            m.quad(spot(g, k, a, -0.75, 0.42), spot(g, k, b, -0.75, 0.42), spot(g, k, b, -0.30, 0.42), spot(g, k, a, -0.30, 0.42), rgb(g.seat), data);
            m.quad(spot(g, k, a, -0.30, 0.42), spot(g, k, b, -0.30, 0.42), spot(g, k, b, -0.20, 1.35), spot(g, k, a, -0.20, 1.35), rgb(g.seat), data);
        }
        let a = mid + s * 4.0 / long;
        let b = mid + s * 10.9 / long;
        m.quad(spot(g, k, a, -0.12, 0), spot(g, k, b, -0.12, 0), spot(g, k, b, -0.12, 1.9), spot(g, k, a, -0.12, 1.9), rgb(0x5C7890), pack(Stuff.glass, 12, 1, 0));
        m.quad(spot(g, k, a, -1.2, 2.15), spot(g, k, b, -1.2, 2.15), spot(g, k, b, -0.12, 1.9), spot(g, k, a, -0.12, 1.9), rgb(0xDDE6EE), data);
    }
    m.quad(spot(g, k, mid - w, near, high), spot(g, k, mid + w, near, high), spot(g, k, mid + w, deep, high), spot(g, k, mid - w, deep, high), rgb(0x2B2E3E), inner);
    m.quad(spot(g, k, mid - w, deep, 0), spot(g, k, mid + w, deep, 0), spot(g, k, mid + w, deep, high), spot(g, k, mid - w, deep, high), dark, inner);
    let o = 0.35 / long;
    m.quad(spot(g, k, mid - w - o, near, high), spot(g, k, mid + w + o, near, high), spot(g, k, mid + w + o, near, high + 0.8), spot(g, k, mid - w - o, near, high + 0.8), side, data);
    m.quad(spot(g, k, mid - w - o, near, high + 0.8), spot(g, k, mid + w + o, near, high + 0.8), spot(g, k, mid + w + o, deep, high + 0.8), spot(g, k, mid - w - o, deep, high + 0.8), side, data);
    badge(m, g, k, mid, near - 0.05, high + 0.55, 1.5, club, true);
}

// ---- The streets round it ----

export function houses(m: Mesh): void {
    seed = 31;
    let walls: Array<u32> = [0xB4634A, 0xD8C3A0, 0x8E5440, 0xC98A62, 0xA9A9B4, 0xE2D6BE];
    let tiles: Array<u32> = [0x5A4A56, 0x7A4438, 0x4E5668];
    for (let row = 0; row < 4; row++) {
        let ax = 78 + <f32>row * 24;
        let az = 76 + <f32>row * 24;
        for (let side = 0; side < 4; side++) {
            let half: f32 = (side < 2 ? ax : az) + 10;
            for (let u = -half; u < half; u += 12) {
                if (random() < 0.10 || Mathf.abs(u + 5) < 15) { // a gap, and the street
                    continue;
                }
                let w = 8.5 + random() * 2.5;
                let tall = 5.5 + random() * 3.5 + <f32>row * 0.8;
                let out: f32 = side < 2 ? az : ax;
                let s: f32 = side % 2 == 0 ? -1 : 1;
                let x = side < 2 ? u : s * out;
                let z = kLong * 0.5 + (side < 2 ? s * out : u);
                house(m, x, z, w, 9, tall, pick(walls), pick(tiles), side < 2);
            }
        }
    }
}

export function house(m: Mesh, x: f32, z: f32, w: f32, deep: f32, tall: f32, wall: u32, tile: u32, across: bool): void {
    let hx = (across ? w : deep) * 0.5;
    let hz = (across ? deep : w) * 0.5;
    let c = rgb(wall);
    let sides = pack(Stuff.houses, 13, across ? 0 : 1, 0);
    let ends = pack(Stuff.houses, 13, across ? 1 : 0, 0);
    let p = Vector.xyz(x - hx, 0, z - hz);
    let q = Vector.xyz(x + hx, 0, z - hz);
    let r = Vector.xyz(x + hx, 0, z + hz);
    let s = Vector.xyz(x - hx, 0, z + hz);
    let up = Vector.xyz(0, tall, 0);
    m.quad(p, q, q + up, p + up, c, across ? sides : ends);
    m.quad(s, r, r + up, s + up, c, across ? sides : ends);
    m.quad(p, s, s + up, p + up, c, across ? ends : sides);
    m.quad(q, r, r + up, q + up, c, across ? ends : sides);
    let ridge = Vector.xyz(0, tall + 2.6, 0);
    let a = across ? (p + s) * 0.5 + ridge : (p + q) * 0.5 + ridge;
    let b = across ? (q + r) * 0.5 + ridge : (s + r) * 0.5 + ridge;
    let t = rgb(tile);
    let flat = pack(Stuff.plain, 14, 0, 0);
    if (across) {
        m.quad(p + up, q + up, b, a, t, flat);
        m.quad(r + up, s + up, a, b, t, flat);
        m.quad(p + up, a, s + up, s + up, c, flat);
        m.quad(q + up, r + up, b, b, c, flat);
    } else {
        m.quad(p + up, a, b, s + up, t, flat);
        m.quad(q + up, r + up, b, a, t, flat);
        m.quad(p + up, q + up, a, a, c, flat);
        m.quad(s + up, b, r + up, r + up, c, flat);
    }
}

// ---- What stands out of each of them ----

function truss(m: Mesh, a: Vector, b: Vector, tall: f32, step: f32, radius: f32, color: u32): void {
    let up = Vector.xyz(0, tall, 0);
    let c = rgb(color);
    let d = pack(Stuff.plain, 12, 0, 0);
    m.bar(a, b, radius, 5, c, d);
    m.bar(a + up, b + up, radius, 5, c, d);
    let n = <i32>Mathf.max(2, Mathf.round((b - a).length() / step));
    for (let i = 0; i < n; i++) {
        let p = Vector.lerp(a, b, <f32>i / <f32>n);
        let q = Vector.lerp(a, b, (<f32>i + 0.5) / <f32>n) + up;
        let r = Vector.lerp(a, b, <f32>(i + 1) / <f32>n);
        m.bar(p, q, radius * 0.6, 4, c, d);
        m.bar(q, r, radius * 0.6, 4, c, d);
    }
}

// Girders over the roof, from its front edge up and back to the wall.
function ribs(m: Mesh, g: Ground, part: i32, every: f32, tall: f32, color: u32): void {
    let s = g.sides[part];
    let n = part % 2 == 1 ? 3 : <i32>Mathf.round(length(g, part) / every);
    let c = rgb(color);
    let d = pack(Stuff.plain, 12, 0, 0);
    for (let i = 0; i <= n; i++) {
        let t = <f32>i / <f32>n;
        let y = topAt(g, s, part, t) + 0.8;
        let front = spot(g, part, t, s.roof + 0.4, y + s.dip);
        let back = spot(g, part, t, s.back + 0.9, y);
        let peak = spot(g, part, t, s.back - 3.4, y + tall);
        m.bar(front, peak, 0.17, 5, c, d);
        m.bar(peak, back, 0.17, 5, c, d);
        m.bar(peak, spot(g, part, t, s.back - 3.4, y - 0.4), 0.12, 4, c, d);
        let half = Vector.lerp(front, peak, 0.5);
        m.bar(half, spot(g, part, t, (s.roof + s.back - 3.4) * 0.5, y + s.dip * 0.5), 0.10, 4, c, d);
    }
}

function screen(m: Mesh, g: Ground, part: i32, club: i32): void {
    let s = g.sides[part];
    let y = topAt(g, s, part, 0.5) + s.dip - 5.4;
    let a = spot(g, part, 0.16, s.roof + 3.4, y);
    let b = spot(g, part, 0.84, s.roof + 3.4, y);
    let up = Vector.xyz(0, 4.6, 0);
    m.quad(a, b, b + up, a + up, rgb(g.colors[0]), pack(Stuff.lamp, 10, 0, 0));
    let n = (b - a).normalized();
    let mid = (a + b) * 0.5 + Vector.xyz(0, 0.4, 0) + Vector.cross3(n, Vector.xyz(0, 1, 0)) * 0.08;
    face(m, mid - n * 1.9, mid + n * 1.9, 3.8, 255, pack(Stuff.badge, 6, club, 0));
}

function girders(m: Mesh, g: Ground, club: i32): void {
    let steel: u32 = 0xF2F2EE;
    switch (club) {
        case 0: { // masts with lamps
            for (let i = 1; i < 8; i += 2) {
                let p = spot(g, i, 0.5, 11, 0);
                let up = Vector.xyz(0, 17, 0);
                m.bar(p, p + up, 0.24, 7, rgb(0xE8E4DA), pack(Stuff.plain, 4, 0, 0));
                let along = Vector.cross3(away(i, 0.5), Vector.xyz(0, 1, 0)) * 2.2;
                for (let r = 0; r < 3; r++) {
                    let q = p + Vector.xyz(0, 16.2 + <f32>r, 0) - away(i, 0.5) * 0.3;
                    m.quad(q - along, q + along, q + along + Vector.xyz(0, 0.8, 0), q - along + Vector.xyz(0, 0.8, 0), rgb(0xFFF6D8), pack(Stuff.lamp, 4, 0, 0));
                }
            }
            break;
        }
        case 1: { // rakers over the East Stand, one long girder along the west
            ribs(m, g, 2, 9, 3.2, 0x8E97A2);
            let w = g.sides[6];
            truss(m, spot(g, 6, 0.02, w.roof + 2, w.top + 0.2), spot(g, 6, 0.98, w.roof + 2, w.top + 0.2), 2.6, 4.4, 0.20, steel);
            screen(m, g, 7, club);
            screen(m, g, 3, club);
            break;
        }
        case 2: { // twelve masts, and the cables that hold the roof
            for (let part = 0; part < 8; part++) {
                let bent = part % 2 == 1;
                let s = g.sides[part];
                for (let i = 0; i < (bent ? 1 : 2); i++) {
                    let t: f32 = bent ? 0.5 : i == 0 ? 0.22 : 0.78;
                    let y = topAt(g, s, part, t);
                    let foot = spot(g, part, t, s.back + 1.2, 0);
                    let head = spot(g, part, t, s.back + 4.6, y + 11);
                    m.bar(foot, head, 0.34, 7, rgb(steel), pack(Stuff.plain, 12, 0, 0));
                    for (let c = -2; c <= 2; c++) {
                        let u = clamp01(t + <f32>c * (bent ? <f32>0.24 : 0.12));
                        m.bar(head, spot(g, part, u, s.roof + 0.2, topAt(g, s, part, u) + 0.8 + s.dip), 0.055, 4, rgb(0xE6EBEE), pack(Stuff.plain, 12, 0, 0));
                    }
                    m.bar(head, spot(g, part, t, s.back + 11, 0), 0.07, 4, rgb(0xE6EBEE), pack(Stuff.plain, 12, 0, 0));
                }
            }
            screen(m, g, 7, club);
            screen(m, g, 3, club);
            break;
        }
        case 3: { // the girder that made the Main Stand possible
            let s = g.sides[2];
            truss(m, spot(g, 2, -0.02, s.roof + 6, s.top + 1.6), spot(g, 2, 1.02, s.roof + 6, s.top + 1.6), 4.2, 6.0, 0.30, 0xC8202F);
            for (let i = 0; i < 2; i++) {
                let t: f32 = i == 0 ? -0.02 : 1.02;
                m.bar(spot(g, 2, t, s.roof + 6, 0), spot(g, 2, t, s.roof + 6, s.top + 5.8), 0.5, 7, rgb(0xC8202F), pack(Stuff.plain, 12, 0, 0));
            }
            break;
        }
        case 4: {
            for (let part = 0; part < 8; part++) {
                ribs(m, g, part, 7.5, part == 2 ? 4.6 : 3.4, steel);
            }
            break;
        }
        case 5: { // two girders from end to end, two across, and the clock
            let s = g.sides[0];
            let y = s.top + 0.9 + s.dip;
            for (let i: f32 = -1; i < 2; i += 2) {
                let x = i * (kX + s.roof + 0.6);
                truss(m, Vector.xyz(x, y, kZ0 - 24), Vector.xyz(x, y, kZ1 + 24), 4.6, 7, 0.30, steel);
            }
            truss(m, Vector.xyz(-kX - 5, y, kZ0 - s.roof), Vector.xyz(kX + 5, y, kZ0 - s.roof), 3.4, 6, 0.22, steel);
            truss(m, Vector.xyz(-kX - 5, y, kZ1 + s.roof), Vector.xyz(kX + 5, y, kZ1 + s.roof), 3.4, 6, 0.22, steel);
            let q = spot(g, 0, 0.5, s.roof - 0.3, y - 5.0);
            box(m, q + Vector.xyz(-2.5, -0.1, -0.5), q + Vector.xyz(2.5, 4.7, -0.05), 0xC8202F, pack(Stuff.plain, 10, 0, 0));
            face(m, q + Vector.xyz(-2.2, 0.1, 0), q + Vector.xyz(2.2, 0.1, 0), 4.4, 255, pack(Stuff.clock, 6, 0, 0));
            screen(m, g, 7, club);
            screen(m, g, 3, club);
            break;
        }
        default: break;
    }
}

// ---- The people ----

export class Block {
    first: i32 = 0;
    count: i32 = 0;
    at: Vector = Vector.xyz(0, 0, 0);
    wide: f32 = 0;        // everybody is within this many metres of its middle
    near: bool = false;   // in the end behind the camera of a match
    legs: bool = false;   // seen down to their feet
}

function blocksIn(g: Ground, part: i32): i32 {
    return part % 2 == 1 ? 3 : <i32>Mathf.round(length(g, part) / 6.5);
}

let seed: u32 = 5;

export function random(): f32 {
    seed = seed * 1664525 + 1013904223;
    return <f32>((seed >> 8) & 0xFFFF) / 65536;
}

function pick(from: Array<u32>): u32 {
    return from[<i32>(random() * <f32>from.length) % from.length];
}

export const kSkinTones: Array<u32> = [0xF2BF94, 0xDB9C6A, 0xBD7C4E, 0x8F5A3A, 0xE7AE80, 0x6E4631];
export const kHeads: Array<u32> = [0x241A1E, 0x3A2622, 0x5A3626, 0x1D1820, 0x8A5A34, 0x2C2430, 0xE9DFC8, 0x6A5A50];

// One of the crowd at `p`, who looks along `turn`. `other` marks one of the
// visitors, who wear whatever their team wears.
export function fan(all: Array<u32>, p: Vector, turn: f32, shirt: u32, other: bool, shade: f32): void {
    let t = turn / (Mathf.PI * 2);
    t -= Mathf.floor(t);
    all.push(reinterpret<u32>(p.x));
    all.push(reinterpret<u32>(p.y));
    all.push(reinterpret<u32>(p.z));
    all.push(reinterpret<u32>(random()));
    all.push((rgb(shirt) & 0xFFFFFF) | (<u32>(t * 255) << 24));
    all.push((rgb(pick(kSkinTones)) & 0xFFFFFF) | (other ? 0xFF000000 : 0));
    all.push((rgb(pick(kHeads)) & 0xFFFFFF) | (<u32>(shade * 255) << 24));
}

export function bytesOf(all: Array<u32>): ArrayBuffer {
    let bytes = new ArrayBuffer(all.length * 4);
    let at = changetype<usize>(bytes);
    for (let i = 0; i < all.length; i++) {
        store<u32>(at + <usize>i * 4, all[i]);
    }
    return bytes;
}

// Everybody with a seat, a block after the other. Three in four wear the
// club's colours; the visitors have a corner of the near end.
export function buildPeople(g: Ground, blocks: Array<Block>): ArrayBuffer {
    seed = 5;
    let all: Array<u32> = [];
    let plain: Array<u32> = [0xF6E9CC, 0x33507E, 0x5C5F6E, 0x7A4B7A, 0x8C8274, 0x3E4A44];
    for (let part = 0; part < 8; part++) {
        let s = g.sides[part];
        let bent = part % 2 == 1;
        let n = blocksIn(g, part);
        for (let i = 0; i < s.tiers.length; i++) {
            let tier = s.tiers[i];
            for (let b = 0; b < n; b++) {
                let block = new Block();
                block.first = all.length / 7;
                let guests = part == 5 ? i == 0 : part == 4 && b >= n - 2 && i == 0;
                for (let r = 0; r < tier.rows; r++) {
                    let out = tier.out + (<f32>r + 0.55) * tier.deep;
                    let long = bent ? (g.round + out) * Mathf.PI * 0.5 : length(g, part);
                    let wide = long / <f32>n - 0.85;
                    let seats = <i32>(wide / kSeat);
                    for (let k = 0; k < seats; k++) {
                        if (random() < 0.05) {
                            continue; // nobody came
                        }
                        let along = (<f32>b * long / <f32>n) + 0.42 + (<f32>k + 0.5) * wide / <f32>seats + (random() - 0.5) * 0.14;
                        let t = along / long;
                        if (r >= rowsAt(g, s, i, part, t)) {
                            continue;
                        }
                        if (part == g.tunnel && out < 6.2 && Mathf.abs((t - 0.5) * long - g.tunnelAt) < 2.9) {
                            continue;
                        }
                        let v = away(part, t);
                        let shade = i > 0 || out > 7.5 && g.roofed ? 0.15 + 0.35 * random() : 0.55 + 0.45 * random();
                        let shirt = random() < 0.76 ? g.shirts[<i32>(random() * random() * <f32>g.shirts.length)] : pick(plain);
                        fan(all, spot(g, part, t, out, tier.y + <f32>r * tier.high), Mathf.atan2(-v.x, -v.z), shirt, guests && random() < 0.85, shade);
                    }
                }
                block.count = all.length / 7 - block.first;
                block.at = spot(g, part, (<f32>b + 0.5) / <f32>n, (tier.out + tier.end) * 0.5, (tier.y + tier.top) * 0.5 + 0.8);
                block.wide = (block.at - spot(g, part, <f32>b / <f32>n, tier.end, tier.top + 1.4)).length() + 1.5;
                block.near = part >= 3 && part <= 5;
                blocks.push(block);
            }
        }
    }
    assert(kFanStride == 28);
    return bytesOf(all);
}
