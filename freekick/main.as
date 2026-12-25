// Six scenes. A whole match, eleven against eleven; and on a painted pitch, a
// free kick 22 m out, and duels, one against one or three, on the ball or
// against it. Then see what happens, and again.
import { Context, Layout } from "rive/host";
import { PointerEvent } from "rive/events";
import { ImageFilter, ImageSampler, ImageWrap } from "rive/image";
import { Mat2D } from "rive/mat2d";
import { BlendMode } from "rive/paint";
import { Renderer } from "rive/renderer";
import { Vector } from "rive/vector";
import { Bone } from "./body";
import { Camera } from "./camera";
import { Career, kFinal, kSemi } from "./career";
import { Order, Page } from "./careerhud";
import { Cast, Mood } from "./cast";
import { Cine } from "./cine";
import { Film, Reel, Room, Day, Deal } from "./film";
import { Tap, kCup } from "./filmhud";
import { Fx } from "./fx";
import { Game } from "./game";
import { Ghosts, kShotColors } from "./ghost";
import { Gfx, MeshBuffers, kInfo, kSway, vec4 } from "./gfx";
import { Hair, kHairNames } from "./hair";
import { Hud, kCoral, kTeal } from "./hud";
import { Sleeve, Socks, Wrap, kKits } from "./kit";
import { Rack } from "./locker";
import { playerOf } from "./roster";
import { Chance, Ending, Stage } from "./match";
import { Kind, Step } from "./piece";
import { Actor } from "./actor";
import { Mesh, pack } from "./mesh";
import { Net } from "./net";
import {
    Ball, Shot, clampf, kick, kStep, kBallRadius, kGoalHalf, kGoalHeight, kShotDistance, kHitKeeper, kHitPost, kHitWall,
} from "./physics";
import { Act, Duel, News } from "./duel";
import { Sound } from "./sound";
import { Store } from "./store";
import { kRunNames } from "./runup";

enum Phase { aim = 0, run = 1, fly = 2, done = 3, duel = 4, dress = 5, match = 6, film = 7, life = 8 }

const kSpotX: f32 = -2.6;
const kPullMin: f32 = 24;
const kPullMax: f32 = 170;
const kTrail: i32 = 150;
const kScenes: Array<string> = ["Free kick", "Attack 1 v 1", "Attack 1 v 3", "Defend 1 v 1", "Defend 1 v 3", "Full match", "Penalty", "Corner", "Shoot-out"];
const kMatch: i32 = 5;
const kHeld: f32 = 1.0;   // seconds the match stands still before it goes to a scene
const kBurst: f32 = 0.32; // seconds the burst of a strike lasts

export class Main extends Layout {
    gfx: Gfx? = null;
    hud: Hud? = null;
    camera: Camera = new Camera(); // of the free kick and the painting: it never moves
    cine: Cine = new Cine();       // what is seen
    papered: bool = false;
    dug: f32 = 0;
    fx: Fx = new Fx();
    ghosts: Ghosts = new Ghosts();
    burst: f32 = 9;    // since the strike, in seconds
    shotAt: Vector = Vector.xyz(0, 0, 0);
    ball: Ball = new Ball();
    coming: Ball = new Ball(); // the flight worked out before the run-up
    net: Net = new Net();
    cast: Cast = new Cast(kSpotX, Mathf.sqrt(kShotDistance * kShotDistance - kSpotX * kSpotX));
    sampler: ImageSampler = ImageSampler(ImageWrap.clamp, ImageWrap.clamp, ImageFilter.bilinear);
    spotZ: f32 = 0;
    scene: i32 = kMatch; // of kScenes
    duel: Duel;
    game: Game;
    film: Film;
    tapped: Tap = Tap.none;  // the button under the finger, of a film or before a match
    was: i32 = 0;            // the kit when the locker was opened
    met: Array<i32> = [];    // who has signed already
    counted: bool = false;   // the match is in the club's record
    sound: Sound? = null;
    onSound: bool = false;
    next: bool = false; // the wipe hides the turn to your own goal
    visit: Chance = Chance.none; // the match has gone to one of the other scenes
    held: f32 = 0;      // seconds since it stood still for that
    hero: i32 = 0;      // your man in the match who is in it
    foes: Array<i32> = [];
    waves: i32 = 0;    // duels finished, to know when to stop helping
    finger: Vector = Vector.xy(0, 0);
    last: Vector = Vector.xy(0, 0); // and where it was before, on a corner

    // A career.
    living: bool = false;
    store: Store = new Store();
    kept: string = "";       // the life as it was last kept
    drilling: bool = false;  // a training on the painted pitch
    shots: i32 = 0;
    good: i32 = 0;
    blown: f32 = 0;          // since the last whistle
    deciding: bool = false;  // a cup match on penalties
    ours: i32 = 0;
    them: i32 = 0;
    own: i32 = 0;

    phase: Phase = Phase.aim;
    clock: f32 = 0;
    age: f32 = 0;      // since the phase began
    rest: f32 = 0;     // time the physics still owes
    joy: f32 = 0;      // of the crowd
    joyWant: f32 = 0;
    flash: f32 = 0;
    kicks: i32 = 0;

    // The pull.
    dragging: bool = false;
    pointer: f64 = 0;
    grab: Vector = Vector.xy(0, 0);
    slice: i32 = -1;
    onFoot: bool = false;
    tag: i32 = 0;
    cut: i32 = <i32>Hair.fade;
    style: i32 = 0;
    door: bool = false;
    turn: f32 = 0;     // how he stands in the locker, 0 to face you
    turning: f32 = 0;  // radians a second
    aimX: f32 = 0;
    aimZ: f32 = -1;
    power: f32 = 0;

    // The shot.
    inside: bool = false;
    past: bool = false;
    hits: i32 = 0;
    idle: f32 = 0;
    trailX: StaticArray<f32> = new StaticArray<f32>(kTrail);
    trailY: StaticArray<f32> = new StaticArray<f32>(kTrail);
    trailZ: StaticArray<f32> = new StaticArray<f32>(kTrail);
    trailCount: i32 = 0;
    trailFade: f32 = 1;

    constructor() {
        super();
        this.duel = new Duel(this.cast);
        this.game = new Game(this.cast);
        this.film = new Film(this.game, this.cast);
        this.film.fx = this.fx;
    }

    override init(context: Context): bool {
        this.store.open(context);
        if (this.gfx != null) {
            return true; // only the page has come later
        }
        this.spotZ = Mathf.sqrt(kShotDistance * kShotDistance - kSpotX * kSpotX);
        let gfx = Gfx.create(context, this.net);
        let hud = Hud.create(context);
        if (gfx == null || hud == null) {
            context.log("free kick: no GPU canvas, shader or font");
            return false;
        }
        this.gfx = gfx;
        this.hud = hud;
        this.sound = new Sound(context);
        this.game.sound = this.sound;
        this.film.sound = this.sound;
        hud.locker.badges = gfx.badges;
        let ball = new Mesh();
        ball.egg(Vector.xyz(0, 0, 0), kBallRadius, kBallRadius, kBallRadius, 28, 18, pack(0, 0, 255, 0), pack(11, 0, 0, 0));
        gfx.meshes[0] = new MeshBuffers(ball);

        this.cast.build(gfx);
        hud.look = this.cast.look;
        this.name(hud);
        hud.run.set(kRunNames[this.style]);
        hud.party.set("Surprise");
        hud.play.set(kScenes[this.scene]);

        // Behind the ball on its line to the goal; tools/paint.py has the same.
        let to = Vector.xyz(-kSpotX, 0, -this.spotZ).normalized();
        let eye = Vector.xyz(kSpotX, 0, this.spotZ) - to * 12 + Vector.xyz(0, 3.4, 0);
        this.camera.look(eye, eye + Vector.xyz(to.x, -0.129, to.z));
        this.reset();
        return true;
    }

    override resize(width: f64, height: f64, scale: f64): void {
        if (width <= 0 || height <= 0) {
            return;
        }
        this.camera.resize(<f32>width, <f32>height);
        this.cine.camera.resize(<f32>width, <f32>height);
        this.duel.camera.resize(<f32>width, <f32>height);
        this.game.resize(<f32>width, <f32>height);
        this.film.camera.resize(<f32>width, <f32>height);
        let gfx = this.gfx;
        let hud = this.hud;
        if (gfx != null && hud != null) {
            gfx.resize(<f32>width, <f32>height, <f32>scale);
            hud.resize(<f32>width, <f32>height);
        }
    }

