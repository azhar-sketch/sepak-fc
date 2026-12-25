// Who plays for the clubs of kit.as: names and numbers of the 2026/27 season,
// and a drawn likeness of each: skin, hair, brows, eyes, beard, jaw, height.
// The eleven stand as in match.as: keeper, left back, two in the middle, right
// back, three in midfield, left wing, centre forward, right wing.
import { Actor } from "./actor";
import { Hair } from "./hair";
import { Look, Sleeve, Socks, Wrap } from "./kit";

export enum Beard {
    none = 0, stubble = 1, short = 2, full = 3, goatee = 4, moustache = 5,
    strap = 6, boxed = 7, anchor = 8, horseshoe = 9, soul = 10, patchy = 11, long = 12, balbo = 13,
}
// The outline of a face, and of its eyes.
export enum Face { oval = 0, round = 1, square = 2, long = 3, heart = 4, diamond = 5, wide = 6, lean = 7 }
export enum Eyes { plain = 0, almond = 1, hooded = 2, round = 3 }
// Where the hair begins, for the cuts that leave it to be seen.
export enum Line { none = 0, sharp = 1, soft = 2, back = 3, peak = 4, high = 5 }

export const kOwnFace: f32 = 4; // the face style that is drawn from `traits`

// Which trait goes where in Actor.traits, as in face() of shaders/scene.wgsl.
enum T { beard = 0, strength = 1, beardColor = 2, brow = 3, slant = 4, eye = 5, iris = 6, tilt = 7, mouth = 8, lips = 9, browColor = 10, apart = 11, smile = 12, marks = 13 }

// The build of a head: what the bones of a face change.
export class Shape {
    jaw: f32 = 0;    // wider below the cheeks, or narrower
    chin: f32 = 0;   // longer
    nose: f32 = 1;   // width
    volume: f32 = 1; // of the hair
    temple: f32 = 0; // wider above the eyes
    cheek: f32 = 0;  // wider at the cheeks
    square: f32 = 0; // corners at the bottom
    crown: f32 = 0;  // a higher skull
    point: f32 = 0;  // how far the chin stands out
    bone: f32 = 0;   // cheekbones, and the hollows below them
    brow: f32 = 0;   // the ridge over the eyes
    beak: f32 = 0;   // how far the nose stands out
    ears: f32 = 1;
    lips: f32 = 0;
    beard: f32 = 0;  // how far it stands off the skin, more than 0.6 for one that hangs
}

// What the bones of kinds of faces are, in the order of Face:
// temple, cheek, square, crown, point, bone.
const kFaces: Array<StaticArray<f32>> = [
    [0, 0, 0, 0, 0.2, 0.2],
    [0.01, 0.07, 0.06, -0.03, 0, 0],
    [0.02, 0.02, 0.20, 0, 0.6, 0.4],
    [-0.04, -0.03, 0.04, 0.06, 0.6, 0.6],
    [0.05, 0.03, -0.12, 0.02, 0.4, 0.4],
    [-0.04, 0.07, -0.08, 0, 0.5, 1],
    [0.05, 0.06, 0.14, 0, 0.2, 0.2],
    [-0.02, -0.02, -0.02, 0.02, 0.5, 1],
];

export class Player {
    shape: Shape = new Shape();
    look: Look = new Look();
    traits: StaticArray<f32> = [0, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0];
    cut: Hair = Hair.buzz;
    dark: u32 = kBlackHair;
    tips: u32 = kBlackHair;
    boot: u32 = 0xFAF8F2;
    size: f32 = 1;

    constructor(public name: string, public number: i32, public skin: u32) {
        this.eyes(kBrown);
    }

    hair(cut: Hair, dark: u32, tips: u32, volume: f32 = 1): Player {
        this.cut = cut;
        this.dark = dark;
        this.tips = tips;
        this.shape.volume = volume;
        this.traits[T.beardColor] = <f32>(dark == kBlackHair ? 0x2C1812 : dark);
        return this;
    }

    // `strength` is how much of the skin shows through, 1 for nothing.
    beard(kind: Beard, strength: f32, color: i32 = -1): Player {
        this.traits[T.beard] = <f32><i32>kind;
        this.traits[T.strength] = strength;
        this.shape.beard = kind == Beard.long ? <f32>1.2 : kind == Beard.full ? <f32>0.55 : kind == Beard.boxed || kind == Beard.short ? <f32>0.25 : 0;
        if (color >= 0) {
            this.traits[T.beardColor] = <f32>color;
        }
        return this;
    }

