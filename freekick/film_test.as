// The films, what is written before a match, and the grounds.
import { Vector } from "rive/vector";
import { Expect, Tests } from "rive/test";
import { boards } from "./arena";
import { kDay, kDayPart, kDeal, kDealPart, Day, Deal } from "./film";
import { Record, odds } from "./filmhud";
import { Ground, kGrounds, mouth, outward } from "./grounds";
import { kKits } from "./kit";
import { Mesh } from "./mesh";
import { kBosses, kRatings } from "./roster";

// Nothing stands between the tunnel and the grass.
@editTime
function open(expect: Expect, g: Ground): void {
    let m = new Mesh();
    let door = mouth(g, 0);
    boards(m, g.colors, g.chants, g.tunnel == 2 ? 3 : 2, door.z);
    let shut = 0;
    let beside = 0;
    for (let i = 0; i < m.index.length; i += 3) {
        let a = m.position(m.index[i]);
        let b = m.position(m.index[i + 1]);
        let c = m.position(m.index[i + 2]);
        if (a.x * door.x < 0 || Mathf.abs(a.x) < 20) {
            continue;
        }
        let from = Mathf.min(a.z, Mathf.min(b.z, c.z));
        let to = Mathf.max(a.z, Mathf.max(b.z, c.z));
        if (from < door.z + 1.8 && to > door.z - 1.8) {
            shut++;
        } else {
            beside++;
        }
    }
    expect.that(shut).is(0);
    expect.that(beside).greaterThan(10);
}

@editTime
export class FilmTests extends Tests {
    override run(): void {
        group("film", () => {
            test("every shot has a length and a place", (expect) => {
                expect.that(kDay.length).is(<i32>Day.tunnel + 1);
                expect.that(kDayPart.length).is(kDay.length);
                expect.that(kDeal.length).is(<i32>Deal.tifo + 1);
                expect.that(kDealPart.length).is(kDeal.length);
                // Only the contract and the last card wait for a finger.
                for (let i = 0; i < kDeal.length; i++) {
                    expect.that(kDeal[i] == 0 ? 1 : 0).is(i == Deal.contract || i == Deal.tifo ? 1 : 0);
                }
                for (let i = 0; i < kDay.length; i++) {
                    expect.that(kDay[i]).greaterThan(1);
                }
            });
            test("the odds make a hundred and favour the better team", (expect) => {
                for (let a = 0; a < kRatings.length; a++) {
                    for (let b = 0; b < kRatings.length; b++) {
                        let p = odds(kRatings[a], kRatings[b]);
                        expect.that(p[0] + p[1] + p[2]).is(100);
                        expect.that(p[0]).greaterThan(0);
                        expect.that(p[2]).greaterThan(0);
                        if (kRatings[a] > kRatings[b] + 1) {
                            expect.that(p[0]).greaterThan(p[2]);
                        }
                    }
                }
            });
            test("the form is kept, the latest last", (expect) => {
                let r = new Record();
                r.add(2, 1);
                r.add(0, 0);
                r.add(1, 3);
                expect.that(r.form).is("WDL");
                expect.that(r.goals).is(3);
            });
        });
        group("grounds", () => {
            test("every club has its own, and somebody in charge", (expect) => {
                expect.that(kGrounds.length).is(kKits.length);
                expect.that(kBosses.length).is(kKits.length);
                expect.that(kRatings.length).is(kKits.length);
                for (let i = 0; i < kGrounds.length; i++) {
                    expect.that(kGrounds[i].sides.length).is(8);
                    for (let j = 0; j < i; j++) {
                        expect.that(kGrounds[i].name == kGrounds[j].name ? 1 : 0).is(0);
                    }
                }
            });
            test("the way out of the tunnel is open and leads to the grass", (expect) => {
                for (let i = 0; i < kGrounds.length; i++) {
                    let g = kGrounds[i];
                    open(expect, g);
                    let turn = outward(g);
                    let p = mouth(g, 0) + Vector.xyz(Mathf.sin(turn), 0, Mathf.cos(turn)) * 8;
                    expect.that(Mathf.abs(p.x)).lessThan(24);
                }
            });
        });
    }
}
