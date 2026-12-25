// A player's life, week after week: the league of the six clubs, the cup,
// wages, energy, the papers, his phone, offers, training and what he buys.
// Only numbers and words; careerhud.as draws it, main.as plays the matches.
import { Beard, Eyes, Face, Player, kRatings, kRosters } from "./roster";
import { kKits } from "./kit";
import { Hair, kHairColors, kHairLights } from "./hair";
import { Look } from "./kit";

export const kClubs: i32 = 6;
// The weeks of a season: rounds of the league, 100 for the semi-final, 101 for the final.
export const kCalendar: Array<i32> = [0, 1, 2, 100, 3, 4, 5, 6, 7, 101, 8, 9];
export const kSemi: i32 = 100;
export const kFinal: i32 = 101;

export class Thing {
    constructor(public name: string, public cost: i32, public good: i32, public note: string) {} // cost in thousands
}
// Energy each week, followers in a hundred, and OVR.
export const kHouses: Array<Thing> = [
    new Thing("Rented room", 0, 0, "Thin mattress, one fan"), new Thing("Two-room flat", 25, 4, "Sofa, TV, a balcony"),
    new Thing("Sky condo", 80, 8, "Glass walls over the towers"), new Thing("Terrace house", 180, 12, "Stairs and a car porch"),
    new Thing("Hill bungalow", 420, 16, "A pool of your own"), new Thing("Seaside villa", 1200, 22, "Sunset over the water")];
export const kCars: Array<Thing> = [
    new Thing("On foot", 0, 0, "Good for the legs"), new Thing("Scooter", 6, 2, "Parks anywhere"), new Thing("City hatch", 40, 5, "It starts, mostly"),
    new Thing("Family SUV", 120, 9, "Room for the whole wall"), new Thing("Sports coupe", 380, 16, "Heads turn"), new Thing("Supercar", 1500, 30, "Louder than the crowd")];
export const kBoots: Array<Thing> = [
    new Thing("Old pair", 0, 0, "From school"), new Thing("Speed", 5, 1, "OVR +1, light as paper"), new Thing("Knit", 18, 2, "OVR +2, fits like a sock"),
    new Thing("Signature", 90, 3, "OVR +3, your name on them")];
export const kBootColors: StaticArray<u32> = [0x22242E, 0xFF6A3D, 0x2FC9C0, 0xF7C23C];

export const kRoles: Array<string> = ["Striker", "Winger", "Midfielder"];
export const kSlots: StaticArray<i32> = [9, 10, 6];
export const kSkinTones: StaticArray<u32> = [0xF6D0B4, 0xEBB288, 0xD69A6A, 0xB9784E, 0x8B5638, 0x5F3826];
export const kCuts: Array<Hair> = [
    Hair.fade, Hair.curly, Hair.curtains, Hair.mullet, Hair.braids, Hair.locs, Hair.afro, Hair.buzz, Hair.side, Hair.slick, Hair.quiff, Hair.sponge, Hair.dreads, Hair.bun, Hair.crop, Hair.bald];
export const kBeards: Array<Beard> = [Beard.none, Beard.stubble, Beard.short, Beard.full, Beard.goatee, Beard.moustache, Beard.boxed];
export const kFaceKinds: Array<Face> = [Face.oval, Face.round, Face.square, Face.long, Face.heart, Face.lean];

// ---- The papers ----

export class Source {
    constructor(public name: string, public role: string, public color: u32, public sure: i32) {}
}
export const kSources: Array<Source> = [
    new Source("Rizal Rahim", "Transfer reporter", 0x1F9A94, 95), new Source("Daniel Ong", "Club reporter", 0x3A6FC4, 80),
    new Source("PasaranPemain", "Market values", 0x7A5AC2, 70), new Source("Sukan Harian", "Daily paper", 0xD8402C, 75),
    new Source("Pak Leman", "Coffee shop talk", 0x9A6A34, 25)];

export class Story {
    constructor(public week: i32, public source: i32, public head: string, public body: string, public club: i32) {}
}
export class Post {
    constructor(public who: string, public text: string, public art: i32, public likes: i32, public week: i32) {} // art as in careerhud.as
}
export class Offer {
    constructor(public club: i32, public wage: i32, public years: i32, public fee: i32) {}
}
export class Fixture {
    constructor(public home: i32, public away: i32, public round: i32) {} // of the league, or kSemi and kFinal
    other(me: i32): i32 { return this.home == me ? this.away : this.home; }
}
export class Answer {
    constructor(public text: string, public trust: i32, public fans: i32) {}
}
export class Question {
    constructor(public text: string, public answers: Array<Answer>) {}
}
// How a season ended.
export class Season {
    place: i32 = 0;
    champion: i32 = 0;
    cup: i32 = -1;         // who won it
    boot: string = "";     // most goals, and how many
    bootGoals: i32 = 0;
    best: string = "";     // the player of the season
    prizes: Array<string> = []; // yours
    goals: i32 = 0;
    apps: i32 = 0;
    grew: i32 = 0;
    farewell: bool = false;
}

function clampi(v: i32, a: i32, b: i32): i32 { return v < a ? a : v > b ? b : v; }

export function money(tenths: i32): string { // from tenths of a thousand
    let k = tenths / 10;
    if (k >= 1000) {
        return "RM" + (k / 1000).toString() + "." + (k % 1000 / 100).toString() + "M";
    }
    return "RM" + k.toString() + (k < 100 && tenths % 10 != 0 ? "." + (tenths % 10).toString() : "") + "K";
}