    // The match has found a moment: its men come over to the painted pitch.
    arrive(hud: Hud): void {
        let g = this.game;
        let m = g.match;
        this.scene = <i32>this.visit - 1;
        let free = this.visit == Chance.freeKick;
        this.hero = free && !m.men[g.view.mine].out ? g.view.mine : m.hero;
        this.foes = m.foes;
        let slots: Array<i32> = [this.cast.me.slot, this.cast.keeper.slot];
        let men: Array<Actor> = [g.view.actors[this.hero], g.view.actors[this.scene > 2 ? 0 : 11]];
        for (let i = 0; i < this.foes.length; i++) {
            slots.push(this.cast.wall[i].slot);
            men.push(g.view.actors[this.foes[i]]);
        }
        this.cast.guests(this.gfx!, slots, men);
        this.reset();
        hud.tags = false;
        hud.hint = true;
        hud.ten.set((<i32>this.cast.me.number).toString());
    }

    // What came of it goes into the score, and the play goes on from there.
    settle(result: string): void {
        let foe = this.foes.length > 0 ? this.foes[<i32>Mathf.min(<f32>this.duel.n, <f32>this.foes.length - 1)] : 11;
        let they = this.scene > 2;
        let end = result == "GOAL" || result == "CONCEDED" ? Ending.goal : result == "TAKEN" || result == "WON IT" ? Ending.lost
            : result == "MISSED" && this.past ? Ending.wide : Ending.saved;
        this.game.match.settle(end, end == Ending.lost ? (they ? this.hero : foe) : they ? foe : this.hero);
    }

    // Back in the match, under the paper.
    leave(hud: Hud): void {
        this.cast.home(this.gfx!);
        this.scene = kMatch;
        this.reset(true);
        this.visit = Chance.none;
        hud.duel.guest = false;
        this.name(hud);
    }

    reset(back: bool = false): void {
        let cast = this.cast;
        this.game.view.release();
        this.ball.place(kSpotX, this.spotZ);
        cast.open = this.scene > 0;
        cast.men = this.scene == 0 || this.scene >= kMatch ? 4 : this.scene % 2 == 1 ? 1 : 3;
        cast.spot = Vector.xyz(kSpotX, 0, this.spotZ);
        cast.reset(false);
        this.next = false;
        this.phase = Phase.aim;
        if (this.scene > kMatch) {
            this.phase = Phase.match;
            this.game.practise(this.gfx!, this.hud!.kit, this.scene - kMatch);
        } else if (this.scene == kMatch) {
            this.phase = Phase.match;
            if (back) {
                this.game.back();
            } else {
                this.game.enter(this.gfx!, this.hud!.kit);
            }
        } else if (this.scene > 0) {
            this.duel.start(this.scene <= 2, cast.men);
            this.phase = Phase.duel;
        }
        this.gfx!.match = this.scene >= kMatch;
        this.setUp();
        this.ghosts.clear(cast.me);
        this.burst = 9;
        this.power = 0;
        this.age = 0;
        this.rest = 0;
        this.inside = false;
        this.past = false;
        this.hits = 0;
        this.idle = 0;
        this.joyWant = 0;
        this.papered = false;
        this.trailCount = 0;
        this.trailFade = 1;
        this.dragging = false;
        let hud = this.hud;
        if (hud != null) {
            hud.result = "";
            hud.move = "";
            hud.aiming = false;
            hud.tags = !back && !this.living;
            hud.choosing = this.scene == 0;
            hud.locker.open = 0;
            hud.duel.over = -1;
            hud.duel.guest = this.visit != Chance.none;
            hud.duel.tip = this.waves == 0;
            hud.hint = !back && !hud.before && this.scene != 7 && (this.scene > 0 || this.kicks == 0);
            hud.hintText = this.scene == 0 || this.scene > kMatch ? "Pull back anywhere, let go to shoot" : this.scene == kMatch ? this.game.fresh ? "Tap to kick off" : "Tap to play on" : this.scene <= 2 ? "Tap to run at them" : "Tap when you are ready";
        }
    }

    // The screen before a match: both teams, the cup and the buttons.
    setUp(): void {
        let gfx = this.gfx!;
        let hud = this.hud!;
        hud.before = this.phase == Phase.match && this.game.fresh && !this.game.playing;
        if (hud.before) {
            this.counted = false;
            this.film.show(gfx, Reel.hub);
        } else if (this.film.reel != Reel.none) {
            this.film.stop(gfx);
        }
    }

    // One of its buttons.
    choice(hud: Hud, tap: Tap): void {
        let gfx = this.gfx!;
        if (tap == Tap.career) {
            this.enterLife(hud);
        } else if (tap == Tap.kit) {
            this.open();
        } else if (tap == Tap.rival) {
            this.game.against(gfx, hud.kit);
            this.film.show(gfx, Reel.hub);
        } else if (tap == Tap.sheets || tap == Tap.start) {
            hud.tags = false;
            hud.before = false;
            this.phase = Phase.film;
            this.film.show(gfx, Reel.day, tap == Tap.sheets ? Day.ours : 0, tap == Tap.sheets ? <i32>Day.both : -1);
        }
    }

    // ---- A career ----

    // Into it: where he left it, or a new man.
    enterLife(hud: Hud): void {
        if (this.kept.length == 0) {
            this.kept = this.store.old;
        }
        let old = this.kept.length > 0 ? Career.load(this.kept) : null;
        let desk = hud.desk;
        this.living = true;
        desk.editing = false;
        if (old != null) {
            desk.life = old;
        } else {
            desk.life = new Career();
            desk.seed = <u32>(Math.random() * 1000000) + 1;
        }
        this.showLife(hud, old != null ? Page.home : Page.create);
    }

    // The papers are on the desk again.
    showLife(hud: Hud, page: Page): void {
        this.game.limit = 0;
        this.game.ended = false;
        this.game.view.release();
        this.scene = kMatch;
        this.visit = Chance.none;
        this.drilling = false;
        this.deciding = false;
        this.dragging = false;
        this.phase = Phase.life;
        this.joyWant = 0;
        this.trailCount = 0;
        this.fx.clear();
        hud.before = false;
        hud.tags = false;
        hud.hint = false;
        hud.choosing = false;
        hud.aiming = false;
        hud.count = "";
        hud.result = "";
        hud.move = "";
        hud.locker.open = 0;
        hud.desk.go(page);
        this.shape(hud);
        this.backdrop(hud, true);
    }

    // He as he looks now, among his club's men.
    private shape(hud: Hud): void {
        let c = hud.desk.life;
        let man = c.player;
        hud.kit = c.club;
        this.cast.turn(this.gfx!, man, c.club, c.slot);
        this.film.star = man;
        this.film.club = c.club;
        this.name(hud);
    }

    // The room behind a page.
    private backdrop(hud: Hud, now: bool): void {
        let c = hud.desk.life;
        let f = this.film;
        let p = hud.desk.page;
        // The stadium is for matches and for the end of a season.
        let goods = hud.desk.goods;
        let place = hud.desk.place;
        let room = p == Page.report ? Room.pitch : p == Page.end ? Room.cups : p == Page.league ? Room.hall : p == Page.news || p == Page.press ? Room.press
            : p == Page.shop ? (goods == 0 ? Room.flat : goods == 1 ? Room.cars : Room.boots)
            : p == Page.city ? (place == 1 ? Room.mamak : place == 2 ? Room.flat : Room.city) : p == Page.phone ? Room.flat : Room.locker;
        let glad = p == Page.report ? c.lastUs > c.lastThem || c.lastWon == 1 : p == Page.end && c.end != null && c.end!.prizes.length > 0;
        let shelf = c.leagues + c.cups + c.awards;
        if (!now && f.shot == <i32>room && f.glad == glad && f.house == c.house && f.ride == c.car && f.shelf == shelf) {
            return;
        }
        f.glad = glad;
        f.near = p != Page.report;
        f.house = c.house;
        f.ride = c.car;
        f.shelf = shelf;
        f.show(this.gfx!, Reel.life, <i32>room);
    }

