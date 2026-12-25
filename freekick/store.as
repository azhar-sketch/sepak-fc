// Where a career is kept between visits: two strings of the view model "Store"
// in game.rml. The page around the game writes `saved` when it opens, and is
// told of every change of `kept`. Without such a page nothing is kept.
import { Context } from "rive/host";
import { PropertyString } from "rive/data";

export class Store {
    private saved: PropertyString? = null;
    private kept: PropertyString? = null;
    private written: bool = false;

    open(context: Context): void {
        let store = context.globalViewModel("Store");
        if (store != null) {
            this.saved = store.getString("saved");
            this.kept = store.getString("kept");
        }
    }

    // What an earlier visit left, until something newer has been written.
    get old(): string {
        let s = this.saved;
        return s != null && !this.written ? s.value : "";
    }

    write(text: string): void {
        this.written = true;
        let k = this.kept;
        if (k != null) {
            k.value = text;
        }
    }
}