export function many(n: i32): string {
    return n >= 1000000 ? (n / 1000000).toString() + "." + (n % 1000000 / 100000).toString() + "M"
        : n >= 1000 ? (n / 1000).toString() + (n < 100000 ? "." + (n % 1000 / 100).toString() : "") + "K" : n.toString();
}

export class Career {
    on: bool = false;
    // Who he is.
    name: string = "";
    number: i32 = 10;
    role: i32 = 0;
    skin: i32 = 3;
    hair: i32 = 0;
    beard: i32 = 0;
    face: i32 = 0;
    // Where he stands.
    club: i32 = 0;
    season: i32 = 1;
    week: i32 = 0;           // of kCalendar
    age: i32 = 18;
    ovr: i32 = 620;          // in tenths
    pot: i32 = 900;
    cash: i32 = 80;          // in tenths of a thousand
    wage: i32 = 3;           // thousands a week
    years: i32 = 3;
    energy: i32 = 100;
    fans: i32 = 1200;
    trust: i32 = 60;         // of the coach
    house: i32 = 0;
    car: i32 = 0;
    boots: i32 = 0;
    hurt: i32 = 0;           // weeks he cannot play
    // What he has done.
    goals: i32 = 0;          // this season
    apps: i32 = 0;
    allGoals: i32 = 0;
    allApps: i32 = 0;
    leagues: i32 = 0;
    cups: i32 = 0;
    awards: i32 = 0;
    caps: i32 = 0;
    // The season.
    cupRun: i32 = 0;         // 0 before the semi-final, 1 in the final, 2 won, -1 out
    cupWinner: i32 = -1;
    rival: i32 = 1;          // in the semi-final
    last: i32 = 2;           // and in the final
    table: StaticArray<i32> = new StaticArray<i32>(kClubs * 5); // won, drawn, lost, for, against
    scored: StaticArray<i32> = new StaticArray<i32>(kClubs * 11); // league and cup goals of everybody else
    began: i32 = 620;        // his OVR when the season began
    trained: i32 = 0;        // sessions this week
    rested: bool = false;    // things that are done once a week
    ate: bool = false;
    posted: bool = false;
    asked: bool = true;      // the press has had its answer
    question: i32 = 0;
    milestone: i32 = 0;      // of followers, for sponsors
    note: string = "";       // what just happened, for the screen to say once
    news: Array<Story> = [];
    feed: Array<Post> = [];
    offers: Array<Offer> = [];
    results: Array<string> = []; // of the last round, "2^3^1^0": home, away, goals
    form: string = "";
    lastUs: i32 = 0;
    lastThem: i32 = 0;
    lastMine: i32 = 0;
    lastRating: i32 = 0;     // in tenths
    lastOther: i32 = 1;
    lastWon: i32 = 0;        // 1 through on penalties, 2 out on them
    end: Season? = null;     // while the season is being closed
    private dice: u32 = 12345;

    // ---- Chance ----

    random(): f32 {
        this.dice = this.dice * 1664525 + 1013904223;
        return <f32>((this.dice >> 8) & 0xFFFF) / 65536;
    }
    pick(n: i32): i32 { return <i32>(this.random() * <f32>n * 0.99999); }
    private one(of: Array<string>): string { return of[this.pick(of.length)]; }

    // ---- A new life ----

    start(name: string, club: i32, seed: u32): void {
        this.on = true;
        this.name = name.length > 0 ? name : "Rookie";
        this.club = club;
        this.dice = seed * 2654435761 + 99;
        this.draw();
        this.tell(0, "SUDAH SAH! " + this.name + " signs for " + this.clubName(club),
            "It is done. The " + this.age.toString() + "-year-old has put his name on a three-year contract. RM3K a week, shirt number " + this.number.toString() + ".", club);
        this.tell(4, "Who is this new kid?", "My cousin's neighbour saw him play behind the market. Left the whole street on the floor, he says.", club);
        this.share("shah.ejen", "New chapter. Remember this name: " + this.name + ".", 5, 240);
    }

    // The cup, and a clean sheet for everybody.
    private draw(): void {
        for (let i = 0; i < this.table.length; i++) {
            this.table[i] = 0;
        }
        for (let i = 0; i < this.scored.length; i++) {
            this.scored[i] = 0;
        }
        this.rival = (this.club + 1 + this.pick(kClubs - 1)) % kClubs;
        this.last = this.rival;
        while (this.last == this.rival || this.last == this.club) {
            this.last = this.pick(kClubs);
        }
        this.cupRun = 0;
        this.cupWinner = -1;
        this.week = 0;
        this.goals = 0;
        this.apps = 0;
        this.form = "";
        this.results = [];
        this.began = this.ovr;
        this.fresh();
    }

    private fresh(): void {
        this.trained = 0;
        this.rested = false;
        this.ate = false;
        this.posted = false;
    }

    clubName(c: i32): string { return kKits[c].name; }
    get slot(): i32 { return kSlots[this.role]; }
    get power(): i32 { return clampi(this.ovr / 10 + this.boots, 0, 99); } // OVR with his boots on
    get worth(): i32 { // in thousands
        let whole = this.ovr / 10;
        let o = <f32>(whole - 50);
        return <i32>(o * o * o * 0.45 * (this.age < 24 ? 1.5 : this.age < 30 ? <f32>1.15 : 0.6)) / 10 * 10;
    }