    // Thickness, how far the outer ends go up, and a colour if not that of the hair.
    brows(thick: f32, slant: f32 = 0, color: u32 = 0): Player {
        this.traits[T.brow] = thick;
        this.traits[T.slant] = slant;
        this.traits[T.browColor] = <f32>color;
        return this;
    }

    eyes(iris: u32, open: f32 = 1, tilt: f32 = 0, apart: f32 = 0): Player {
        this.traits[T.iris] = <f32>iris;
        this.traits[T.eye] = open;
        this.traits[T.tilt] = tilt;
        this.traits[T.apart] = apart;
        return this;
    }

    mouth(width: f32, lips: f32): Player {
        this.traits[T.mouth] = width;
        this.traits[T.lips] = lips;
        this.shape.lips = lips;
        return this;
    }

    // Corners of the mouth, up or down.
    smile(up: f32): Player {
        this.traits[T.smile] = up;
        return this;
    }

    bones(jaw: f32, chin: f32, nose: f32, tall: f32): Player {
        this.shape.jaw = jaw;
        this.shape.chin = chin;
        this.shape.nose = nose;
        this.size = tall / 1.83; // metres; everybody else is drawn for 1.83
        return this;
    }

    // The kind of face, with the brow ridge, the nose and the ears.
    face(kind: Face, brow: f32 = 0.3, beak: f32 = 0.4, ears: f32 = 1): Player {
        let f = kFaces[<i32>kind];
        let s = this.shape;
        s.temple = f[0];
        s.cheek = f[1];
        s.square = f[2];
        s.crown = f[3];
        s.point = f[4];
        s.bone = f[5];
        s.brow = brow;
        s.beak = beak;
        s.ears = ears;
        return this;
    }

    private mark(at: i32, wide: i32, v: i32): Player {
        let m = <i32>this.traits[T.marks];
        this.traits[T.marks] = <f32>((m & ~(wide << at)) | (v & wide) << at);
        return this;
    }

    // The cut of the eyes.
    lids(kind: Eyes): Player { return this.mark(0, 3, <i32>kind); }

    // Lines of the years, 0 to 3.
    years(n: i32): Player { return this.mark(2, 3, n); }

    freckles(): Player { return this.mark(4, 1, 1); }

    // A line shaved through the left eyebrow.
    slit(): Player { return this.mark(5, 1, 1); }

    // On his cheek.
    mole(): Player { return this.mark(6, 1, 1); }

    // The hairline, and how high the sides are shaved, 0 to 3.
    edge(line: Line, fade: i32 = 1): Player { return this.mark(7, 7, <i32>line).mark(10, 3, fade); }

    wears(sleeve: Sleeve, wrap: Wrap, socks: Socks, boot: u32): Player {
        this.look = new Look(sleeve, wrap, socks);
        this.boot = boot;
        return this;
    }

    // Skin, hair, face, height and number. The kit goes on first.
    paint(a: Actor): void {
        let p = a.palette;
        p[0] = this.skin;
        p[5] = this.boot;
        p[6] = this.dark;
        p[7] = this.skin;
        p[8] = this.skin;
        p[10] = this.tips;
        a.face = kOwnFace;
        a.number = <f32>this.number;
        a.size = this.size;
        for (let i = 0; i < a.traits.length; i++) {
            a.traits[i] = this.traits[i];
        }
    }
}

// Skins, from fair to dark.
const kPale: u32 = 0xF8D3B8;
const kFair: u32 = 0xF2C19C;
const kOlive: u32 = 0xE6B086;
const kTan: u32 = 0xD29A6C;
const kLight: u32 = 0xBC8258;
const kMid: u32 = 0x9F6844;
const kDeep: u32 = 0x87563A;
const kDark: u32 = 0x704631;
// Hair and eyes.
const kBlackHair: u32 = 0x1E181C;
const kDarkBrown: u32 = 0x35231D;
const kBrown: u32 = 0x3A2015;
const kHazel: u32 = 0x6B4A22;
const kGreen: u32 = 0x5E7A4A;
const kBlue: u32 = 0x3F78B4;
// Boots.
const kWhite: u32 = 0xFAF8F2;
const kGold: u32 = 0xFFC93C;
const kFire: u32 = 0xF0593A;
const kNight: u32 = 0x23202B;
const kSea: u32 = 0x1F9E98;
const kPink: u32 = 0xF26AA0;

