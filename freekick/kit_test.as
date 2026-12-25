// Every way to dress must give a whole body, and two teams that look apart.
import { Tests } from "rive/test";
import { buildBody } from "./body";
import { Cast } from "./cast";
import { Hair } from "./hair";
import { Look, Sleeve, Socks, Wrap, kKits } from "./kit";
import { Mesh } from "./mesh";
import { kShotDistance } from "./physics";

// How many vertices wear a slot of the palette on one side: 0 left, 1 right.
@editTime
function count(m: Mesh, slot: i32, side: i32): i32 {
    let n = 0;
    for (let i: u32 = 0; i < m.vertexCount; i++) {
        if (<i32>(m.verts[<i32>i * 8 + 7] & 255) == slot && (m.position(i).x > 0) == (side == 0)) {
            n++;
        }
    }
    return n;
}

@editTime
export class KitTests extends Tests {
    override run(): void {
        group("kits", () => {
            test("sleeves, tape and socks go where they were asked for", (expect) => {
                for (let i = 0; i < 36; i++) {
                    let look = new Look(<Sleeve>(i % 3), <Wrap>(i / 3 % 4), <Socks>(i / 12));
                    let m = new Mesh();
                    buildBody(m, Hair.crop, false, look);
                    for (let side = 0; side < 2; side++) {
                        let taped = look.wrap == Wrap.both || look.wrap == (side == 0 ? Wrap.left : Wrap.right);
                        expect.that(count(m, 17, side) > 0 == (taped) ? 1 : 0).greaterThan(0);
                        expect.that(count(m, 16, side) > 0 == (look.sleeve == Sleeve.inner) ? 1 : 0).greaterThan(0);
                    }
                    let top: f32 = 0;
                    let ok = true;
                    for (let v: u32 = 0; v < m.vertexCount; v++) {
                        let p = m.position(v);
                        ok = ok && p.y > -0.05 && p.y < 2.1 && Mathf.abs(p.x) < 0.5;
                        if (<i32>(m.verts[<i32>v * 8 + 7] & 255) == 18) {
                            top = Mathf.max(top, p.y);
                        }
                    }
                    expect.that(ok ? 1 : 0).greaterThan(0);
                    expect.that(top > (look.socks == Socks.full ? <f32>0.42 : look.socks == Socks.medium ? <f32>0.27 : 0.15) ? 1 : 0).greaterThan(0);
                    expect.that(top < (look.socks == Socks.full ? <f32>0.46 : look.socks == Socks.medium ? <f32>0.31 : 0.18) ? 1 : 0).greaterThan(0);
                }
            });
            test("the other team never wears the same red", (expect) => {
                let cast = new Cast(-2.6, kShotDistance);
                for (let i = 0; i < kKits.length; i++) {
                    cast.wear(i);
                    let a = cast.me.palette[1];
                    let b = cast.wall[0].palette[1];
                    let far = 0;
                    for (let s = 0; s < 24; s += 8) {
                        far += abs(<i32>(a >> s & 255) - <i32>(b >> s & 255));
                    }
                    expect.that(far > 150 ? 1 : 0).greaterThan(0);
                }
            });
        });
    }
}
