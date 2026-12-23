// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Places the dock's slots. Slot numbers: 0 to apps-1 are apps, then the line, the stack of downloads, the Trash and the launcher.
// On screen the launcher comes first, so places are slots turned by one. All values are in dock coordinates.
// g: { apps, icon, line, gap, peak, tight, spill, launcher, stack, trash }
//   peak   scale of the icon under the pointer
//   tight  how far the gaps may close to make room for the wave
//   spill  how far the row may grow into the padding at either end
//   launcher, stack, trash  false leaves the icon out: its place stays in the lists, with no width and no gap
//
// The pointer asks for a new wave on every frame, and finding its centre takes 14 tries. So the maths runs over these two
// lists, one entry per place, instead of making new ones: only the answer that QML keeps is a new object.
const widths = [];
const lifts = [];

function measure(g) {
    const n = g.apps + 4;
    for (let i = 0; i < n; ++i) {
        widths[i] = g.icon;
    }
    if (g.launcher === false) {
        widths[0] = 0;
    }
    widths[n - 3] = g.stack === false && g.trash === false ? 0 : g.line;
    if (g.stack === false) {
        widths[n - 2] = 0;
    }
    if (g.trash === false) {
        widths[n - 1] = 0;
    }
    return n;
}
function slotOf(place, n) {
    return place === 0 ? n - 1 : place - 1;
}
function byPlace(list) {
    return [list[list.length - 1]].concat(list.slice(0, -1));
}

// Centres of icons of these widths, by slot. An empty place sits on the edge of its neighbour.
function rest(g) {
    const n = measure(g);
    const c = Array(n);
    let x = 0;
    let next = 0;
    for (let i = 0; i < n; ++i) {
        if (widths[i] > 0) {
            x += next + widths[i];
            next = g.gap;
        }
        c[slotOf(i, n)] = x - widths[i] / 2;
    }
    return { c: c, s: Array(n).fill(1), width: Math.max(g.icon, x) };
}

// The row keeps its width, so the glass never has to be laid out again: the wave takes its room from the gaps.
// Fills `lifts` with how much bigger each place gets, and returns how much of that room is used.
function raise(g, home, at, strength, n) {
    const reach = 2.7 * (g.icon + g.gap);
    let need = 0;
    let seen = 0;
    for (let i = 0; i < n; ++i) {
        const w = widths[i];
        const d = Math.abs(home.c[slotOf(i, n)] - at) / reach;
        lifts[i] = w <= g.line || d >= 1 ? 0 : (g.peak - 1) * 0.5 * (1 + Math.cos(Math.PI * d));
        need += lifts[i] * w;
        seen += w > 0 ? 1 : 0;
    }
    const room = Math.max(1, (seen - 1) * (g.gap - g.tight) + 2 * g.spill);
    const k = need > 0 ? Math.min(strength, room / need) : 0;
    for (let i = 0; i < n; ++i) {
        lifts[i] *= k;
    }
    return need * k / room;
}

function layout(g, home, at, strength) {
    const n = measure(g);
    const used = raise(g, home, at, strength, n);
    const gap = g.gap - used * (g.gap - g.tight);
    const c = Array(n);
    const s = Array(n);
    let x = -used * g.spill;
    let next = 0;
    for (let i = 0; i < n; ++i) {
        const slot = slotOf(i, n);
        const w = widths[i] * (1 + lifts[i]);
        if (w > 0) {
            x += next + w;
            next = gap;
        }
        c[slot] = x - w / 2;
        s[slot] = 1 + lifts[i];
    }
    return { c: c, s: s };
}

// The point of the resting row that the wave has moved under the pointer. Centring the wave there keeps
// the biggest icon exactly under the pointer all along the dock, ends included.
function source(g, home, pointer, strength) {
    const n = measure(g);
    let lo = 0;
    let hi = home.width;
    for (let step = 0; step < 14; ++step) {
        const mid = (lo + hi) / 2;
        const used = raise(g, home, mid, strength, n);
        const gap = g.gap - used * (g.gap - g.tight);
        // Walk the row only as far as the two places around `mid`.
        let x = -used * g.spill;
        let next = 0;
        let before = 0; // where the last place rests, and where the wave puts it
        let moved = 0;
        for (let i = 0; i < n; ++i) {
            const w = widths[i] * (1 + lifts[i]);
            if (w > 0) {
                x += next + w;
                next = gap;
            }
            const from = home.c[slotOf(i, n)];
            const c = x - w / 2;
            if (i > 0 && (from >= mid || i === n - 1)) {
                moved += (mid - before) / (from - before) * (c - moved);
                break;
            }
            before = from;
            moved = c;
        }
        if (moved < pointer) {
            lo = mid;
        } else {
            hi = mid;
        }
    }
    return (lo + hi) / 2;
}

function nearest(g, home, at) {
    const n = measure(g);
    let best = 0;
    let least = Infinity;
    for (let slot = 0; slot < n; ++slot) {
        const w = widths[(slot + 1) % n];
        const off = w > 0 ? Math.abs(home.c[slot] - at) - w / 2 : Infinity;
        if (off < least) {
            least = off;
            best = slot;
        }
    }
    return best;
}