function man(name: string, number: i32, skin: u32): Player {
    return new Player(name, number, skin);
}

const kChelsea: Array<Player> = [
    man("Martínez", 1, kOlive).hair(Hair.crew, kDarkBrown, kDarkBrown).beard(Beard.short, 0.62).brows(1.25, -0.05).eyes(kHazel, 0.90).bones(0.09, 0.04, 1.2, 1.95).face(Face.square, 0.7, 0.6, 1.1).lids(Eyes.hooded).years(1).edge(Line.soft, 2),
    man("Hato", 21, kDeep).hair(Hair.sponge, kBlackHair, kBlackHair, 0.8).brows(1.0).eyes(kBrown, 1.05).mouth(1.05, 0.8).smile(0.10).bones(-0.02, 0, 1.25, 1.82).face(Face.round, 0.1, 0.2).lids(Eyes.round).edge(Line.sharp, 1).wears(Sleeve.short, Wrap.none, Socks.medium, kPink),
    man("Colwill", 6, kLight).hair(Hair.curly, kDarkBrown, kDarkBrown, 0.62).beard(Beard.boxed, 0.50).brows(1.1).mouth(1.05, 0.6).bones(0.02, 0.03, 1.15, 1.87).face(Face.oval, 0.4, 0.4, 1.1).edge(Line.sharp, 2),
    man("Lacroix", 5, kDeep).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.boxed, 0.72).brows(1.15, 0.03).mouth(1.05, 0.7).bones(0.05, 0.03, 1.3, 1.90).face(Face.lean, 0.5, 0.3).lids(Eyes.almond).edge(Line.sharp, 2).wears(Sleeve.inner, Wrap.none, Socks.full, kNight),
    man("James", 24, kLight).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.boxed, 0.70).brows(1.2, 0.04).eyes(kBrown, 0.90).mouth(1.0, 0.6).bones(0.08, -0.01, 1.2, 1.79).face(Face.square, 0.6, 0.3).lids(Eyes.hooded).edge(Line.sharp, 1).wears(Sleeve.short, Wrap.left, Socks.full, kWhite),
    man("Rogers", 17, kLight).hair(Hair.curly, kDarkBrown, 0x5A3A26, 0.85).beard(Beard.balbo, 0.55).brows(1.1).mouth(1.05, 0.6).bones(0.04, 0, 1.2, 1.87).face(Face.wide, 0.4, 0.4).edge(Line.sharp, 2).wears(Sleeve.short, Wrap.none, Socks.short, kGold),
    man("Caicedo", 25, kDeep).hair(Hair.dreads, kBlackHair, kBlackHair, 0.62).beard(Beard.patchy, 0.60).brows(1.15, -0.02).eyes(kBrown, 0.95).mouth(1.1, 0.8).bones(0.03, -0.02, 1.35, 1.78).face(Face.round, 0.5, 0.2).edge(Line.soft, 1),
    man("Palmer", 10, kFair).hair(Hair.french, 0x5E4129, 0x7E5A38, 0.80).brows(0.85, 0.05, 0x5E4129).eyes(kBlue, 0.86, 0).mouth(0.92, 0.35).bones(-0.05, 0.05, 0.95, 1.89).face(Face.long, 0.2, 0.6, 1.5).lids(Eyes.hooded).wears(Sleeve.long, Wrap.none, Socks.medium, kWhite),
    man("Neto", 7, kOlive).hair(Hair.quiff, kDarkBrown, 0x4A3022, 0.75).beard(Beard.boxed, 0.62).brows(1.25, 0.04).eyes(kBrown, 0.95).bones(-0.02, 0.01, 1.0, 1.74).face(Face.lean, 0.4, 0.7).lids(Eyes.almond).wears(Sleeve.short, Wrap.both, Socks.medium, kFire),
    man("João Pedro", 9, kTan).hair(Hair.sponge, kBlackHair, 0x3A2A24, 0.60).beard(Beard.balbo, 0.62).brows(1.15, 0.05).eyes(kBrown, 0.92).mouth(1.05, 0.6).bones(0, 0.02, 1.15, 1.82).face(Face.diamond, 0.4, 0.4).lids(Eyes.almond).edge(Line.sharp, 3).slit().wears(Sleeve.long, Wrap.none, Socks.full, kGold),
    man("Estêvão", 41, kLight).hair(Hair.ringlets, kBlackHair, 0x3A2A24, 0.72).brows(1.0, 0.02).eyes(kBrown, 1.12).mouth(1.10, 0.7).smile(0.10).bones(-0.05, -0.02, 1.15, 1.76).face(Face.heart, 0.1, 0.3, 1.2).lids(Eyes.round).edge(Line.none, 2).wears(Sleeve.short, Wrap.left, Socks.short, kPink),
];