    // Back to the screen of single matches.
    leaveLife(hud: Hud): void {
        this.living = false;
        this.game.limit = 0;
        this.game.away = false;
        this.game.fresh = true;
        hud.film.event = kCup;
        this.cast.turn(this.gfx!, null, hud.kit, 0);
        this.film.stop(this.gfx!);
        this.scene = kMatch;
        hud.play.set(kScenes[kMatch]);
        this.name(hud);
        this.reset();
    }

    // One of the buttons on the papers.
    work(hud: Hud, id: i32): void {
        let desk = hud.desk;
        this.sound!.tick();
        let from = desk.life.club;
        desk.tap(id);
        let order = desk.order;
        desk.order = Order.none;
        if (desk.dirty && desk.page != Page.create && desk.page != Page.keys) {
            this.keep(desk.life);
        }
        desk.dirty = false;
        if (order == Order.leave) {
            this.leaveLife(hud);
            return;
        } else if (order == Order.play) {
            this.fixture(hud);
            return;
        } else if (order == Order.train) {
            this.train(hud, desk.drill);
            return;
        } else if (order == Order.sign) {
            let moved = id == 120 || desk.life.sign(desk.pick);
            this.keep(desk.life);
            this.shape(hud);
            if (moved) {
                this.film.from = id == 120 ? 0 : from;
                hud.film.clear();
                this.phase = Phase.film;
                this.film.show(this.gfx!, Reel.deal);
                return;
            }
            desk.go(Page.home);
        } else if (order == Order.look) {
            this.shape(hud);
            this.backdrop(hud, true);
        } else if (order == Order.sound) {
            let sound = this.sound!;
            sound.on = !sound.on;
            hud.sound = sound.on;
        }
        if (from != desk.life.club) { // let go by his club
            this.shape(hud);
            this.backdrop(hud, true);
        }
        this.backdrop(hud, false);
    }

    // On the training ground, not in a stadium.
    private training(): bool {
        return this.living && !this.deciding && (this.drilling || this.game.limit > 0);
    }

    keep(c: Career): void {
        this.kept = c.on ? c.save() : "";
        this.store.write(this.kept);
    }

    // His match, with the ride to the ground first.
    private fixture(hud: Hud): void {
        let c = hud.desk.life;
        let f = c.next;
        if (f == null) {
            return;
        }
        let g = this.game;
        this.film.stop(this.gfx!);
        g.limit = 0;
        g.fixture(this.gfx!, c.club, f.other(c.club), f.away == c.club, 0.90 + 0.0025 * <f32>(c.power - 50) - (c.energy < 40 ? 0.0015 * <f32>(40 - c.energy) : 0));
        hud.film.event = f.round == kFinal ? "THE CUP FINAL" : f.round == kSemi ? "CUP SEMI-FINAL" : "LEAGUE ROUND " + (f.round + 1).toString();
        this.counted = false;
        this.phase = Phase.film;
        this.film.show(this.gfx!, Reel.day);
    }

    // The last whistle has gone, and a finger wants to go on.
    private whistle(hud: Hud): void {
        let g = this.game;
        let c = hud.desk.life;
        this.ours = g.match.goals[0];
        this.them = g.match.goals[1];
        this.own = g.match.by[c.slot];
        hud.result = "";
        if (this.ours == this.them && c.next != null && c.next!.round >= kSemi) {
            this.deciding = true;
            g.limit = 1;
            g.practise(this.gfx!, c.club, 3);
            hud.wipe = 1;
            hud.hint = true;
            hud.hintText = "Level! It goes to penalties";
            return;
        }
        this.settled(hud, false);
    }

    private settled(hud: Hud, won: bool): void {
        let c = hud.desk.life;
        c.played(this.ours, this.them, this.own, won);
        this.keep(c);
        hud.wipe = 1;
        this.showLife(hud, Page.report);
    }

    // Five tries: 0 penalties, 1 corners, 2 free kicks, 3 one against one.
    private train(hud: Hud, what: i32): void {
        let g = this.game;
        this.film.stop(this.gfx!);
        g.away = false;
        hud.wipe = 1;
        if (what < 2) {
            g.limit = 5;
            this.scene = kMatch + 1 + what;
        } else {
            this.scene = what - 2;
            this.drilling = true;
            this.shots = 0;
            this.good = 0;
            hud.count = "0 / 0";
        }
        this.waves = 0;
        this.kicks = 0;
        this.reset();
    }

    private trained(hud: Hud, good: i32): void {
        let c = hud.desk.life;
        c.train(good);
        this.keep(c);
        hud.wipe = 1;
        this.showLife(hud, Page.city);
    }

    // The next try, if there is one.
    again(): void {
        if (this.drilling && this.shots >= 5) {
            this.cast.reset(true);
            this.cine.stop();
            this.trained(this.hud!, this.good);
        } else {
            this.reset();
        }
    }

    // The locker.
    open(): void {
        this.was = this.hud!.kit;
        this.phase = Phase.dress;
        this.age = 0;
        this.turn = this.cast.me.facing;
        this.turning = 0;
        this.hud!.before = false;
        this.hud!.tags = false;
        this.film.stop(this.gfx!);
    }

    // Out of the locker: into the game, or, for someone new, to his signing.
    leaveLocker(hud: Hud): void {
        let id = hud.kit * 100 + this.cast.star;
        let man = playerOf(hud.kit, this.cast.star);
        if (man == null || hud.kit == this.was || this.met.includes(id)) {
            this.reset();
            return;
        }
        this.met.push(id);
        this.film.star = man;
        this.film.from = this.was;
        this.film.club = hud.kit;
        hud.film.clear();
        hud.locker.open = 0;
        hud.tags = false;
        hud.hint = false;
        this.phase = Phase.film;
        this.film.show(this.gfx!, Reel.deal);
    }

    // A finger on a film: a button, the contract, or on to the next shot.
    touch(hud: Hud, tap: Tap): void {
        let f = this.film;
        if (tap == Tap.skip) {
            f.skip();
        } else if (tap == Tap.wipe) {
            hud.film.clear();
        } else if (f.reel == Reel.deal && f.shot == Deal.contract) {
            if (tap == Tap.go && hud.film.named) {
                this.sound!.cheer();
                f.next();
            }
        } else if (tap == Tap.go || !f.waits) {
            f.next();
        }
        this.sound!.tick();
    }

    // The film is over.
    after(hud: Hud): void {
        let f = this.film;
        let day = f.reel == Reel.day;
        let brief = f.brief;
        f.stop(this.gfx!);
        hud.wipe = 1;
        if (this.living && !day) {
            this.showLife(hud, Page.home);
            return;
        }
        if (!day || brief) {
            this.reset();
            return;
        }
        this.phase = Phase.match;
        hud.choosing = false;
        this.game.wear(this.gfx!, hud.kit);
        this.game.view.cut();
        hud.hint = false;
        hud.tags = false;
        this.game.start(this.gfx!, hud.kit);
    }

    // The camera that is on now, but for a celebration.
    get eye(): Camera {
        return this.game.piece.on ? this.game.piece.camera : this.scene == 0 || this.scene >= kMatch ? this.camera : this.duel.camera;
    }

    // ---- Input: touch and mouse arrive the same way ----