    // Him, as the rest of the game knows players.
    get player(): Player {
        let cut = kCuts[this.hair];
        let p = new Player(this.name, this.number, kSkinTones[this.skin]);
        p.hair(cut, kHairColors[<i32>cut], kHairLights[<i32>cut]);
        let b = kBeards[this.beard];
        p.beard(b, b == Beard.none ? 0 : b == Beard.stubble ? <f32>0.45 : 0.72);
        p.brows(1.1, 0.02);
        p.face(kFaceKinds[this.face], 0.35, 0.45, 1.05);
        p.lids(this.face % 2 == 0 ? Eyes.almond : Eyes.plain);
        p.look = new Look();
        p.boot = kBootColors[this.boots];
        if (this.age > 29) {
            p.years(this.age > 33 ? 2 : 1);
        }
        return p;
    }

    // ---- The calendar ----

    // Three matches of a round; the second half of the season the other way round.
    private pair(round: i32, i: i32): Fixture {
        let r = (round + this.season) % 5;
        let a = i == 0 ? r : i == 1 ? (r + 1) % 5 : (r + 2) % 5;
        let b = i == 0 ? 5 : i == 1 ? (r + 4) % 5 : (r + 3) % 5;
        let turn = (r + i + (round >= 5 ? 1 : 0)) % 2 == 1;
        return turn ? new Fixture(b, a, round) : new Fixture(a, b, round);
    }

    // His match in a week, or null for a week without one.
    fixture(week: i32): Fixture? {
        if (week >= kCalendar.length) {
            return null;
        }
        let r = kCalendar[week];
        if (r == kSemi) {
            return this.cupRun >= 0 ? new Fixture(this.club, this.rival, r) : null;
        }
        if (r == kFinal) {
            return this.cupRun == 1 || this.cupRun == 2 ? new Fixture(this.last, this.club, r) : null;
        }
        for (let i = 0; i < 3; i++) {
            let f = this.pair(r, i);
            if (f.home == this.club || f.away == this.club) {
                return f;
            }
        }
        return null;
    }
    get next(): Fixture? { return this.fixture(this.week); }

    points(c: i32): i32 { return this.table[c * 5] * 3 + this.table[c * 5 + 1]; }
    margin(c: i32): i32 { return this.table[c * 5 + 3] - this.table[c * 5 + 4]; }

    // The clubs, the best first.
    get order(): Array<i32> {
        let out: Array<i32> = [];
        for (let c = 0; c < kClubs; c++) {
            let at = 0;
            while (at < out.length && !this.above(c, out[at])) {
                at++;
            }
            out.push(c);
            for (let i = out.length - 1; i > at; i--) {
                out[i] = out[i - 1];
            }
            out[at] = c;
        }
        return out;
    }
    private above(a: i32, b: i32): bool {
        let p = this.points(a) - this.points(b);
        let m = this.margin(a) - this.margin(b);
        return p != 0 ? p > 0 : m != 0 ? m > 0 : this.table[a * 5 + 3] > this.table[b * 5 + 3];
    }
    get place(): i32 { return this.order.indexOf(this.club) + 1; }

    // Who has the most goals: club * 11 + his place, or -1 for you.
    scorers(n: i32): Array<i32> {
        let out: Array<i32> = [];
        let used = new StaticArray<bool>(this.scored.length + 1);
        for (let k = 0; k < n; k++) {
            let best = -2;
            let most = 0;
            for (let i = -1; i < this.scored.length; i++) {
                let g = i < 0 ? this.goals : this.scored[i];
                if (g > most && !used[i + 1]) {
                    most = g;
                    best = i;
                }
            }
            if (best == -2) {
                break;
            }
            used[best + 1] = true;
            out.push(best);
        }
        return out;
    }
    nameOf(i: i32): string {
        if (i < 0) {
            return this.name;
        }
        let r = kRosters[i / 11];
        return r.length > 0 ? r[i % 11].name : kHomeMen[i % 11];
    }
    goalsOf(i: i32): i32 { return i < 0 ? this.goals : this.scored[i]; }

    // ---- Matches ----

    private draws(want: f32): i32 { // goals, about as many as wanted
        let n = 0;
        for (let i = 0; i < 9; i++) {
            n += this.random() * 9 < want ? 1 : 0;
        }
        return n;
    }

    private enter(c: i32, us: i32, them: i32): void {
        let t = this.table;
        t[c * 5 + (us > them ? 0 : us == them ? 1 : 2)]++;
        t[c * 5 + 3] += us;
        t[c * 5 + 4] += them;
    }

    // Shares goals out among the men of a club; forwards get the most.
    private share11(c: i32, n: i32): void {
        for (let i = 0; i < n; i++) {
            let r = this.random();
            let k = r < 0.36 ? 9 : r < 0.56 ? 10 : r < 0.76 ? 8 : r < 0.84 ? 7 : r < 0.91 ? 6 : r < 0.95 ? 5 : r < 0.98 ? 3 : 2;
            if (c == this.club && k == this.slot) {
                k = k == 9 ? 8 : 9; // his own goals are counted elsewhere
            }
            this.scored[c * 11 + k]++;
        }
    }

    private want(a: i32, b: i32, home: bool): f32 {
        return Mathf.max(0.35, 1.35 + <f32>(kRatings[a] - kRatings[b]) * 0.055 + (home ? <f32>0.25 : 0));
    }