const kCity: Array<Player> = [
    man("Donnarumma", 1, kOlive).hair(Hair.waves, kDarkBrown, 0x4A3022, 0.90).beard(Beard.full, 0.85).brows(1.35, -0.02).eyes(kHazel, 0.92).bones(0.05, 0.08, 1.15, 1.96).face(Face.long, 0.7, 1.0).lids(Eyes.hooded).years(1),
    man("O'Reilly", 33, kTan).hair(Hair.ringlets, kDarkBrown, 0x5A3A26, 1.12).brows(1.0).eyes(kHazel, 1.0).mouth(1.0, 0.5).bones(-0.02, 0.03, 1.05, 1.93).face(Face.lean, 0.2, 0.4, 1.2).wears(Sleeve.short, Wrap.none, Socks.medium, kWhite),
    man("Guéhi", 6, kDark).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.boxed, 0.45).brows(1.05).mouth(1.10, 0.8).bones(0.04, -0.02, 1.35, 1.82).face(Face.round, 0.3, 0.1).edge(Line.soft, 1),
    man("Dias", 3, kOlive).hair(Hair.side, kBlackHair, 0x2E2220, 0.75).beard(Beard.short, 0.72).brows(1.35, 0.05).eyes(kBrown, 0.90).bones(0.08, 0.03, 1.05, 1.87).face(Face.square, 1.0, 0.6).lids(Eyes.hooded).years(1).wears(Sleeve.short, Wrap.left, Socks.full, kNight),
    man("Khusanov", 45, kFair).hair(Hair.crew, kBlackHair, kBlackHair, 0.70).brows(1.2, 0.05).eyes(kBrown, 0.80, 0.08).bones(0.06, 0, 1.1, 1.86).face(Face.wide, 0.5, 0.2).lids(Eyes.almond),
    man("Fernández", 17, kOlive).hair(Hair.quiff, kDarkBrown, 0x4A3022, 0.60).beard(Beard.boxed, 0.55).brows(1.2, 0.04).eyes(kBrown, 0.92).bones(-0.01, 0.01, 1.0, 1.78).face(Face.oval, 0.4, 0.5).lids(Eyes.almond).wears(Sleeve.long, Wrap.both, Socks.full, kWhite),
    man("Anderson", 5, kPale).hair(Hair.fringe, 0x6B442A, 0x8A5A36, 0.85).beard(Beard.stubble, 0.40).brows(0.95, 0, 0x6B442A).eyes(kBlue, 0.95).bones(0.02, 0.02, 1.0, 1.79).face(Face.heart, 0.3, 0.4, 1.2),
    man("Cherki", 10, kTan).hair(Hair.sponge, kBlackHair, kBlackHair, 0.62).beard(Beard.boxed, 0.55).brows(1.3, 0.03).eyes(kBrown, 1.0).mouth(1.05, 0.5).bones(0.06, -0.02, 1.15, 1.77).face(Face.round, 0.5, 0.5).edge(Line.sharp, 2).wears(Sleeve.short, Wrap.right, Socks.short, kGold),
    man("Doku", 11, kDark).hair(Hair.twists, kBlackHair, kBlackHair, 0.72).beard(Beard.soul, 0.50).brows(1.0).eyes(kBrown, 1.05).mouth(1.10, 0.8).bones(-0.02, -0.03, 1.35, 1.73).face(Face.round, 0.2, 0.1, 1.1).lids(Eyes.round).edge(Line.sharp, 2).wears(Sleeve.short, Wrap.none, Socks.short, kFire),
    man("Haaland", 9, kPale).hair(Hair.bun, 0xD9B36A, 0xF2D898).beard(Beard.none, 0.45, 0xC79A5A).brows(0.85, 0.03, 0xB98E50).eyes(kBlue, 0.82, 0.03).mouth(1.15, 0.45).bones(0.12, 0.06, 1.15, 1.95).face(Face.long, 0.9, 0.6).lids(Eyes.hooded).wears(Sleeve.long, Wrap.none, Socks.full, kWhite),
    man("Semenyo", 42, kDark).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.full, 0.70).brows(1.15, 0.03).mouth(1.05, 0.7).bones(0.05, 0.01, 1.3, 1.85).face(Face.diamond, 0.5, 0.2).edge(Line.sharp, 2).wears(Sleeve.inner, Wrap.none, Socks.medium, kSea),
];