    override pointerDown(event: PointerEvent): void {
        let hud = this.hud;
        if (hud == null) {
            return;
        }
        event.hit();
        this.sound!.wake();
        if (this.phase == Phase.dress) {
            this.dragging = true;
            this.pointer = event.id;
            this.finger = event.position;
            this.choose(hud, hud.locker.at(hud, event.position));
            return;
        }
        if (this.phase == Phase.life) {
            if (!this.dragging) {
                this.dragging = true;
                this.pointer = event.id;
                this.grab = event.position;
                this.finger = event.position;
                hud.desk.held = hud.desk.at(event.position);
            }
            return;
        }
        if (this.phase == Phase.film) {
            if (!this.dragging) {
                this.dragging = true;
                this.pointer = event.id;
                this.tapped = hud.film.under(hud, event.position);
                if (this.tapped == Tap.paper) {
                    hud.film.press(event.position * (1 / hud.k));
                }
            }
            return;
        }
        if (this.phase == Phase.match && this.game.playing) {
            if (this.dragging || this.visit != Chance.none) {
                return;
            }
            if (this.game.piece.on && this.game.match.stage != Stage.goal) {
                this.pieceDown(hud, event);
                return;
            }
            let g = this.game;
            if (g.match.stage == Stage.over && this.living) {
                if (this.blown > 0.7) {
                    this.whistle(hud);
                }
            } else if (g.match.stage == Stage.over) {
                g.start(this.gfx!, hud.kit);
                this.idleMatch(hud);
                this.setUp();
                hud.hint = false;
            } else if (g.skip(hud)) {
                return;
            } else if (hud.match.pauseAt(hud, event.position)) {
                g.pause();
                this.idleMatch(hud);
            } else {
                this.dragging = true;
                this.pointer = event.id;
                g.pilot.press(event.position);
            }
            return;
        }
        if (this.phase == Phase.done && this.age > 0.25) {
            if (this.cine.mix > 0.02) {
                hud.wipe = 1;
            }
            if (this.visit != Chance.none) {
                hud.wipe = 1;
                this.leave(hud);
                return;
            }
            this.again();
            if (this.living && !this.drilling) {
                return;
            }
        }
        if (this.phase == Phase.duel && this.duel.act != Act.wait) {
            if (this.duel.act == Act.read) {
                this.dragging = true;
                this.pointer = event.id;
                hud.duel.over = hud.duel.at(hud, event.position);
            } else {
                this.duel.beat();
                this.sound!.tick();
                if (this.duel.tap == 1) {
                    this.sting();
                }
            }
            return;
        }
        if ((this.phase != Phase.aim && this.phase != Phase.duel && this.phase != Phase.match) || this.dragging) {
            return;
        }
        this.dragging = true;
        this.pointer = event.id;
        this.grab = event.position;
        this.finger = event.position;
        this.slice = hud.choosing ? hud.wheelAt(event.position) : -1;
        this.onFoot = hud.choosing && hud.footAt(event.position);
        this.tag = hud.tags ? hud.tagAt(event.position) : 0;
        this.door = hud.tags && !hud.before && hud.locker.doorAt(hud, event.position);
        this.tapped = hud.before ? hud.film.under(hud, event.position) : Tap.none;
        this.onSound = hud.tags && hud.soundAt(event.position);
    }

    override pointerMove(event: PointerEvent): void {
        let hud = this.hud;
        if (!this.dragging || event.id != this.pointer || hud == null) {
            return;
        }
        event.hit();
        let moved = event.position.x - this.finger.x;
        let slid = event.position.y - this.finger.y;
        this.finger = event.position;
        if (this.phase == Phase.life) {
            let desk = hud.desk;
            if ((event.position - this.grab).length() > 9 * hud.k) {
                desk.held = -1;
            }
            if (desk.held < 0) {
                desk.drag(slid);
                this.film.spin += desk.page == Page.create ? moved * -0.010 : 0;
            }
            return;
        }
        if (this.phase == Phase.dress) {
            if (hud.locker.at(hud, event.position) == Rack.none) {
                this.turn += moved * 0.012;
                this.turning = clampf(moved * 0.35, -5, 5);
            }
            return;
        }
        if (this.phase == Phase.film) {
            if (this.tapped == Tap.paper) {
                hud.film.drag(event.position * (1 / hud.k));
            }
            return;
        }
        if (this.phase == Phase.match) {
            if (this.game.piece.on) {
                this.pieceMove(event.position, event.position.x - moved);
            } else if (this.game.playing) {
                this.game.pilot.move(event.position);
            }
            return;
        }
        if (this.phase == Phase.duel) {
            if (this.duel.act == Act.read) {
                this.hud!.duel.over = this.hud!.duel.at(this.hud!, event.position);
            }
            return;
        }
        this.pull(event.position);
    }

    override pointerUp(event: PointerEvent): void {
        let hud = this.hud;
        if (!this.dragging || event.id != this.pointer || hud == null) {
            return;
        }
        event.hit();
        this.finger = event.position;
        this.dragging = false;
        if (this.phase == Phase.dress) {
            return;
        }
        if (this.phase == Phase.life) {
            let id = hud.desk.held;
            hud.desk.held = -1;
            if (id >= 0 && hud.desk.at(event.position) == id && hud.wipe <= 0) {
                this.work(hud, id);
            }
            return;
        }
        if (this.phase == Phase.film) {
            if (this.tapped == Tap.paper) {
                hud.film.lift();
            } else if (hud.film.under(hud, event.position) == this.tapped) {
                this.touch(hud, this.tapped);
            }
            return;
        }
        if (this.phase == Phase.match) {
            if (this.game.piece.on) {
                if (this.pieceUp(hud, event.position)) {
                    return;
                }
            } else if (this.game.playing) {
                if (this.game.pilot.down) {
                    this.game.pilot.lift(event.position, this.game.view.camera);
                }
                return;
            }
        } else if (this.phase == Phase.duel) {
            if (this.duel.act == Act.read) {
                let i = hud.duel.at(hud, event.position);
                hud.duel.over = i;
                if (i >= 0) {
                    this.duel.pick(i);
                }
                return;
            }
        } else {
            this.pull(event.position);
        }
        if (hud.aiming) {
            hud.aiming = false;
            hud.hint = false;
            this.shoot();
            return;
        }
        // Not a pull, so a press on a control counts.
        if ((event.position - this.grab).length() < kPullMin) {
            let sound = this.sound!;
            if (this.onSound) {
                sound.on = !sound.on;
                hud.sound = sound.on;
            } else if (this.door || this.tag != 0 || this.slice >= 0 || this.onFoot) {
                sound.tick();
            }
            if (this.onSound) {
                return;
            }
            if (this.door) {
                this.open();
            } else if (hud.before && this.tag == 0) {
                if (this.tapped != Tap.none) {
                    sound.tick();
                    this.choice(hud, this.tapped);
                }
            } else if (this.phase == Phase.match && this.tag == 0 && !this.game.piece.on) {
                hud.hint = false;
                hud.tags = false;
                this.game.start(this.gfx!, hud.kit);
            } else if (this.phase == Phase.duel && this.duel.act == Act.wait && this.tag == 0) {
                hud.hint = false;
                hud.tags = false;
                this.duel.begin();
            } else if (this.slice >= 0) {
                hud.pick(this.slice);
            } else if (this.onFoot) {
                hud.rightFoot = !hud.rightFoot;
            } else if (this.tag == 1 || this.tag == -1) {
                this.other(hud, this.tag);
                if (this.phase == Phase.match) {
                    this.game.wear(this.gfx!, hud.kit);
                    if (this.game.piece.on) {
                        this.reset();
                    }
                }
            } else if (this.tag == 3 || this.tag == -3) {
                // One more than there are: the surprise comes before the first.
                let n = this.cast.parties.length + 1;
                this.cast.chosen = (this.cast.chosen + 1 + this.tag / 3 + n) % n - 1;
                hud.party.set(this.cast.chosen < 0 ? "Surprise" : this.cast.parties[this.cast.chosen].name);
            } else if (this.tag == 4 || this.tag == -4) {
                this.scene = (this.scene + this.tag / 4 + kScenes.length) % kScenes.length;
                this.waves = 0;
                hud.play.set(kScenes[this.scene]);
                this.name(hud); // the match may have left a scorer's number
                this.reset();
            } else if (this.tag != 0) {
                this.style = (this.style + this.tag / 2 + kRunNames.length) % kRunNames.length;
                this.cast.style(this.style);
                hud.run.set(kRunNames[this.style]);
            }
        }
    }

    override pointerExit(event: PointerEvent): void {
        let hud = this.hud;
        if (this.dragging && event.id == this.pointer && hud != null) {
            this.dragging = false;
            hud.aiming = false;
            hud.duel.over = -1;
            hud.desk.held = -1;
            this.game.pilot.cancel();
        }
    }

    // ---- The finger on a set piece ----

