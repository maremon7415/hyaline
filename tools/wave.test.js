// SPDX-License-Identifier: GPL-3.0-or-later
// node tools/wave.test.js: the dock's wave keeps its order, stays inside the glass and follows the pointer.
const assert = require("assert");
const file = require("path").join(__dirname, "../data/plasma/plasmoids/org.hyaline.dock/contents/ui/wave.js");
const code = require("fs").readFileSync(file, "utf8").replace(".pragma library", "");
const W = new Function(code + ";return { rest, layout, source, nearest, byPlace };")();
const cases = [0, 1, 3, 6, 15, 26].flatMap(apps => [1, 1.6, 2].flatMap(peak => [true, false].flatMap(launcher => [true, false].flatMap(stack => [true, false].map(trash => ({ apps, peak, launcher, stack, trash }))))));
for (const { apps, peak, launcher, stack, trash } of cases) {
    const g = { apps, icon: 56, line: 1, gap: 12, peak, tight: 0, spill: 6, launcher, stack, trash };
    const there = [launcher, ...Array(apps).fill(true), stack || trash, stack, trash]; // by place
    if (!there.includes(true)) {
        assert(W.rest(g).width > 0 && W.layout(g, W.rest(g), 0, 1).c.every(Number.isFinite), "an empty dock is still a dock");
        continue;
    }
    const home = W.rest(g);
    let last = 0;
    for (let p = 0; p <= home.width; ++p) {
        const at = W.source(g, home, p, 1);
        const wave = W.layout(g, home, at, 1);
        const c = W.byPlace(wave.c);
        const s = W.byPlace(wave.s);
        const slot = W.nearest(g, home, at);
        const place = (slot + 1) % c.length;
        assert(place >= last && there[place], "hover order");
        last = place;
        const half = slot === apps ? 0.5 : 28 * wave.s[slot];
        assert(Math.abs(wave.c[slot] - p) <= half + 14, "the hovered icon is under the pointer");
        const seen = c.map((x, i) => ({ x, half: i === apps + 1 ? 0.5 : 28 * s[i] })).filter((_, i) => there[i]);
        assert(seen[0].x - seen[0].half >= -6.01 && seen.at(-1).x + seen.at(-1).half <= home.width + 6.01, "inside the glass");
        seen.forEach((icon, i) => assert(i === 0 || icon.x > seen[i - 1].x, "icon order"));
    }
    assert.strictEqual(last, there.lastIndexOf(true), "the last icon is reachable");
}
console.log("ok: wave");