const kLiverpool: Array<Player> = [
    man("Alisson", 1, kFair).hair(Hair.waves, 0x4A2E1E, 0x6E4629, 0.85).beard(Beard.full, 0.92, 0x6A3F24).brows(1.15, -0.02).eyes(kGreen, 0.92).bones(0.07, 0.05, 1.1, 1.93).face(Face.square, 0.6, 0.7).years(2),
    man("Kerkez", 6, kFair).hair(Hair.crew, kBlackHair, kDarkBrown, 0.80).beard(Beard.stubble, 0.45).brows(1.25, 0.05).eyes(kBrown, 0.95).bones(-0.03, 0.02, 1.05, 1.80).face(Face.diamond, 0.6, 0.6, 1.2).lids(Eyes.almond).wears(Sleeve.short, Wrap.none, Socks.medium, kFire),
    man("Van Dijk", 4, kLight).hair(Hair.knot, kBlackHair, 0x2E2220).beard(Beard.long, 0.85).brows(1.15, 0.03).eyes(kBrown, 0.86).mouth(1.05, 0.5).bones(0.08, 0.05, 1.15, 1.95).face(Face.square, 0.8, 0.5).lids(Eyes.hooded).years(1).edge(Line.back, 1).wears(Sleeve.long, Wrap.none, Socks.full, kNight),
    man("Araújo", 33, kMid).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.patchy, 0.55).brows(1.15, 0.02).eyes(kBrown, 0.90).mouth(1.1, 0.7).bones(0.09, 0.02, 1.3, 1.88).face(Face.square, 1.0, 0.4).lids(Eyes.hooded).edge(Line.high, 1),
    man("Frimpong", 30, kDark).hair(Hair.dreads, kBlackHair, kBlackHair, 0.66).beard(Beard.soul, 0.45).brows(0.95).eyes(kBrown, 1.12).mouth(1.15, 0.8).smile(0.10).bones(-0.05, -0.03, 1.3, 1.71).face(Face.heart, 0.1, 0.2, 1.3).lids(Eyes.round).edge(Line.soft, 1).wears(Sleeve.inner, Wrap.none, Socks.short, kPink),
    man("Mac Allister", 10, kPale).hair(Hair.side, 0x6E3E22, 0x96592F, 0.70).beard(Beard.short, 0.85, 0x9A5228).brows(1.0, 0, 0x6E3E22).eyes(kBlue, 0.95).bones(-0.01, 0, 1.0, 1.76).face(Face.round, 0.3, 0.4, 1.1).freckles(),
    man("Gravenberch", 38, kDeep).hair(Hair.twists, kBlackHair, 0x3A2A24, 1.10).beard(Beard.patchy, 0.40).brows(1.0, 0.02).eyes(kBrown, 0.92).mouth(1.05, 0.8).bones(-0.02, 0.03, 1.2, 1.90).face(Face.long, 0.2, 0.3).lids(Eyes.almond).edge(Line.sharp, 2).wears(Sleeve.short, Wrap.none, Socks.medium, kWhite),
    man("Szoboszlai", 8, kFair).hair(Hair.slick, 0x6A4A2C, 0x94703F, 1.05).beard(Beard.stubble, 0.50, 0x7E5833).brows(1.05, 0.06, 0x5A3F26).eyes(kBlue, 0.88, 0.03).bones(-0.02, 0.05, 0.95, 1.87).face(Face.lean, 0.7, 0.8).lids(Eyes.almond).wears(Sleeve.short, Wrap.left, Socks.full, kWhite),
    man("Barcola", 29, kLight).hair(Hair.sponge, kBlackHair, 0x3A2A24, 0.78).beard(Beard.moustache, 0.35).brows(1.0, 0.02).eyes(kBrown, 1.0).mouth(1.0, 0.6).bones(-0.05, 0.04, 1.1, 1.82).face(Face.lean, 0.2, 0.4, 1.2).edge(Line.sharp, 3).wears(Sleeve.short, Wrap.none, Socks.short, kGold),
    man("Isak", 9, kMid).hair(Hair.sponge, kBlackHair, kBlackHair, 0.66).beard(Beard.horseshoe, 0.45).brows(0.95).eyes(kBrown, 0.92).mouth(0.95, 0.6).bones(-0.08, 0.08, 1.05, 1.92).face(Face.long, 0.3, 0.5, 1.1).lids(Eyes.hooded).edge(Line.high, 2).wears(Sleeve.long, Wrap.none, Socks.full, kFire),
    man("Wirtz", 7, kFair).hair(Hair.fringe, 0x6E5030, 0x8E6B40, 1.15).beard(Beard.stubble, 0.32).brows(0.95, 0, 0x5E4429).eyes(kBlue, 0.96).bones(-0.05, 0, 1.0, 1.77).face(Face.heart, 0.2, 0.5, 1.2).wears(Sleeve.short, Wrap.right, Socks.medium, kWhite),
];