    // What would have happened had he played, for those in a hurry.
    sim(): void {
        let f = this.next;
        if (f == null) {
            this.rest();
            return;
        }
        let home = f.home == this.club;
        let foe = f.other(this.club);
        let plays = this.hurt == 0 && this.energy >= 15;
        // One man can carry a small club: he makes goals, and keeps the ball.
        let lift = plays ? <f32>(this.power - 66) * 0.045 : -0.15;
        let us = this.draws(Mathf.max(0.3, this.want(this.club, foe, home) + lift));
        let them = this.draws(Mathf.max(0.3, this.want(foe, this.club, !home) - Mathf.max(0, lift) * 0.35));
        let mine = 0;
        if (plays) {
            let part: f32 = (this.role == 0 ? <f32>0.42 : this.role == 1 ? <f32>0.32 : 0.20) + <f32>(this.power - 65) * 0.006;
            for (let i = 0; i < us; i++) {
                mine += this.random() < part ? 1 : 0;
            }
        }
        let won = false;
        if (f.round >= kSemi && us == them) {
            won = this.random() < 0.5;
        }
        this.played(us, them, mine, won, plays);
        this.energy = clampi(this.energy + 5, 0, 100);
    }

    // His match is over. `won` settles a cup match that ended level.
    played(us: i32, them: i32, mine: i32, won: bool, plays: bool = true): void {
        let f = this.next;
        if (f == null) {
            return;
        }
        let foe = f.other(this.club);
        let through = us > them || (us == them && won);
        this.lastUs = us;
        this.lastThem = them;
        this.lastMine = mine;
        this.lastOther = foe;
        this.lastWon = f.round >= kSemi && us == them ? (won ? 1 : 2) : 0;
        this.form += us > them ? "W" : us < them ? "L" : "D";
        this.share11(this.club, Mathf.max(<f32>(us - mine), 0) as i32);
        this.share11(foe, them);
        this.results = [];
        if (f.round < kSemi) {
            this.enter(this.club, us, them);
            this.enter(foe, them, us);
            this.note1(f, f.home == this.club ? us : them, f.home == this.club ? them : us);
            this.others(f.round);
        } else {
            this.note1(f, f.home == this.club ? us : them, f.home == this.club ? them : us);
        }
        this.lastRating = 0;
        if (plays) {
            this.apps++;
            this.allApps++;
            this.goals += mine;
            this.allGoals += mine;
            let r = 58 + mine * 13 + (us > them ? 7 : us < them ? -6 : 0) + this.pick(9);
            this.lastRating = clampi(r, 40, 100);
            // Better with every match, slower the nearer he is to his best.
            let room = <f32>(this.pot - this.ovr) / 280;
            let grow = (this.age < 30 ? <f32>1 : 0.35) * room * (2 + 2.4 * <f32>clampi(mine, 0, 4) + (us > them ? 1.6 : 0));
            this.ovr = clampi(this.ovr + <i32>(grow + 0.5), 400, this.pot);
            this.energy = clampi(this.energy - 35, 0, 100);
            this.trust = clampi(this.trust + (this.lastRating - 61) / 3, 0, 100);
            let gain = 0.01 + 0.05 * <f32>mine + (us > them ? <f32>0.02 : 0) + <f32>kCars[this.car].good * 0.001;
            this.fans += <i32>(<f32>this.fans * gain) + 40 + mine * 260;
            this.cash += mine * 10 + (us > them ? 8 : 0);
            this.asked = !(mine > 0 || us < them) || this.random() < 0.35;
            this.question = us < them ? 1 : mine > 1 ? 2 : 0;
        }
        this.report(f, foe, us, them, mine, through, plays);
        if (f.round == kSemi) {
            this.cupRun = through ? 1 : -1;
            if (!through) {
                this.cupWinner = this.random() < 0.5 ? this.rival : this.last;
            }
        } else if (f.round == kFinal) {
            this.cupRun = through ? 2 : -1;
            this.cupWinner = through ? this.club : this.last;
            if (through) {
                this.cups++;
                this.cash += 250;
                this.fans += this.fans / 4;
                this.share(this.handle, "We did it. The cup is ours!", 3, this.fans / 3);
            }
        }
        this.close();
    }

    private note1(f: Fixture, a: i32, b: i32): void {
        this.results.push(f.home.toString() + "^" + f.away.toString() + "^" + a.toString() + "^" + b.toString());
    }

    // The rest of the round.
    private others(round: i32): void {
        for (let i = 0; i < 3; i++) {
            let f = this.pair(round, i);
            if (f.home == this.club || f.away == this.club) {
                continue;
            }
            let a = this.draws(this.want(f.home, f.away, true));
            let b = this.draws(this.want(f.away, f.home, false));
            this.enter(f.home, a, b);
            this.enter(f.away, b, a);
            this.share11(f.home, a);
            this.share11(f.away, b);
            this.note1(f, a, b);
        }
    }

    // A week with no match for him: the cup goes on without his club.
    rest(): void {
        if (this.week < kCalendar.length && this.next == null) {
            this.results = [];
            this.note = "A week off";
            this.energy = clampi(this.energy + 15, 0, 100);
            this.close();
        }
    }

    // ---- The end of a week ----

    private close(): void {
        this.cash += this.wage * 10;
        this.energy = clampi(this.energy + 22 + kHouses[this.house].good, 0, 100);
        this.hurt = this.hurt > 0 ? this.hurt - 1 : 0;
        if (this.energy < 32 && this.hurt == 0 && this.random() < 0.30) {
            this.hurt = 1;
            this.tell(1, this.name + " limps out of training", "A tired muscle, says the physio. He will miss the next match. Rest is the cure.", this.club);
        }
        this.fresh();
        this.week++;
        this.sponsors();
        this.market();
        this.gossip();
        if (this.trust < 10 && this.club != 0) {
            // Shown the door: the smallest club takes him.
            this.tell(1, this.clubName(this.club) + " let " + this.name + " go", "The coach has lost faith. " + this.clubName(0) + " offer him a way back.", this.club);
            this.moveTo(new Offer(0, clampi(this.wage / 2, 2, 999), 2, 0));
            this.trust = 50;
        }
        if (this.week >= kCalendar.length) {
            this.finish();
        }
    }