    pieceDown(hud: Hud, event: PointerEvent): void {
        let g = this.game;
        let q = g.piece;
        let at = event.position;
        if (q.step == Step.over) {
            g.skip(hud);
            return;
        }
        if (q.kind == Kind.save && q.step > Step.aim) {
            q.dive(at);
            return;
        }
        this.dragging = true;
        this.pointer = event.id;
        this.grab = at;
        this.finger = at;
        this.last = at;
        let aim = q.step == Step.aim;
        this.slice = hud.choosing && aim ? hud.wheelAt(at) : -1;
        this.onFoot = hud.choosing && aim && hud.footAt(at);
        this.tag = hud.tags && aim ? hud.tagAt(at) : 0;
        this.door = hud.tags && aim && q.kind == Kind.penalty && hud.locker.doorAt(hud, at);
        this.onSound = hud.tags && aim && hud.soundAt(at);
        this.tapped = Tap.none;
        if (q.kind == Kind.corner && aim) {
            let i = hud.piece.at(hud, at);
            if (i >= 0) {
                q.cross = i;
                this.sound!.tick();
                this.dragging = false;
            }
        } else if (q.step == Step.fly) {
            q.head(at, false);
        }
    }

    pieceMove(at: Vector, wasX: f32): void {
        let q = this.game.piece;
        if (q.kind == Kind.penalty && q.step == Step.aim) {
            this.pull(at);
        } else if (q.kind == Kind.corner && q.step == Step.aim) {
            // The ring goes with the finger, from where it was.
            q.drag(Vector.xy(wasX, this.last.y), at);
        } else if (q.step == Step.fly) {
            q.head(at, false);
        }
        this.last = at;
    }

    // False when it was a press on a control.
    pieceUp(hud: Hud, at: Vector): bool {
        let q = this.game.piece;
        let far = (at - this.grab).length() > 14 * hud.k;
        if (q.step == Step.fly) {
            q.head(at, true);
            return true;
        }
        if (q.step != Step.aim) {
            hud.aiming = false;
            return true;
        }
        if (q.kind == Kind.penalty) {
            this.pull(at);
            if (hud.aiming) {
                hud.aiming = false;
                this.ready(hud);
                q.shoot(this.aimX, this.aimZ, this.power, hud.shot, hud.rightFoot);
                this.sound!.whistle(1);
                return true;
            }
            return false;
        }
        if (q.kind == Kind.corner && far && this.tag == 0) {
            this.ready(hud);
            q.drive();
            return true;
        }
        if (q.kind == Kind.save && this.tag == 0 && !this.onSound) {
            this.ready(hud);
            q.come();
            this.sound!.whistle(1);
            return true;
        }
        return false;
    }

    private ready(hud: Hud): void {
        hud.hint = false;
        hud.tags = false;
    }

    // The tags are back, and a tap goes on with the match.
    idleMatch(hud: Hud): void {
        hud.tags = !this.living;
        hud.hint = true;
        hud.hintText = this.game.fresh ? "Tap to kick off" : "Tap to play on";
    }

    // The next player of the club, or the next haircut for your own man.
    other(hud: Hud, by: i32): void {
        let cast = this.cast;
        if (cast.player != null) {
            cast.swap(by);
            cast.shape(this.gfx!);
        } else {
            this.cut = (this.cut + by + kHairNames.length) % kHairNames.length;
            cast.cut(this.gfx!, <Hair>this.cut);
        }
        this.name(hud);
    }

    // Writes who the kicker is wherever it is said.
    name(hud: Hud): void {
        let p = this.cast.player;
        hud.hairTitle.set(p != null ? "Player" : "Hair");
        hud.hair.set(p != null ? p.name : kHairNames[this.cut]);
        hud.locker.who = p != null ? p.number.toString() + "  " + p.name : kHairNames[this.cut];
        hud.ten.set(p != null ? p.number.toString() : "10");
    }

    // Something in the locker was touched.
    choose(hud: Hud, i: i32): void {
        if (i < 0 || hud.wipe > 0) {
            return;
        }
        let cast = this.cast;
        let look = cast.look;
        this.sound!.tick();
        if (i == Rack.done) {
            hud.wipe = 2;
        } else if (i == Rack.before || i == Rack.after) {
            this.other(hud, i == Rack.before ? -1 : 1);
        } else if (i < Rack.sleeve) {
            hud.kit = i;
            cast.wear(i);
            cast.shape(this.gfx!);
            this.name(hud);
        } else {
            if (i < Rack.wrap) {
                look.sleeve = <Sleeve>(i - <i32>Rack.sleeve);
            } else if (i < Rack.socks) {
                look.wrap = <Wrap>(i - <i32>Rack.wrap);
            } else {
                look.socks = <Socks>(i - <i32>Rack.socks);
            }
            cast.keep();
            cast.shape(this.gfx!);
        }
    }

    // The locker is open: the camera comes near and he turns to face it.
    dress(dt: f32, hud: Hud): void {
        this.age += dt;
        let m = clampf(this.age / 0.7, 0, 1);
        m = m * m * (3 - 2 * m);
        if (!this.dragging) {
            this.turn += this.turning * dt;
            this.turning *= Mathf.exp(-dt * 3);
        }
        if (this.age < 0.7) {
            // The short way round, a little past, so that both sides are seen.
            let to = 0.35 + Mathf.PI * 2 * Mathf.round((this.turn - 0.35) / (Mathf.PI * 2));
            this.turn += (to - this.turn) * Mathf.min(1, dt * 7);
        }
        let k = this.cast.me;
        this.cast.model(dt, this.turn);
        this.cine.advance(dt, -1, this.cast.party, Vector.xyz(k.x, 0, k.z), this.eye);
        this.cine.fit(m, Vector.xyz(k.x, 0, k.z), this.eye, hud.locker.tall(hud));
        hud.locker.open = clampf((this.age - 0.15) / 0.4, 0, 1);
        this.ghosts.clear(k);
        hud.advance(dt, false);
        if (hud.wipe > 0 && hud.wipe <= 1) {
            this.leaveLocker(hud);
        }
    }

    // The shot leaves opposite to the pull, as drawn: the arrow on the screen
    // is laid onto the grass to get the real direction.
    pull(at: Vector): void {
        let hud = this.hud!;
        let d = this.grab - at;
        let length = d.length();
        let dir = length > 0.001 ? d * (1 / length) : Vector.xy(0, -1);
        hud.aiming = length >= kPullMin && dir.y < -0.25;
        hud.grab = this.grab;
        hud.finger = at;
        if (!hud.aiming) {
            return;
        }
        this.power = clampf((length - kPullMin) / (kPullMax - kPullMin), 0, 1);
        let foot = Vector.xyz(this.ball.pos.x, kBallRadius, this.ball.pos.z);
        let root = this.eye.project(foot);
        let far = this.eye.floorAt(root.x + dir.x * 60, root.y + dir.y * 60, kBallRadius);
        let flat = Vector.xyz(far.x - foot.x, 0, far.z - foot.z).normalized();
        this.aimX = flat.x;
        this.aimZ = flat.z;
        hud.root = Vector.xy(root.x, root.y);
        hud.dir = dir;
        hud.power = this.power;
    }

    shoot(): void {
        this.kicks++;
        let hud = this.hud!;
        this.coming.pos = this.ball.pos;
        kick(this.coming, hud.shot, hud.rightFoot, this.power, this.aimX, this.aimZ, <f32>(Math.random() * 6.283));
        // He strikes through the line the ball leaves on.
        let out = Vector.xyz(this.coming.vel.x, 0, this.coming.vel.z).normalized();
        if (this.scene == 0) {
            this.sound!.whistle(1);
            this.cast.run(hud.shot, hud.rightFoot, out.x, out.z);
        } else {
            this.duel.act = Act.over;
            hud.choosing = false;
            this.cast.snap(this.cast.me, this.ball.pos, hud.shot, hud.rightFoot, out.x, out.z);
        }
        this.phase = Phase.run;
        this.age = 0;
    }