const kUnited: Array<Player> = [
    man("Lammens", 1, kPale).hair(Hair.side, 0x7A5732, 0xA37C48, 0.85).beard(Beard.stubble, 0.40).brows(1.0, 0, 0x6A4A2A).eyes(kBlue, 0.94).bones(0.02, 0.05, 1.0, 1.93).face(Face.long, 0.4, 0.6, 1.2),
    man("Shaw", 23, kFair).hair(Hair.french, 0x4E3322, 0x6A4730, 0.55).beard(Beard.short, 0.62).brows(1.1, 0).eyes(kBlue, 0.90).bones(0.10, -0.01, 1.1, 1.80).face(Face.wide, 0.6, 0.4).years(1),
    man("Maguire", 5, kPale).hair(Hair.side, 0x4E3422, 0x6A4A30, 0.55).beard(Beard.stubble, 0.42).brows(1.05, -0.05, 0x5F4128).eyes(kBlue, 0.82).mouth(1.05, 0.3).bones(0.14, 0.09, 1.2, 1.94).face(Face.square, 1.0, 0.7, 1.2).lids(Eyes.hooded).years(3),
    man("De Ligt", 4, kPale).hair(Hair.slick, 0xA27B45, 0xCFA868, 0.85).beard(Beard.stubble, 0.42, 0xA0733C).brows(1.0, 0.04, 0x8A6638).eyes(kBlue, 0.90).bones(0.10, 0.04, 1.05, 1.89).face(Face.square, 0.7, 0.5),
    man("Dalot", 2, kOlive).hair(Hair.quiff, kBlackHair, 0x35231D).beard(Beard.boxed, 0.70).brows(1.3, 0.05).eyes(kBrown, 0.95).bones(-0.01, 0.02, 1.0, 1.83).face(Face.diamond, 0.5, 0.6).lids(Eyes.almond).wears(Sleeve.short, Wrap.none, Socks.medium, kWhite),
    man("Mainoo", 37, kMid).hair(Hair.sponge, kBlackHair, 0x3A2A24, 0.80).brows(1.0).eyes(kBrown, 0.98).mouth(1.05, 0.7).bones(-0.04, -0.01, 1.2, 1.75).face(Face.oval, 0.1, 0.3).lids(Eyes.almond).edge(Line.sharp, 2).wears(Sleeve.short, Wrap.none, Socks.medium, kGold),
    man("Santos", 17, kLight).hair(Hair.curly, kBlackHair, kBlackHair, 0.58).beard(Beard.anchor, 0.50).brows(1.1, 0.02).eyes(kBrown, 1.0).mouth(1.05, 0.6).bones(0, 0, 1.2, 1.80).face(Face.oval, 0.4, 0.4).edge(Line.sharp, 2),
    man("Fernandes", 8, kOlive).hair(Hair.side, kBlackHair, 0x35231D, 0.72).beard(Beard.short, 0.72).brows(1.2, -0.04).eyes(kBrown, 0.92).bones(-0.05, 0.05, 1.1, 1.79).face(Face.lean, 0.5, 0.9, 1.1).years(2).wears(Sleeve.long, Wrap.left, Socks.full, kWhite),
    man("Rashford", 9, kMid).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.balbo, 0.45).brows(1.0, 0.03).eyes(kBrown, 0.96).mouth(1.10, 0.6).smile(0.10).bones(-0.03, 0.02, 1.2, 1.85).face(Face.lean, 0.2, 0.3, 1.3).lids(Eyes.almond).edge(Line.sharp, 3).slit().wears(Sleeve.inner, Wrap.none, Socks.full, kFire),
    man("Šeško", 30, kFair).hair(Hair.quiff, 0x5A3F28, 0x86623A, 1.15).beard(Beard.stubble, 0.28).brows(1.0, 0.05, 0x4E3522).eyes(kGreen, 0.92).bones(-0.02, 0.05, 1.0, 1.95).face(Face.long, 0.5, 0.6, 1.1).lids(Eyes.almond).wears(Sleeve.long, Wrap.none, Socks.full, kNight),
    man("Mbeumo", 19, kDeep).hair(Hair.dreads, kBlackHair, 0x5A3A26, 0.90).beard(Beard.boxed, 0.70).brows(1.1).eyes(kBrown, 1.0).mouth(1.10, 0.8).smile(0.10).bones(0.03, -0.01, 1.3, 1.73).face(Face.round, 0.3, 0.2).edge(Line.sharp, 1).wears(Sleeve.short, Wrap.right, Socks.short, kSea),
];

