// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Places the dock's slots. Slot numbers: 0 to apps-1 are apps, then the line, the Trash and the launcher.
// On screen the launcher comes first, so places are slots turned by one. All values are in dock coordinates.
// g: { apps, icon, line, gap, peak, tight, spill, launcher, trash }
//   peak   scale of the icon under the pointer
//   tight  how far the gaps may close to make room for the wave
//   spill  how far the row may grow into the padding at either end
//   launcher, trash  false leaves the icon out: its place stays in the lists, with no width and no gap
function places(g) {
    const w = Array(g.apps + 1).fill(g.icon);
    w.push(g.trash === false ? 0 : g.line, g.trash === false ? 0 : g.icon);
    if (g.launcher === false) {
        w[0] = 0;
    }
    return w;
}
// Centres of icons of these widths. An empty place sits on the edge of its neighbour.
function line(widths, gap, x) {
    let next = 0;
    const c = widths.map(w => {
        if (w > 0) {
            x += next + w;
            next = gap;
        }
        return x - w / 2;
    });
    return { c: c, end: x };
}
function bySlot(list) {
    return list.slice(1).concat(list[0]);
}
function byPlace(list) {
    return [list[list.length - 1]].concat(list.slice(0, -1));
}

function rest(g) {
    const row = line(places(g), g.gap, 0);
    return { c: bySlot(row.c), s: row.c.map(() => 1), width: Math.max(g.icon, row.end) };
}

// The row keeps its width, so the glass never has to be laid out again: the wave takes its room from the gaps.
function layout(g, home, at, strength) {
    const w = places(g);
    const from = byPlace(home.c);
    const reach = 2.7 * (g.icon + g.gap);
    const more = w.map((width, i) => {
        const d = Math.abs(from[i] - at) / reach;
        return w[i] <= g.line || d >= 1 ? 0 : (g.peak - 1) * 0.5 * (1 + Math.cos(Math.PI * d));
    });
    const need = more.reduce((sum, m, i) => sum + m * w[i], 0);
    const room = Math.max(1, (w.filter(Boolean).length - 1) * (g.gap - g.tight) + 2 * g.spill);
    const k = need > 0 ? Math.min(strength, room / need) : 0;
    const used = need * k / room;
    const gap = g.gap - used * (g.gap - g.tight);
    const s = more.map(m => 1 + m * k);
    return { c: bySlot(line(s.map((scale, i) => w[i] * scale), gap, -used * g.spill).c), s: bySlot(s) };
}

// The point of the resting row that the wave has moved under the pointer. Centring the wave there keeps
// the biggest icon exactly under the pointer all along the dock, ends included.
function source(g, home, pointer, strength) {
    const from = byPlace(home.c);
    let lo = 0;
    let hi = home.width;
    for (let n = 0; n < 14; ++n) {
        const mid = (lo + hi) / 2;
        const c = byPlace(layout(g, home, mid, strength).c);
        const last = c.length - 1;
        let i = 0;
        while (i < last - 1 && from[i + 1] < mid) {
            ++i;
        }
        const t = (mid - from[i]) / (from[i + 1] - from[i]);
        if (c[i] + t * (c[i + 1] - c[i]) < pointer) {
            lo = mid;
        } else {
            hi = mid;
        }
    }
    return (lo + hi) / 2;
}

function nearest(g, home, at) {
    const off = bySlot(places(g)).map((w, i) => w > 0 ? Math.abs(home.c[i] - at) - w / 2 : Infinity);
    return off.indexOf(Math.min(...off));
}
