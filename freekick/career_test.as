// A career: the calendar, the table, the money and the string that keeps it.
import { Tests } from "rive/test";
import { Career, kCalendar, kClubs, kFinal, kSemi, money } from "./career";

@editTime
function born(seed: u32, club: i32 = 0): Career {
    let c = new Career();
    c.start("Test Man", club, seed);
    return c;
}

@editTime
function season(c: Career): void {
    while (c.end == null) {
        c.sim();
        c.offers = [];
    }
}

export class CareerTests extends Tests {
    override run(): void {
        group("a career", () => {
            test("he meets every club twice, once at home", (expect) => {
                for (let s = 1; s < 4; s++) {
                    let c = born(s, s);
                    c.season = s;
                    let at: StaticArray<i32> = [0, 0, 0, 0, 0, 0];
                    let to: StaticArray<i32> = [0, 0, 0, 0, 0, 0];
                    for (let w = 0; w < kCalendar.length; w++) {
                        let f = c.fixture(w);
                        if (f != null && f.round < kSemi) {
                            if (f.home == c.club) {
                                at[f.away]++;
                            } else {
                                to[f.home]++;
                            }
                        }
                    }
                    for (let k = 0; k < kClubs; k++) {
                        expect.that(at[k]).is(k == c.club ? 0 : 1);
                        expect.that(to[k]).is(k == c.club ? 0 : 1);
                    }
                }
            });
            test("a season adds up", (expect) => {
                for (let s = 1; s < 9; s++) {
                    let c = born(s, s % kClubs);
                    season(c);
                    let sum = 0;
                    let made = 0;
                    let let_in = 0;
                    for (let k = 0; k < kClubs; k++) {
                        expect.that(c.table[k * 5] + c.table[k * 5 + 1] + c.table[k * 5 + 2]).is(10);
                        sum += c.points(k);
                        made += c.table[k * 5 + 3];
                        let_in += c.table[k * 5 + 4];
                    }
                    expect.that(made).is(let_in);
                    expect.that(sum).greaterThan(59);
                    expect.that(sum).lessThan(91);
                    expect.that(c.end!.cup).greaterThanOrEqual(0);
                }
            });
            test("ten years go by and he is better for it", (expect) => {
                let c = born(3);
                let first = c.ovr;
                for (let y = 0; y < 10; y++) {
                    season(c);
                    console.log("CAREER year " + c.season.toString() + " age " + c.age.toString() + " ovr " + c.ovr.toString() + " goals " + c.goals.toString() + "/" + c.apps.toString()
                        + " place " + c.place.toString() + " fans " + c.fans.toString() + " cash " + money(c.cash) + " worth " + c.worth.toString() + " trust " + c.trust.toString() + " fair " + c.fair(1).toString() + "/" + c.fair(0).toString());
                    c.anew();
                }
                expect.that(c.ovr).greaterThan(first + 100);
                expect.that(c.ovr).lessThan(901);
                expect.that(c.season).is(11);
            });
            test("a win in the final is the cup", (expect) => {
                let c = born(5, 2);
                while (c.week < 3) {
                    c.played(1, 0, 1, false);
                }
                expect.that(c.next!.round).is(kSemi);
                c.played(1, 1, 0, true); // on penalties
                expect.that(c.cupRun).is(1);
                while (c.week < 9) {
                    c.played(1, 0, 0, false);
                }
                expect.that(c.next!.round).is(kFinal);
                c.played(2, 1, 1, false);
                expect.that(c.cups).is(1);
                expect.that(c.place).is(1);
            });
            test("out of the cup, the final is a week off", (expect) => {
                let c = born(5, 2);
                while (c.week < 3) {
                    c.sim();
                }
                c.played(0, 1, 0, false);
                while (c.week < 9) {
                    c.sim();
                }
                expect.that(c.next == null).is(true);
                c.sim();
                expect.that(c.week).is(10);
            });
            test("it comes back from its string just as it was", (expect) => {
                let c = born(9, 1);
                for (let i = 0; i < 7; i++) {
                    c.sim();
                }
                c.train(4);
                c.post(1);
                let text = c.save();
                let d = Career.load(text);
                expect.that(d != null).is(true);
                expect.that(d!.save()).is(text);
                c.sim();
                d!.sim();
                expect.that(d!.save()).is(c.save());
                console.log("CAREER string " + text.length.toString());
            });
            test("rubbish is not a career", (expect) => {
                expect.that(Career.load("") == null).is(true);
                expect.that(Career.load("SFC1|a|1,2|3|4|5|6|7|8|9|10") == null).is(true);
            });
            test("he pays for what he buys, once", (expect) => {
                let c = born(2);
                expect.that(c.buy(0, 1)).is(false);
                c.cash = 1000;
                expect.that(c.buy(0, 1)).is(true);
                expect.that(c.cash).is(750);
                expect.that(c.buy(0, 1)).is(false);
                expect.that(c.buy(2, 1)).is(true);
                expect.that(c.power).is(63);
            });
        });
    }
}
