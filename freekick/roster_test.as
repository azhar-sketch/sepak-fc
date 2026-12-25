// The clubs' players: eleven each, told apart, and every one of them a whole man.
import { Expect, Tests } from "rive/test";
import { buildBody } from "./body";
import { Cast } from "./cast";
import { Look, Sleeve, kKits } from "./kit";
import { Mesh } from "./mesh";
import { kShotDistance } from "./physics";
import { kRosters, kStars, playerOf } from "./roster";

// Every body of a club can be built, in one piece and no higher than a man.
@editTime
function whole(expect: Expect, club: i32): void {
    let r = kRosters[club];
    for (let i = 0; i < r.length; i++) {
        let p = r[i];
        let m = new Mesh();
        buildBody(m, p.cut, i == 0, i == 0 ? new Look(Sleeve.long) : p.look, p.shape);
        expect.that(<i32>m.vertexCount).greaterThan(3000);
        expect.that(<i32>m.vertexCount).lessThan(65536);
        let ok = true;
        for (let v: u32 = 0; v < m.vertexCount; v++) {
            let at = m.position(v);
            ok = ok && at.y > -0.05 && at.y < 1.9 && Mathf.abs(at.x) < 0.6 && Mathf.abs(at.z) < 0.35;
        }
        expect.that(ok ? 1 : 0).is(1);
    }
}

@editTime
export class RosterTests extends Tests {
    override run(): void {
        group("roster", () => {
            test("every club has eleven, no number or name twice", (expect) => {
                expect.that(kRosters.length).is(kKits.length);
                expect.that(kStars.length).is(kKits.length);
                expect.that(kRosters[0].length).is(0);
                for (let k = 1; k < kRosters.length; k++) {
                    let r = kRosters[k];
                    expect.that(r.length).is(11);
                    for (let i = 0; i < r.length; i++) {
                        expect.that(r[i].name.length).greaterThan(2);
                        expect.that(r[i].number).greaterThan(0);
                        expect.that(r[i].number).lessThan(100);
                        for (let j = 0; j < i; j++) {
                            expect.that(r[i].number == r[j].number || r[i].name == r[j].name ? 1 : 0).is(0);
                        }
                    }
                    expect.that(kStars[k]).greaterThan(0);
                    expect.that(kStars[k]).lessThan(11);
                }
            });
            test("no two of a club look the same", (expect) => {
                for (let k = 1; k < kRosters.length; k++) {
                    let r = kRosters[k];
                    for (let i = 0; i < r.length; i++) {
                        for (let j = 0; j < i; j++) {
                            let a = r[i];
                            let b = r[j];
                            let differ = (a.cut != b.cut ? 1 : 0) + (a.skin != b.skin ? 1 : 0) + (a.dark != b.dark ? 1 : 0)
                                + (a.traits[0] != b.traits[0] ? 1 : 0) + (a.shape.jaw != b.shape.jaw ? 1 : 0) + (a.size != b.size ? 1 : 0);
                            expect.that(differ).greaterThan(1);
                        }
                    }
                }
            });
            test("the bodies of club 1 are whole", (expect) => { whole(expect, 1); });
            test("the bodies of club 2 are whole", (expect) => { whole(expect, 2); });
            test("the bodies of club 3 are whole", (expect) => { whole(expect, 3); });
            test("the bodies of club 4 are whole", (expect) => { whole(expect, 4); });
            test("the bodies of club 5 are whole", (expect) => { whole(expect, 5); });
            test("he keeps his place, and your own man his clothes", (expect) => {
                let cast = new Cast(-2.6, kShotDistance);
                cast.wear(0);
                expect.that(cast.player == null ? 1 : 0).is(1);
                cast.look.sleeve = Sleeve.long;
                cast.keep();
                for (let k = 1; k < 6; k++) {
                    cast.wear(k);
                    let first = cast.star;
                    expect.that(cast.me.number).is(<f32>playerOf(k, first)!.number);
                    for (let i = 0; i < 10; i++) {
                        cast.swap(1);
                        expect.that(cast.star).greaterThan(0);
                        expect.that(cast.star).lessThan(11);
                    }
                    expect.that(cast.star).is(first);
                    cast.swap(-1);
                    cast.swap(1);
                    expect.that(cast.star).is(first);
                }
                cast.wear(0);
                expect.that(<i32>cast.look.sleeve).is(<i32>Sleeve.long);
                expect.that(cast.me.number).is(10);
                expect.that(cast.me.size).is(1);
            });
        });
    }
}