    private sponsors(): void {
        let marks: Array<i32> = [10000, 100000, 1000000];
        let names: Array<string> = ["Kopi Kaw", "Zoom Boots", "Maju Air"];
        let pay: Array<i32> = [15, 120, 900];
        while (this.milestone < 3 && this.fans >= marks[this.milestone]) {
            let i = this.milestone++;
            this.cash += pay[i] * 10;
            this.tell(3, names[i] + " sign up " + this.name, "He has passed " + many(marks[i]) + " followers, and the deal is worth RM" + pay[i].toString() + "K.", this.club);
        }
    }

    // Clubs come calling when he is better than what they have, or than his own club.
    private market(): void {
        for (let i = this.offers.length - 1; i >= 0; i--) {
            if (this.random() < 0.25) {
                this.offers.splice(i, 1);
            }
        }
        let c = this.pick(kClubs);
        let need = kRatings[c] - 14;
        let has = false;
        for (let i = 0; i < this.offers.length; i++) {
            has = has || this.offers[i].club == c;
        }
        if (c != this.club && !has && this.offers.length < 3 && this.power >= need && this.random() < 0.18 + <f32>(this.power - need) * 0.02) {
            let wage = this.fair(c);
            this.offers.push(new Offer(c, wage, 2 + this.pick(4), this.worth));
            this.tell(0, this.clubName(c) + " ask about " + this.name, "Talks have begun. Around " + money(this.worth * 10) + " for the club, RM" + wage.toString() + "K a week for the player. Here we go?", c);
        }
        if (this.years <= 1 && this.week == 8) {
            this.offers.push(new Offer(this.club, <i32>(<f32>this.fair(this.club) * 1.1), 3, 0));
            this.tell(1, this.clubName(this.club) + " want " + this.name + " to stay", "His contract runs out at the end of the season. A new one is on the table.", this.club);
        }
    }

    // A wage for him at a club, in thousands a week.
    fair(c: i32): i32 {
        let whole = this.ovr / 10;
        let o = <f32>(whole - 55);
        return <i32>Mathf.max(2, (0.9 + o * o * 0.115) * (0.55 + <f32>(kRatings[c] - 70) * 0.03));
    }

    // One more round of talks: more money, or they walk away.
    bargain(i: i32): bool {
        let o = this.offers[i];
        let fair = this.fair(o.club);
        if (<f32>o.wage < <f32>fair * 1.45 && this.random() < 0.62) {
            o.wage = <i32>Mathf.ceil(<f32>o.wage * 1.15) as i32;
            this.note = "They go up to RM" + o.wage.toString() + "K a week";
            return true;
        }
        this.note = this.clubName(o.club) + " walk away";
        this.offers.splice(i, 1);
        return false;
    }

    // Signs; true when it is with another club.
    sign(i: i32): bool {
        let o = this.offers[i];
        let moved = o.club != this.club;
        this.moveTo(o);
        return moved;
    }

    private moveTo(o: Offer): void {
        let from = this.club;
        this.wage = o.wage;
        this.years = o.years;
        this.offers = [];
        if (o.club == from) {
            this.tell(1, this.name + " signs again", "RM" + o.wage.toString() + "K a week until he is " + (this.age + o.years).toString() + ". The fans sing his name.", from);
            this.trust = clampi(this.trust + 10, 0, 100);
            return;
        }
        // The goals he has go with him; the cup does not.
        this.club = o.club;
        this.cash += o.wage * 20;
        this.trust = 58;
        this.fans += this.fans / 6 + 1500;
        if (this.cupRun >= 0 && this.cupRun < 2 && this.week <= 9) {
            this.cupRun = -1;
            this.cupWinner = this.last == this.club ? this.last : this.rival;
        }
        this.tell(0, "SUDAH SAH! " + this.name + " to " + this.clubName(o.club),
            "Done deal." + (o.fee > 0 ? " " + money(o.fee * 10) + " to " + this.clubName(from) + "." : "") + " " + o.years.toString() + " years, RM" + o.wage.toString() + "K a week.", o.club);
        this.share(this.handle, "Thank you, " + this.clubName(from) + ". Hello, " + this.clubName(o.club) + ".", 5, this.fans / 4);
    }

    // ---- The season is over ----

    private finish(): void {
        let s = new Season();
        let order = this.order;
        s.champion = order[0];
        s.place = this.place;
        s.cup = this.cupWinner < 0 ? this.last : this.cupWinner;
        s.goals = this.goals;
        s.apps = this.apps;
        s.grew = this.ovr - this.began;
        let top = this.scorers(1);
        if (top.length > 0) {
            s.boot = this.nameOf(top[0]);
            s.bootGoals = this.goalsOf(top[0]);
            s.best = s.boot;
        }
        if (s.place == 1) {
            this.leagues++;
            this.cash += 500;
            s.prizes.push("League champion");
        }
        if (this.cupRun == 2) {
            s.prizes.push("Cup winner");
        }
        if (top.length > 0 && top[0] < 0) {
            s.prizes.push("Golden boot");
            this.awards++;
            this.cash += 100;
        }
        if (this.goals >= 10 || (this.goals >= 7 && s.place <= 2)) {
            s.prizes.push("Player of the season");
            s.best = this.name;
            this.awards++;
            this.cash += 150;
        }
        if (this.age <= 21 && this.goals >= 4) {
            s.prizes.push("Young player of the season");
            this.awards++;
        }
        s.farewell = this.age >= 36;
        this.end = s;
        this.tell(3, this.clubName(s.champion) + " are champions", s.boot + " ends with the most goals, " + s.bootGoals.toString() + ". " + this.clubName(s.cup) + " won the cup.", s.champion);
        if (s.place == 1) {
            this.share(this.handle, "CHAMPIONS! What a season.", 3, this.fans / 3);
        }
    }