const kArsenal: Array<Player> = [
    man("Raya", 1, kOlive).hair(Hair.slick, kBlackHair, kDarkBrown, 0.70).beard(Beard.full, 0.80).brows(1.3, 0.03).eyes(kBrown, 0.92).bones(0.02, 0.03, 1.1, 1.83).face(Face.oval, 0.6, 0.9).years(1),
    man("Hincapié", 5, kTan).hair(Hair.curtains, kBlackHair, 0x35231D).beard(Beard.horseshoe, 0.45).brows(1.15, 0.02).eyes(kBrown, 0.92).mouth(1.0, 0.4).bones(-0.02, 0.02, 1.15, 1.84).face(Face.diamond, 0.5, 0.4).lids(Eyes.almond).mole(),
    man("Gabriel", 6, kMid).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.anchor, 0.70).brows(1.2, 0.05).eyes(kBrown, 0.86).mouth(1.10, 0.7).bones(0.06, 0.05, 1.25, 1.90).face(Face.long, 0.8, 0.4).lids(Eyes.hooded).edge(Line.high, 2).wears(Sleeve.short, Wrap.both, Socks.full, kNight),
    man("Saliba", 2, kDark).hair(Hair.buzz, kBlackHair, kBlackHair).beard(Beard.patchy, 0.50).brows(1.0).eyes(kBrown, 0.92).mouth(1.10, 0.8).bones(0, 0.04, 1.3, 1.92).face(Face.long, 0.3, 0.2, 1.1).edge(Line.soft, 1),
    man("Timber", 12, kDeep).hair(Hair.dreads, kBlackHair, kBlackHair, 0.85).beard(Beard.boxed, 0.68).brows(1.1, 0.02).eyes(kBrown, 0.95).mouth(1.05, 0.7).bones(0.03, -0.01, 1.25, 1.79).face(Face.oval, 0.4, 0.2).edge(Line.sharp, 1).wears(Sleeve.short, Wrap.none, Socks.medium, kFire),
    man("Guimarães", 39, kOlive).hair(Hair.crew, kBlackHair, 0x35231D).beard(Beard.full, 0.74).brows(1.3, -0.02).eyes(kBrown, 0.96).bones(0.03, 0.01, 1.15, 1.82).face(Face.round, 0.7, 0.6).years(1).edge(Line.none, 2),
    man("Rice", 41, kFair).hair(Hair.quiff, 0x4E3422, 0x73502F, 1.0).beard(Beard.short, 0.42, 0x6A472C).brows(1.1, 0.02, 0x4E3422).eyes(kBlue, 0.94).mouth(1.10, 0.35).bones(0.07, 0.03, 1.05, 1.88).face(Face.square, 0.5, 0.5, 1.1).wears(Sleeve.short, Wrap.none, Socks.full, kWhite),
    man("Ødegaard", 8, kPale).hair(Hair.side, 0x9C7440, 0xD0A862, 0.90).brows(0.85, 0, 0x7E5C34).eyes(kBlue, 0.96).mouth(0.92, 0.35).bones(-0.08, 0.03, 0.9, 1.78).face(Face.heart, 0.2, 0.5).lids(Eyes.almond).wears(Sleeve.long, Wrap.none, Socks.full, kWhite),
    man("Tzolis", 17, kOlive).hair(Hair.fringe, kDarkBrown, 0x4A3022, 0.90).beard(Beard.stubble, 0.45).brows(1.25, 0.03).eyes(kBrown, 0.98).bones(-0.03, 0.01, 1.05, 1.79).face(Face.oval, 0.4, 0.6).wears(Sleeve.short, Wrap.none, Socks.short, kPink),
    man("Havertz", 29, kFair).hair(Hair.curtains, kDarkBrown, 0x4E3424, 0.95).beard(Beard.stubble, 0.35).brows(1.15, -0.03).eyes(kGreen, 0.94).bones(-0.07, 0.07, 1.0, 1.93).face(Face.long, 0.4, 0.9, 1.1).lids(Eyes.hooded).wears(Sleeve.long, Wrap.none, Socks.full, kGold),
    man("Saka", 7, kDeep).hair(Hair.sponge, kBlackHair, kBlackHair, 0.80).beard(Beard.patchy, 0.45).brows(1.0, 0).eyes(kBrown, 1.12).mouth(1.15, 0.8).smile(0.10).bones(-0.02, -0.02, 1.3, 1.78).face(Face.round, 0.1, 0.2, 1.3).lids(Eyes.round).edge(Line.sharp, 2).wears(Sleeve.short, Wrap.left, Socks.short, kFire),
];

