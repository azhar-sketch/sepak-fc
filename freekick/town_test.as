// The places of a career stand up, and leave him room.
import { Tests } from "rive/test";
import { Block } from "./grounds";
import { Mesh } from "./mesh";
import { Place } from "./sets";
import { bootShop, buildYard, cityStreet, cupRoom, mamak, showroom, yardPeople } from "./town";

// How much stands where he does, between his ankles and his head.
function inTheWay(m: Mesh): i32 {
    let n = 0;
    for (let i: u32 = 0; i < m.vertexCount; i++) {
        let p = m.position(i);
        if (p.y > 0.2 && p.y < 1.9 && p.x * p.x + p.z * p.z < 0.16) {
            n++;
        }
    }
    return n;
}

export class TownTests extends Tests {
    override run(): void {
        group("the town", () => {
            test("every shop has a floor, walls and room for him", (expect) => {
                let all: Array<Place> = [mamak(), bootShop(), showroom(), cupRoom(1)];
                for (let i = 0; i < all.length; i++) {
                    expect.that(all[i].mesh.index.length).greaterThan(300);
                    expect.that(inTheWay(all[i].mesh)).is(0);
                }
            });
            test("the street has people on it and nobody on his feet", (expect) => {
                let p = cityStreet();
                expect.that(p.people.length).greaterThan(0);
                expect.that(p.blocks.length).greaterThan(1);
                expect.that(inTheWay(p.mesh)).is(0);
            });
            test("the training ground has two goals and a clear pitch", (expect) => {
                let m = new Mesh();
                let c = buildYard(m, 0);
                expect.that(<i32>c.goals).greaterThan(0);
                expect.that(<i32>c.play).greaterThan(<i32>c.goals);
                expect.that(m.index.length).greaterThan(<i32>c.play);
                let on = 0;
                for (let i: u32 = 0; i < m.vertexCount; i++) {
                    let p = m.position(i);
                    on += p.y > 0.05 && Mathf.abs(p.x) < 23 && p.z > 0.5 && p.z < 71.5 ? 1 : 0;
                }
                expect.that(on).is(0);
            });
            test("only a few look over its fence", (expect) => {
                let blocks: Array<Block> = [];
                yardPeople(blocks);
                expect.that(blocks.length).is(1);
                expect.that(blocks[0].count).lessThan(30);
            });
        });
    }
}