    // The attacker who got past you shoots. He picks a corner, but not always well.
    theyShoot(): void {
        let ball = this.ball;
        let side: f32 = Math.random() < 0.5 ? -1 : 1;
        let x = side * (0.9 + 2.9 * <f32>Math.random());
        let to = Vector.xyz(x - ball.pos.x, 0, -ball.pos.z).normalized();
        let shot = Math.random() < 0.5 ? Shot.curve : Shot.power;
        this.power = 0.12 + 0.50 * <f32>Math.random();
        this.coming.pos = Vector.xyz(ball.pos.x, kBallRadius, ball.pos.z);
        ball.pos = this.coming.pos;
        ball.vel = Vector.xyz(0, 0, 0);
        kick(this.coming, shot, true, this.power, to.x, to.z, 0);
        let out = Vector.xyz(this.coming.vel.x, 0, this.coming.vel.z).normalized();
        this.cast.snap(this.duel.foe.a, ball.pos, shot, true, out.x, out.z);
        this.phase = Phase.run;
        this.age = 0;
    }

    // What the duel has to say, once.
    hear(hud: Hud): void {
        let d = this.duel;
        let news = d.news;
        let sound = this.sound!;
        if (d.clash) {
            this.fx.knock(d.ball);
            sound.play("badan2", 0.7);
        }
        if (d.dug) {
            sound.play("rumput", 0.45, 0.15);
        }
        if (d.dug || d.clash) {
            this.fx.turf(d.ball, Vector.xyz(0, 0, d.forward) * 0.8, d.clash ? 16 : 8);
        }
        if (d.act == Act.over && news == News.none) {
            return;
        }
        d.news = News.none;
        if (news == News.shoot) {
            this.phase = Phase.aim;
            this.age = 0;
            hud.choosing = true;
        } else if (news == News.lost) {
            this.end("TAKEN", d.choice < 0 ? "Too slow" : "Try: " + d.advice, kCoral);
        } else if (news == News.late) {
            this.end("TAKEN", "Shoot sooner", kCoral);
        } else if (news == News.won) {
            this.end("WON IT", d.men > 1 ? "All three stopped" : "Clean tackle", kTeal);
        } else if (news == News.beaten) {
            hud.wipe = 2;
            this.next = true;
        } else if (news == News.strike) {
            this.theyShoot();
        }
        if (news != News.none) {
            d.told = news;
        }
    }

    // A small flash for a tap right on the beat.
    sting(): void {
        this.flash = 0.20;
        this.fx.knock(this.duel.ball);
    }

    strike(): void {
        this.shotAt = this.ball.pos;
        this.ball.launch(this.coming);
        this.cast.struck(this.ball);
        this.fx.turf(this.ball.pos, Vector.xyz(this.ball.vel.x, 0, this.ball.vel.z).normalized(), 26);
        this.sound!.kick(this.ball.vel.length());
        this.phase = Phase.fly;
        this.age = 0;
        this.burst = 0;
    }

    // ---- Time ----

    override advance(seconds: f64): bool {
        let dt = <f32>Math.min(seconds, 0.05);
        let hud = this.hud;
        let gfx = this.gfx;
        if (hud == null || gfx == null) {
            return false;
        }
        this.clock += this.phase == Phase.dress ? dt : 0;
        let match = this.phase == Phase.match;
        this.sound!.away = this.phase == Phase.life ? this.film.bare : this.training();
        this.sound!.advance(<f32>seconds, match ? this.game.heat : Mathf.max(this.joyWant, this.phase == Phase.run || this.phase == Phase.fly ? <f32>0.6 : 0.2),
            !match || this.game.playing);
        if (this.phase == Phase.dress) {
            this.dress(dt, hud);
            return true;
        }
        if (this.phase == Phase.film || this.phase == Phase.life || hud.before) {
            this.roll(dt, hud, gfx);
            return true;
        }
        if (this.phase == Phase.match) {
            this.play(dt, hud);
            return true;
        }
        // The best moment of a celebration runs slowly, for all that moves.
        let real = dt;
        dt *= this.cast.pace;
        if (this.scene > 0) {
            // The duel sets the pace, and moves whoever is not shooting.
            dt = this.duel.advance(dt, this.ball);
            this.hear(hud);
            if (this.next && hud.wipe <= 1) {
                this.next = false;
                this.duel.cut(this.ball);
            }
            if (this.phase == Phase.aim) {
                this.cast.spot = Vector.xyz(this.ball.pos.x, 0, this.ball.pos.z);
                if (hud.aiming) {
                    this.pull(this.finger);
                }
            }
        }
        this.clock += dt;
        this.age += dt;
        let held = this.cast.held;
        this.cast.advance(dt, hud.rightFoot, this.ball, hud.aiming ? this.power : 0);
        this.burst += real;
        if (this.phase == Phase.aim) {
            // Another foot or run-up puts him elsewhere: that is no run.
            this.ghosts.clear(this.cast.kicker);
        } else if (this.phase == Phase.duel) {
            // Only a trick that comes off leaves them.
            let d = this.duel;
            if (d.attack && d.act == Act.move && d.ok && d.u > 0.5) {
                this.ghosts.advance(dt, this.cast.me, -100, 0);
            } else {
                this.ghosts.fade(dt, this.cast.me);
            }
        } else {
            this.ghosts.advance(dt, this.cast.kicker, this.cast.since, <i32>hud.shot);
        }
        if (this.phase == Phase.run && this.cast.since >= 0) {
            this.strike();
        }
        if (this.phase == Phase.duel || this.phase == Phase.aim) {
            this.ball.turn(dt);
        }
        if ((this.phase == Phase.fly || (this.phase == Phase.done && this.cast.since > -50)) && !held) {
            this.rest += dt;
            while (this.rest >= kStep) {
                this.rest -= kStep;
                this.step();
            }
            this.ball.turn(dt);
        }
        if (this.phase == Phase.fly) {
            this.judge(dt);
        } else if (this.phase == Phase.done) {
            this.trailFade = Mathf.max(0, this.trailFade - dt * 0.9);
            this.enjoy(dt, hud);
            if (this.cast.mood == Mood.goal ? this.cast.partyAge > this.cast.party.long && hud.wipe <= 1 : this.age > 2.4) {
                if (this.visit == Chance.none) {
                    this.again();
                    if (this.phase == Phase.life) {
                        return true;
                    }
                } else if (hud.wipe > 0 && hud.wipe <= 1) {
                    this.leave(hud);
                    return true;
                } else if (hud.wipe <= 0) {
                    hud.wipe = 2;
                }
            }
        }
        let k = this.cast.kicker;
        this.cine.advance(dt, this.cast.partyAge, this.cast.party, Vector.xyz(k.x, k.lift, k.z), this.eye);
        this.joy += (this.joyWant - this.joy) * Mathf.min(1, dt * 5);
        this.fx.advance(dt);
        this.flash = Mathf.max(0, this.flash - dt * 2.4);
        this.net.advance(dt, this.ball.pos, this.inside);
        hud.cinema = this.cine.mix;
        hud.advance(real, this.phase == Phase.aim || (this.phase == Phase.duel && this.duel.act == Act.wait));
        hud.duel.advance(real, this.duel);
        return true;
    }

    // A film, or the teams before a match.
    roll(dt: f32, hud: Hud, gfx: Gfx): void {
        let f = this.film;
        this.clock += dt;
        f.advance(dt, gfx);
        this.joy += (f.joy - this.joy) * Mathf.min(1, dt * 4);
        this.flash = Mathf.max(0, this.flash - dt * 2.4);
        this.fx.advance(dt);
        this.net.advance(dt, Vector.xyz(0, 0, -400), false);
        hud.cinema = 0;
        hud.advance(dt, true);
        hud.match.advance(dt, this.game);
        if (this.phase == Phase.life) {
            hud.desk.advance(dt);
        }
        if (f.done && this.phase == Phase.film) {
            this.after(hud);
        }
    }