    // A year older.
    anew(): void {
        this.end = null;
        this.season++;
        this.age++;
        this.years--;
        if (this.age > 31) {
            this.pot = clampi(this.pot - 14, 500, 990);
            this.ovr = clampi(this.ovr - 6 - (this.age - 31) * 3, 400, this.pot);
        }
        if (this.years <= 0) {
            this.wage = this.fair(this.club);
            this.years = 1;
            this.tell(1, this.clubName(this.club) + " keep " + this.name + " for a year", "No offer came in time, so the club added a season to his contract.", this.club);
        }
        this.energy = 100;
        this.hurt = 0;
        this.draw();
        this.tell(3, "Season " + this.season.toString() + " is here", "Six clubs, ten rounds and a cup. " + this.name + " is " + this.age.toString() + " now.", this.club);
    }

    retire(): void {
        this.on = false;
        this.end = null;
    }

    // ---- A week in the city ----

    // `won` of five in a drill.
    train(won: i32): void {
        this.trained++;
        this.energy = clampi(this.energy - 12, 0, 100);
        let grow = <i32>(<f32>won * 0.9 * Mathf.max(0.25, <f32>(this.pot - this.ovr) / 280) + 0.5);
        this.ovr = clampi(this.ovr + grow, 400, this.pot);
        this.trust = clampi(this.trust + won / 2, 0, 100);
        this.note = won.toString() + " of 5. OVR +" + (grow / 10).toString() + "." + (grow % 10).toString();
    }
    get canTrain(): bool { return this.trained < 2 && this.energy >= 20 && this.hurt == 0; }

    sleep(): void {
        if (!this.rested) {
            this.rested = true;
            this.energy = clampi(this.energy + 18 + kHouses[this.house].good / 2, 0, 100);
            this.note = "Slept like a goalkeeper on a quiet day";
        }
    }

    eat(): void {
        if (!this.ate && this.cash >= 1) {
            this.ate = true;
            this.cash -= 1;
            this.energy = clampi(this.energy + 12, 0, 100);
            this.fans += 60 + this.fans / 200;
            this.note = "Roti canai, teh tarik and three selfies";
        }
    }

    // One of the three shops: 0 houses, 1 cars, 2 boots.
    shop(which: i32): Array<Thing> { return which == 0 ? kHouses : which == 1 ? kCars : kBoots; }
    has(which: i32): i32 { return which == 0 ? this.house : which == 1 ? this.car : this.boots; }
    buy(which: i32, i: i32): bool {
        let t = this.shop(which)[i];
        if (i <= this.has(which) || this.cash < t.cost * 10) {
            return false;
        }
        this.cash -= t.cost * 10;
        if (which == 0) {
            this.house = i;
        } else if (which == 1) {
            this.car = i;
        } else {
            this.boots = i;
        }
        this.fans += this.fans / 50 + t.cost;
        this.share(this.handle, which == 0 ? "New keys. " + t.name + "!" : which == 1 ? "Say hello to the new ride." : "Fresh pair for the weekend.", which == 0 ? 6 : which == 1 ? 7 : 4, this.fans / 6);
        this.note = t.name + " is yours";
        return true;
    }

    // ---- Phone ----

    get handle(): string { return this.name.toLowerCase().split(" ").join(".") + this.number.toString(); }

    private share(who: string, text: string, art: i32, likes: i32): void {
        this.feed.unshift(new Post(who, text, art, likes + this.pick(90), this.season * 100 + this.week));
        while (this.feed.length > 14) {
            this.feed.pop();
        }
    }

    // His own post, once a week: 0 training, 1 the last match, 2 food, 3 a selfie.
    post(kind: i32): void {
        if (this.posted) {
            return;
        }
        this.posted = true;
        let texts: Array<string> = ["No days off.", this.lastMine > 0 ? this.lastMine.toString() + (this.lastMine > 1 ? " goals" : " goal") + " for you lot." : "We go again.", "Breakfast of champions.", "Good light today."];
        let bonus = kind == 1 && this.lastMine > 0 ? 40 : kind == 0 ? 22 : 15 + this.pick(18);
        let more = this.fans * bonus / 1000 + 50;
        this.fans += more;
        this.share(this.handle, texts[kind], kind, this.fans / 7);
        this.note = "+" + many(more) + " followers";
        this.sponsors();
    }

    // ---- Words ----

    tell(source: i32, head: string, body: string, club: i32): void {
        this.news.unshift(new Story(this.season * 100 + this.week, source, head, body, club));
        while (this.news.length > 16) {
            this.news.pop();
        }
    }

