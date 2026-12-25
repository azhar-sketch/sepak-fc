// What a player wears: the shirts, and how he likes his sleeves, his wrist and
// his socks. Club colours, with patterns and badges of our own: no real
// crests and no sponsors.
export enum Sleeve { short = 0, long = 1, inner = 2 }
export enum Wrap { none = 0, left = 1, right = 2, both = 3 } // tape, on his own left or right
export enum Socks { full = 0, medium = 1, short = 2 }

export class Look {
    sleeve: Sleeve;
    wrap: Wrap;
    socks: Socks;
    trousers: bool = false; // long ones, for a day off the pitch

    constructor(sleeve: Sleeve = Sleeve.short, wrap: Wrap = Wrap.none, socks: Socks = Socks.full) {
        this.sleeve = sleeve;
        this.wrap = wrap;
        this.socks = socks;
    }
}

export class Kit {
    // 0xRRGGBB. `inner` is the tight sleeve under a short one, `band` the top of the socks.
    constructor(
        public name: string, public pattern: i32,
        public shirt: u32, public sleeve: u32, public trim: u32, public shorts: u32, public sock: u32, public band: u32,
        public inner: u32, public boot: u32, public number: u32) {}

    get red(): bool {
        let r = <i32>(this.shirt >> 16 & 255);
        return r > 160 && <i32>(this.shirt & 255) < 90;
    }

    dress(p: StaticArray<u32>): void {
        p[1] = this.shirt;
        p[2] = this.trim;
        p[3] = this.shorts;
        p[4] = this.sock;
        p[5] = this.boot;
        p[9] = this.number;
        p[11] = this.sleeve;
        p[12] = this.inner;
        p[13] = this.band;
    }
}

// Patterns 4 and up are drawn in shaders/scene.wgsl, shirt().
export const kKits: Array<Kit> = [
    new Kit("Home town", 1, 0x1E9A95, 0x1E9A95, 0xFBF0D4, 0x2C3560, 0xFBF0D4, 0x1E9A95, 0x2C3560, 0xF0593A, 0xFFF6DF),
    new Kit("Chelsea", 4, 0x1F4FC8, 0x1F4FC8, 0xFFFFFF, 0x1F4FC8, 0xFAF8F2, 0x1F4FC8, 0x18307E, 0xFFC93C, 0xFFFFFF),
    new Kit("Man City", 5, 0x7CC6F2, 0x7CC6F2, 0x1D2C5E, 0xFAF8F2, 0x7CC6F2, 0xFAF8F2, 0x1D2C5E, 0xF0593A, 0x1D2C5E),
    new Kit("Liverpool", 6, 0xCF1B2F, 0xCF1B2F, 0xFFE9B8, 0xCF1B2F, 0xCF1B2F, 0xFFE9B8, 0x7E1224, 0xFAF8F2, 0xFFE9B8),
    new Kit("Man United", 7, 0xE0242C, 0xE0242C, 0x23202B, 0xFAF8F2, 0x23202B, 0xE0242C, 0x23202B, 0xFFC93C, 0xFFFFFF),
    new Kit("Arsenal", 8, 0xE3202F, 0xFAF8F2, 0xFAF8F2, 0xFAF8F2, 0xE3202F, 0xFAF8F2, 0xE3202F, 0x1D2C5E, 0xFFFFFF),
];

// What they put on when the hosts wear nearly the same.
export const kAway: Array<Kit> = [
    new Kit("Home town", 1, 0xFBF0D4, 0xFBF0D4, 0x1E9A95, 0x1E9A95, 0xFBF0D4, 0x1E9A95, 0x2C3560, 0xF0593A, 0x2C3560),
    new Kit("Chelsea", 4, 0xF4F1E6, 0xF4F1E6, 0x1F4FC8, 0xF4F1E6, 0xF4F1E6, 0x1F4FC8, 0x18307E, 0xFFC93C, 0x1F4FC8),
    new Kit("Man City", 5, 0x2B2D42, 0x2B2D42, 0x7CC6F2, 0x2B2D42, 0x2B2D42, 0x7CC6F2, 0x1D2C5E, 0xF0593A, 0x7CC6F2),
    new Kit("Liverpool", 6, 0xF6EFDC, 0xF6EFDC, 0xCF1B2F, 0x23402E, 0xF6EFDC, 0xCF1B2F, 0x7E1224, 0xCF1B2F, 0xCF1B2F),
    new Kit("Man United", 7, 0xF4F1EC, 0xF4F1EC, 0x23202B, 0x23202B, 0xF4F1EC, 0x23202B, 0x23202B, 0xE0242C, 0x23202B),
    new Kit("Arsenal", 8, 0xF2D544, 0xF2D544, 0x1D2C5E, 0x1D2C5E, 0xF2D544, 0x1D2C5E, 0x1D2C5E, 0xE3202F, 0x1D2C5E),
];

// The other side, in red, or in blue against a team in red.
export const kRivals: Array<Kit> = [
    new Kit("Red", 2, 0xE4533A, 0xE4533A, 0xFFEFD2, 0x40304A, 0xE4533A, 0xFFEFD2, 0xFFEFD2, 0xF6F3EA, 0xFFF6DF),
    new Kit("Blue", 2, 0x2F6FB5, 0x2F6FB5, 0xFFEFD2, 0x2B2F52, 0x2F6FB5, 0xFFEFD2, 0xFFEFD2, 0xF6F3EA, 0xFFF6DF),
];
export const kKeeperKit: Kit = new Kit("Keeper", 3, 0xF8C02F, 0xF8C02F, 0x2B2F52, 0x2B2F52, 0xF8C02F, 0x2B2F52, 0x2B2F52, 0x1F9E98, 0xFFF6DF);

export const kSleeveNames: Array<string> = ["Short", "Long", "Inner"];
export const kWrapNames: Array<string> = ["None", "Left", "Right", "Both"];
export const kSockNames: Array<string> = ["Full", "Medium", "Short"];