    // A match: game.as does the work, the effects are shared with the rest.
    play(real: f32, hud: Hud): void {
        let g = this.game;
        let dt = g.advance(real, hud, this.fx, this.net, this.ghosts);
        if (g.ended) {
            g.ended = false;
            if (this.deciding) {
                this.settled(hud, g.shootout.winner > 0);
            } else {
                this.trained(hud, g.tally[0]);
            }
            return;
        }
        if (g.match.chance != Chance.none) {
            if (this.visit == Chance.none) {
                this.visit = g.match.chance;
                this.held = 0;
                this.flash = 0.25;
                this.dragging = false;
                g.pilot.cancel();
            }
            let before = this.held;
            this.held += real;
            if (before < kHeld && this.held >= kHeld) {
                hud.wipe = 2;
            } else if (this.held > kHeld && hud.wipe <= 1) {
                if (this.visit >= Chance.penalty) {
                    let kind = this.visit == Chance.penalty ? Kind.penalty : this.visit == Chance.corner ? Kind.corner : Kind.save;
                    this.visit = Chance.none;
                    hud.result = "";
                    g.stage(kind, g.view.mine);
                    return;
                }
                this.arrive(hud);
                return;
            }
        }
        this.clock += g.playing ? dt : real;
        this.age += dt;
        this.burst += real;
        if (g.burst) {
            g.burst = false;
            this.burst = 0;
            this.shotAt = g.shotAt;
            this.power = 0;
            this.trailCount = 0;
            this.trailFade = 1;
        }
        this.flash = Mathf.max(Mathf.max(0, this.flash - real * 2.4), g.flash);
        g.flash = 0;
        this.ball.pos = g.match.ball.pos;
        if (g.tracing) {
            this.mark(this.ball.pos);
        } else {
            this.trailFade = Mathf.max(0, this.trailFade - dt * 2.5);
        }
        let q = g.piece;
        let aims = q.on && q.step == Step.aim;
        if (q.on) {
            hud.choosing = q.kind == Kind.penalty;
            hud.tags = g.drill > 0 && aims && !this.living;
        } else if (g.playing) {
            hud.choosing = false;
        }
        let party = g.view.filming;
        this.joyWant = g.match.stage == Stage.goal ? <f32>1 : g.playing && g.high > 52 ? <f32>0.35 : 0;
        this.joy += (this.joyWant - this.joy) * Mathf.min(1, dt * 4);
        if (party) {
            this.enjoy(dt, hud);
        } else {
            this.papered = false;
            hud.move = "";
        }
        if (g.match.stage != Stage.goal && hud.resultAge > 1.6) {
            hud.result = "";
        }
        this.blown = g.match.stage == Stage.over ? this.blown + real : 0;
        if (g.match.stage == Stage.over && !this.counted && !this.living) {
            this.counted = true;
            let goals = g.match.goals;
            hud.film.records[g.view.kits[0]].add(goals[0], goals[1]);
            hud.film.records[g.view.kits[1]].add(goals[1], goals[0]);
        }
        this.fx.advance(dt);
        hud.cinema = g.view.cine.mix;
        hud.advance(real, !g.playing || (aims && (g.drill > 0 || q.kind == Kind.penalty)));
        hud.match.advance(real, g);
        hud.piece.advance(real, g);
    }

    // Paper, torn grass, the name of the move and the wipe that ends it.
    enjoy(dt: f32, hud: Hud): void {
        let cast = this.cast;
        if (cast.partyAge < 0) {
            return;
        }
        let k = cast.kicker;
        if (!this.papered && cast.partyAge > cast.party.paper) {
            this.papered = true;
            this.fx.shower(Vector.xyz(k.x, 0, k.z));
        }
        if (cast.scrape > 0.1) {
            this.dug += dt * 60 * cast.scrape;
            while (this.dug > 1) {
                this.dug -= 1;
                let knee = k.joint(this.kicks % 2 == 0 ? Bone.shinL : Bone.shinR);
                this.fx.turf(Vector.xyz(knee.x, 0.02, knee.z), Vector.xyz(Mathf.sin(k.facing), 0, Mathf.cos(k.facing)) * 0.5, 2);
            }
        }
        hud.move = cast.partyAge > 0.9 ? cast.party.name : "";
        if (this.scene < kMatch && cast.partyAge > cast.party.long - 0.24 && hud.wipe <= 0) {
            hud.wipe = 2;
        }
    }

    step(): void {
        let ball = this.ball;
        let before = ball.pos;
        ball.fly(kStep);
        if (this.cast.held) {
            return;
        }
        let ground = ball.ground();
        let hit = this.cast.touch(ball);
        let sound = this.sound!;
        if (ground != 0 && ball.vel.length() > 6) {
            this.fx.turf(ball.pos, ball.vel * 0.1, 8);
            sound.play("rumput", 0.30, 0.2);
        }
        if (Mathf.abs(ball.pos.z) < 0.5) {
            hit |= ball.frame();
        }
        if ((hit & ~this.hits) != 0) {
            this.fx.knock(ball.pos);
            if ((hit & kHitPost) != 0) {
                sound.play("tiang", 1, 0.4);
            } else {
                sound.play((hit & kHitKeeper) != 0 ? "tangkap" : "badan", 0.9, 0.2);
            }
        }
        this.hits |= ground | hit;
        // Over the line: in the goal, or past it.
        if (before.z > 0 && ball.pos.z <= 0) {
            if (Mathf.abs(ball.pos.x) < kGoalHalf && ball.pos.y < kGoalHeight) {
                this.inside = true;
            } else {
                this.past = true;
            }
        } else if (before.z <= 0 && ball.pos.z > 0) {
            this.inside = false;
        }
        this.hits |= ball.net(this.inside, kStep);
        if (this.phase == Phase.fly) {
            this.mark(ball.pos);
        }
    }

    // Leaves a trail mark every so often along the flight.
    mark(p: Vector): void {
        let n = this.trailCount;
        if (n > 0) {
            let last = Vector.xyz(this.trailX[n - 1], this.trailY[n - 1], this.trailZ[n - 1]);
            if (last.distance(p) < 0.24) {
                return;
            }
        }
        if (n < kTrail) {
            this.trailX[n] = p.x;
            this.trailY[n] = p.y;
            this.trailZ[n] = p.z;
            this.trailCount = n + 1;
        }
    }

    judge(dt: f32): void {
        let ball = this.ball;
        if (this.inside && ball.pos.z < -kBallRadius) {
            if (this.scene > 2) {
                this.end("CONCEDED", "Try: " + this.duel.advice, kCoral);
                return;
            }
            this.end("GOAL", "", kTeal);
            this.joyWant = 1;
            this.flash = 0.45;
            this.fx.goal(ball.pos);
            return;
        }
        if (this.cast.held) {
            this.end("SAVED", "Safe hands", 0xFFF2A21E);
            return;
        }
        // Dead: past the line, stopped, or no longer coming.
        let coming = ball.vel.z < -1.5;
        this.idle = coming ? 0 : this.idle + dt;
        let saved = (this.hits & kHitKeeper) != 0;
        if (this.past || this.idle > (saved ? <f32>0.22 : 0.45) || this.age > 5) {
            if (saved) {
                this.end("SAVED", "", 0xFFF2A21E);
                return;
            }
            let detail = "";
            if ((this.hits & kHitPost) != 0) {
                detail = "Off the post";
            } else if ((this.hits & kHitWall) != 0) {
                detail = "Into the wall";
            } else if (this.past) {
                detail = Mathf.abs(ball.pos.x) > kGoalHalf ? "Wide" : "Over the bar";
            }
            this.end("MISSED", this.scene > 2 ? "Lucky! " + detail : detail, kCoral);
        }
    }

    end(result: string, detail: string, color: u32): void {
        if (this.visit != Chance.none) {
            this.settle(result);
            let by = this.game.view.nameOf(result == "GOAL" ? this.hero : this.game.match.scorer);
            if ((result == "GOAL" || result == "CONCEDED") && by.length > 0) {
                detail = by + " " + (<i32>this.game.match.minute).toString() + "'";
            }
        }
        this.phase = Phase.done;
        if (this.drilling) {
            this.shots++;
            this.good += result == "GOAL" ? 1 : 0;
            this.hud!.count = this.good.toString() + " / " + this.shots.toString();
        }
        this.waves++;
        this.cast.feel(result == "GOAL" || result == "WON IT" ? Mood.goal : result == "SAVED" ? Mood.saved
            : result == "CONCEDED" ? Mood.none : Mood.missed);
        this.age = 0;
        let sound = this.sound!;
        if (result == "GOAL") {
            sound.goal(true);
        } else if (result == "CONCEDED") {
            sound.goal(false);
        } else if (result == "WON IT" || this.scene > 2) {
            sound.cheer();
            sound.clap();
        } else {
            sound.groan();
        }
        this.hud!.show(result, detail, color);
        console.log("result " + result + " " + detail + " x " + this.ball.pos.x.toString() + " y " + this.ball.pos.y.toString());
    }