    private report(f: Fixture, foe: i32, us: i32, them: i32, mine: i32, through: bool, plays: bool): void {
        let score = us.toString() + "-" + them.toString();
        let me = this.name;
        let mineClub = this.clubName(this.club);
        let other = this.clubName(foe);
        let cup = f.round == kFinal ? "the final" : f.round == kSemi ? "the semi-final" : "";
        let head = mine >= 3 ? "HAT-TRICK! " + me + " tears " + other + " apart"
            : f.round == kFinal ? (through ? mineClub + " lift the cup" : "Heartbreak in the final for " + mineClub)
            : us > them ? (mine > 0 ? me + this.one([" sinks ", " downs ", " too good for "]) + other : mineClub + this.one([" beat ", " see off ", " get past "]) + other)
            : us < them ? other + this.one([" too strong for ", " punish ", " win at the end against "]) + mineClub
            : mineClub + " and " + other + " share it";
        let body = score + (cup.length > 0 ? " in " + cup : "") + (us == them && f.round >= kSemi ? ", and " + (through ? "through" : "out") + " on penalties" : "") + ". "
            + (!plays ? me + " watched from the stands." : mine > 0 ? me + " scored " + (mine == 1 ? "once" : mine.toString() + " times") + " and was given " + this.stars + " out of ten."
            : me + " was given " + this.stars + " out of ten.");
        this.tell(3, head, body, us >= them ? this.club : foe);
        if (plays && this.lastRating >= 85) {
            this.fans += this.fans / 30;
            this.tell(1, me + " is the player of the week", "A " + this.stars + " against " + other + ". Nobody in the league did better.", this.club);
        }
        if (mine > 0) {
            this.share("sepakfc", me + " " + (mine > 2 ? "HAT-TRICK" : mine == 2 ? "at the double" : "on the scoresheet") + " against " + other + ". " + score, mine > 2 ? 3 : 1, this.fans / 5 + 300);
        }
    }
    get stars(): string { return (this.lastRating / 10).toString() + "." + (this.lastRating % 10).toString(); }

    private gossip(): void {
        let r = this.random();
        let top = this.order[0];
        if (this.week == 5 || this.week == 9) {
            this.tell(3, this.clubName(top) + " lead the table", this.points(top).toString() + " points. " + this.clubName(this.club) + " are number " + this.place.toString() + " with " + this.points(this.club).toString() + ".", top);
        }
        if (this.week == 6 && this.ovr >= 710) {
            this.caps++;
            this.fans += this.fans / 8;
            this.tell(1, this.name + " is called up", "The national coach has picked him. Cap number " + this.caps.toString() + ", and the whole kampung is watching.", this.club);
        } else if (r < 0.28) {
            this.tell(2, this.name + " is worth " + money(this.worth * 10) + " now", "OVR " + (this.ovr / 10).toString() + " at " + this.age.toString() + ". Our experts think he can reach " + (this.pot / 10).toString() + ".", this.club);
        } else if (r < 0.52) {
            let c = this.pick(kClubs);
            let s = kRosters[c].length > 0 ? kRosters[c][1 + this.pick(10)].name : kHomeMen[1 + this.pick(10)];
            this.tell(4, this.one([s + " wants to be a chef?", s + " seen at the airport", s + " fell out with the kit man", s + " bought a goat"]),
                this.one(["I heard it from the man who sells the ice. Believe it or don't.", "One hundred per cent true, maybe.", "My sources are two cups of coffee deep."]), c);
        }
    }

    // The press after a match.
    get ask(): Question {
        let k = this.question;
        let them = this.clubName(this.lastOther);
        return k == 1 ? new Question("A bad night against " + them + ". What went wrong?", [
                new Answer("We lose together. Back to work.", 6, 1), new Answer("I did my job.", -7, 3), new Answer("Ask the referee.", -3, 5)])
            : k == 2 ? new Question(this.lastMine.toString() + " goals! Are you the best in the league?", [
                new Answer("The team made it easy.", 6, 2), new Answer("Give me the numbers, then judge.", 0, 4), new Answer("Yes.", -4, 8)])
            : new Question("Another goal. What is the secret?", [
                new Answer("Training, and my mother's rice.", 4, 3), new Answer("I see it before they do.", 0, 4), new Answer("There is no secret. I'm just good.", -3, 6)]);
    }
    answer(i: i32): void {
        let a = this.ask.answers[i];
        this.asked = true;
        this.trust = clampi(this.trust + a.trust, 0, 100);
        this.fans += this.fans * a.fans / 100 + 30;
        this.tell(1, this.name + ": \"" + a.text + "\"", (a.trust > 0 ? "The coach nodded along at the press conference." : a.trust < 0 ? "The coach looked at the ceiling." : "The room wrote it down.") + " The clip is everywhere.", this.club);
        this.note = (a.trust > 0 ? "Coach +" + a.trust.toString() + "   " : a.trust < 0 ? "Coach " + a.trust.toString() + "   " : "") + "Followers up";
    }

    // ---- Keeping it ----

    save(): string {
        let n: Array<i32> = [this.number, this.role, this.skin, this.hair, this.beard, this.face, this.club, this.season, this.week, this.age, this.ovr, this.pot, this.cash,
            this.wage, this.years, this.energy, this.fans, this.trust, this.house, this.car, this.boots, this.hurt, this.goals, this.apps, this.allGoals, this.allApps,
            this.leagues, this.cups, this.awards, this.caps, this.cupRun, this.cupWinner, this.rival, this.last, this.began, this.trained, this.rested ? 1 : 0, this.ate ? 1 : 0,
            this.posted ? 1 : 0, this.asked ? 1 : 0, this.question, this.milestone, this.lastUs, this.lastThem, this.lastMine, this.lastRating, this.lastOther];
        let stories: Array<string> = [];
        for (let i = 0; i < this.news.length; i++) {
            let s = this.news[i];
            stories.push([s.week.toString(), s.source.toString(), clean(s.head), clean(s.body), s.club.toString()].join("^"));
        }
        let posts: Array<string> = [];
        for (let i = 0; i < this.feed.length; i++) {
            let p = this.feed[i];
            posts.push([clean(p.who), clean(p.text), p.art.toString(), p.likes.toString(), p.week.toString()].join("^"));
        }
        let offers: Array<string> = [];
        for (let i = 0; i < this.offers.length; i++) {
            let o = this.offers[i];
            offers.push([o.club.toString(), o.wage.toString(), o.years.toString(), o.fee.toString()].join("^"));
        }
        return ["SFC1", clean(this.name), ints(n), ints(this.table.slice<Array<i32>>()), ints(this.scored.slice<Array<i32>>()), this.dice.toString(),
            this.form, this.results.join("~"), stories.join("~"), posts.join("~"), offers.join("~")].join("|");
    }