// In the order of kKits. The first has no real club, so nobody real.
export const kRosters: Array<Array<Player>> = [[], kChelsea, kCity, kLiverpool, kUnited, kArsenal];
// Who comes out of the locker first, for each.
export const kStars: StaticArray<i32> = [6, 7, 9, 10, 7, 10];

export function playerOf(kit: i32, n: i32): Player? {
    let r = kRosters[kit];
    return n >= 0 && n < r.length ? r[n] : null;
}

// Who stands on the side line for each club, season 2026/27.
export const kBosses: Array<Player> = [
    man("Coach", 0, kTan).hair(Hair.crew, 0x6A6670, 0x9A96A0).beard(Beard.moustache, 0.70, 0x6A6670).brows(1.2).years(2),
    man("Alonso", 0, kFair).hair(Hair.side, 0x4A2E1E, 0x6E4629, 0.72).beard(Beard.short, 0.62, 0x7A4A2A).brows(1.0).eyes(kGreen, 0.92).bones(0.02, 0.03, 1.0, 1.83).years(2),
    man("Maresca", 0, kOlive).hair(Hair.buzz, 0x8A6A58, 0x8A6A58).beard(Beard.boxed, 0.72, 0x3A2A24).brows(1.2).eyes(kBrown, 0.90).bones(0.04, 0.02, 1.1, 1.82).years(2),
    man("Iraola", 0, kOlive).hair(Hair.waves, kBlackHair, 0x35231D, 0.70).beard(Beard.stubble, 0.55).brows(1.2, 0.02).eyes(kBrown, 0.92).bones(-0.03, 0.04, 1.05, 1.83).years(2),
    man("Carrick", 0, kFair).hair(Hair.crew, 0x5E4129, 0x7E5A38, 0.80).beard(Beard.stubble, 0.40, 0x6A472C).brows(1.0, 0, 0x5E4129).eyes(kBlue, 0.90).bones(0.03, 0.02, 1.1, 1.85).years(2),
    man("Arteta", 0, kOlive).hair(Hair.side, kBlackHair, 0x35231D, 0.85).beard(Beard.stubble, 0.40).brows(1.35, 0.03).eyes(kBrown, 0.92).bones(0.05, 0.03, 1.05, 1.80).years(2),
];
// How good each side is, for the card before a match and the odds on it.
export const kRatings: StaticArray<i32> = [74, 85, 88, 87, 84, 88];