    // ---- Drawing ----

    override draw(renderer: Renderer): void {
        let gfx = this.gfx;
        let hud = this.hud;
        if (gfx == null || hud == null || gfx.canvas.width == 0 || !gfx.ready) {
            return;
        }
        gfx.fxCount = 0;
        gfx.match = this.phase == Phase.match;
        gfx.whole = false;
        if (this.phase == Phase.film || this.phase == Phase.life || hud.before) {
            this.drawFilm(renderer, gfx, hud);
            return;
        }
        // At home on the painted field; every club has a ground of its own.
        let yard = this.training();
        gfx.ground = gfx.match || hud.kit > 0 || yard;
        if (gfx.ground) {
            gfx.raise(this.phase == Phase.match || this.visit != Chance.none ? this.game.yard : hud.kit, yard);
        }
        if (gfx.match) {
            this.drawMatch(renderer, gfx, hud);
            return;
        }
        gfx.whole = this.cine.mix > 0 || this.scene > 0;
        gfx.shadowX = 0;
        gfx.shadowZ = 12.5;
        gfx.guests = 0xFFFFFF;
        this.placeBall(gfx, this.ball);
        this.cast.write(gfx);
        gfx.shown = 0x43 | ((1 << this.cast.men) - 1) << 2;
        if (this.phase == Phase.dress) {
            gfx.shown = 2; // him alone
        } else if (this.scene > 0) {
            // No one walks into a celebration, or stands right at the lens.
            for (let i = 0; i < this.cast.men; i++) {
                let a = this.cast.wall[i];
                let off = (Vector.xyz(a.x, 1.2, a.z) - this.eye.eye).length();
                if (off < 2.3 || (this.cine.mix > 0 && a !== this.cast.kicker)) {
                    gfx.shown &= ~(1 << a.slot);
                }
            }
        }
        gfx.ghostSlot = this.cast.kicker.slot;
        this.ghosts.draw(gfx, this.cine.camera, this.cast.kicker);
        this.placeBurst(gfx, <i32>hud.shot, this.cine.camera);
        this.drawTrail(gfx);
        this.fx.draw(gfx);
        gfx.draw(this.cine.camera, this.camera, this.net, this.clock, this.joy, this.flash * this.flash, 
            this.cine.mix > 0 || this.scene == 0 || this.phase == Phase.dress ? this.cine.focus : this.duel.focus, this.phase == Phase.dress ? 0.8 : this.scene == 0 ? this.cine.mix : Mathf.max(this.cine.mix, 0.35));
        renderer.save();
        renderer.transform(Mat2D.withScale(gfx.pixel, gfx.pixel));
        renderer.drawImage(gfx.canvas.image, this.sampler, BlendMode.srcOver, 1);
        renderer.restore();
        if (this.visit != Chance.none && this.cine.mix < 0.02 && (this.scene == 0 || this.duel.act != Act.read)) {
            hud.match.strip(renderer, hud, this.game);
        }
        hud.draw(renderer);
        if (this.scene > 0 && hud.wipe <= 0 && this.phase != Phase.done && this.phase != Phase.dress) {
            hud.duel.draw(renderer, hud, this.duel, this.eye.project(this.duel.ball));
        }
    }

    drawFilm(renderer: Renderer, gfx: Gfx, hud: Hud): void {
        let f = this.film;
        gfx.ground = true;
        gfx.raise(f.home);
        gfx.guests = kKits[f.reel == Reel.deal || f.reel == Reel.life ? f.club : this.game.away ? this.game.view.kits[0] : this.game.view.kits[1]].shirt;
        this.placeBall(gfx, f.ball);
        f.write(gfx);
        gfx.ghostCount = 0;
        gfx.burst = 0;
        gfx.line = 0;
        this.fx.calm = this.phase == Phase.life && f.inside;
        this.fx.draw(gfx);
        this.fx.calm = false;
        gfx.draw(f.camera, this.camera, this.net, this.clock, this.joy, this.flash * this.flash, f.focus, f.blur);
        renderer.save();
        renderer.transform(Mat2D.withScale(gfx.pixel, gfx.pixel));
        renderer.drawImage(gfx.canvas.image, this.sampler, BlendMode.srcOver, 1);
        renderer.restore();
        if (this.phase == Phase.life) {
            hud.desk.draw(renderer, hud);
        } else if (hud.before) {
            hud.film.drawHub(renderer, hud, this.game);
        } else {
            hud.film.draw(renderer, hud, f);
        }
        hud.draw(renderer);
    }

    drawMatch(renderer: Renderer, gfx: Gfx, hud: Hud): void {
        let g = this.game;
        let v = g.view;
        this.placeBall(gfx, g.match.ball);
        gfx.shown = <i32>v.shown;
        for (let i = 0; i < v.actors.length; i++) {
            if ((gfx.shown >> (i + 1) & 1) != 0) {
                v.actors[i].write(gfx.actors);
            }
        }
        v.refs.write(gfx, <u32>gfx.shown);
        gfx.line = v.line;
        gfx.lineZ = g.match.offLine;
        gfx.lineSide = g.match.dueSide == 1 ? -1 : 1;
        gfx.ghostCount = 0;
        if (g.shadow >= 0) {
            let a = v.actors[g.shadow];
            gfx.ghostSlot = a.slot;
            this.ghosts.draw(gfx, g.camera, a);
        }
        gfx.shadowX = v.focusX;
        gfx.shadowZ = v.focusZ;
        this.placeBurst(gfx, g.shot, g.camera);
        this.drawTrail(gfx);
        this.fx.draw(gfx);
        gfx.draw(g.camera, this.camera, this.net, this.clock, this.joy, this.flash * this.flash, v.focus, 0.35 + 0.5 * v.cine.mix);
        renderer.save();
        renderer.transform(Mat2D.withScale(gfx.pixel, gfx.pixel));
        renderer.drawImage(gfx.canvas.image, this.sampler, BlendMode.srcOver, 1);
        renderer.restore();
        hud.match.draw(renderer, hud, g);
        hud.piece.draw(renderer, hud, g);
        hud.draw(renderer);
    }

    placeBall(gfx: Gfx, b: Ball): void {
        let at = changetype<usize>(gfx.actors);
        vec4(at, b.ax.x, b.ax.y, b.ax.z, 0);
        vec4(at + 16, b.ay.x, b.ay.y, b.ay.z, 0);
        vec4(at + 32, b.az.x, b.az.y, b.az.z, 0);
        vec4(at + 48, b.pos.x, b.pos.y, b.pos.z, 1);
        vec4(at + kInfo, 40, 0, 0, 0);
        vec4(at + kSway, 0, 0, 0, 0);
    }

    // The burst starts where the ball lay, harder for a harder shot.
    placeBurst(gfx: Gfx, shot: i32, camera: Camera): void {
        let t = this.burst / kBurst;
        gfx.burst = t < 1 ? 0.34 + 0.16 * this.power : 0;
        if (t >= 1) {
            return;
        }
        let at = camera.project(this.shotAt);
        gfx.burstX = at.x / gfx.pixel;
        gfx.burstY = at.y / gfx.pixel;
        gfx.burstAge = t;
        gfx.burstColor = kShotColors[shot];
    }

    // One brush streak that thins out and turns from white to sea green.
    drawTrail(gfx: Gfx): void {
        let n = this.trailCount;
        for (let i = 0; i + 1 < n; i++) {
            let a = Vector.xyz(this.trailX[i], this.trailY[i], this.trailZ[i]);
            let b = Vector.xyz(this.trailX[i + 1], this.trailY[i + 1], this.trailZ[i + 1]);
            for (let k = 0; k < 4; k++) {
                let fresh = (<f32>i + <f32>k * 0.25 + 1) / <f32>n;
                let alpha = <u32>((0.30 + 0.55 * fresh * fresh) * this.trailFade * 255);
                let red = <u32>(150 + 105 * fresh);
                gfx.spark(Vector.lerp(a, b, <f32>k * 0.25), 0.022 + 0.060 * fresh, (alpha << 24) | 0xF4FF00 | red);
            }
        }
    }
}