    // The life in a string, or null when it is not one of ours.
    static load(text: string): Career? {
        let part = text.split("|");
        if (part.length < 11 || part[0] != "SFC1") {
            return null;
        }
        let n = numbers(part[2]);
        let table = numbers(part[3]);
        let scored = numbers(part[4]);
        if (n.length < 47 || table.length != kClubs * 5 || scored.length != kClubs * 11) {
            return null;
        }
        let c = new Career();
        c.on = true;
        c.name = part[1];
        c.number = clampi(n[0], 1, 99);
        c.role = clampi(n[1], 0, 2);
        c.skin = clampi(n[2], 0, kSkinTones.length - 1);
        c.hair = clampi(n[3], 0, kCuts.length - 1);
        c.beard = clampi(n[4], 0, kBeards.length - 1);
        c.face = clampi(n[5], 0, kFaceKinds.length - 1);
        c.club = clampi(n[6], 0, kClubs - 1);
        c.season = n[7];
        c.week = clampi(n[8], 0, kCalendar.length);
        c.age = n[9];
        c.ovr = n[10];
        c.pot = n[11];
        c.cash = n[12];
        c.wage = n[13];
        c.years = n[14];
        c.energy = n[15];
        c.fans = n[16];
        c.trust = n[17];
        c.house = clampi(n[18], 0, kHouses.length - 1);
        c.car = clampi(n[19], 0, kCars.length - 1);
        c.boots = clampi(n[20], 0, kBoots.length - 1);
        c.hurt = n[21];
        c.goals = n[22];
        c.apps = n[23];
        c.allGoals = n[24];
        c.allApps = n[25];
        c.leagues = n[26];
        c.cups = n[27];
        c.awards = n[28];
        c.caps = n[29];
        c.cupRun = n[30];
        c.cupWinner = n[31];
        c.rival = clampi(n[32], 0, kClubs - 1);
        c.last = clampi(n[33], 0, kClubs - 1);
        c.began = n[34];
        c.trained = n[35];
        c.rested = n[36] == 1;
        c.ate = n[37] == 1;
        c.posted = n[38] == 1;
        c.asked = n[39] == 1;
        c.question = n[40];
        c.milestone = n[41];
        c.lastUs = n[42];
        c.lastThem = n[43];
        c.lastMine = n[44];
        c.lastRating = n[45];
        c.lastOther = clampi(n[46], 0, kClubs - 1);
        for (let i = 0; i < table.length; i++) {
            c.table[i] = table[i];
        }
        for (let i = 0; i < scored.length; i++) {
            c.scored[i] = scored[i];
        }
        c.dice = <u32>parseInt(part[5]);
        c.form = part[6];
        c.results = part[7].length > 0 ? part[7].split("~") : [];
        let stories = part[8].split("~");
        for (let i = 0; i < stories.length; i++) {
            let s = stories[i].split("^");
            if (s.length == 5) {
                c.news.push(new Story(<i32>parseInt(s[0]), clampi(<i32>parseInt(s[1]), 0, kSources.length - 1), s[2], s[3], clampi(<i32>parseInt(s[4]), 0, kClubs - 1)));
            }
        }
        let posts = part[9].split("~");
        for (let i = 0; i < posts.length; i++) {
            let p = posts[i].split("^");
            if (p.length == 5) {
                c.feed.push(new Post(p[0], p[1], <i32>parseInt(p[2]), <i32>parseInt(p[3]), <i32>parseInt(p[4])));
            }
        }
        let offers = part[10].split("~");
        for (let i = 0; i < offers.length; i++) {
            let o = offers[i].split("^");
            if (o.length == 4) {
                c.offers.push(new Offer(clampi(<i32>parseInt(o[0]), 0, kClubs - 1), <i32>parseInt(o[1]), <i32>parseInt(o[2]), <i32>parseInt(o[3])));
            }
        }
        if (c.week >= kCalendar.length) {
            // It was left on the page of the prizes, which have been given.
            c.anew();
        }
        return c;
    }
}

// The men of the club without a real one.
export const kHomeMen: Array<string> = ["Halim", "Azman", "Farid", "Kumar", "Lim", "Syafiq", "Danial", "Ravi", "Hakim", "Iskandar", "Wei Jie"];

function clean(s: string): string { return s.split("|").join(" ").split("~").join(" ").split("^").join(" "); }
function ints(n: Array<i32>): string {
    let out: Array<string> = [];
    for (let i = 0; i < n.length; i++) {
        out.push(n[i].toString());
    }
    return out.join(",");
}
function numbers(s: string): Array<i32> {
    let p = s.split(",");
    let out: Array<i32> = [];
    for (let i = 0; i < p.length; i++) {
        out.push(<i32>parseInt(p[i]));
    }
    return out;
}
