#version 440
// SPDX-License-Identifier: GPL-3.0-or-later
// A drop letting go of a capsule: the two bodies, and the neck that stretches, thins and snaps between them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float corner;    // corner radius of the drop, px
    float waist;     // half width of the neck at its thinnest, px; below zero it has snapped
    float tension;   // reach of the surface tension, px
    vec2 size;
    float pillShare; // how much of the capsule is drawn here
    float dropShare;
    vec4 pill;       // centre and half size, px
    vec4 drop;
    vec4 pillTint;
    vec4 dropTint;
};

float box(vec2 p, vec4 b, float r) {
    r = min(r, min(b.z, b.w));
    vec2 q = abs(p - b.xy) - b.zw + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float join(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float surface(vec2 p) {
    // it hangs from the lower side only: a drop inside the capsule must not lift the top edge
    float k = max(min(tension, drop.w) * smoothstep(pill.y, pill.y + pill.w, p.y), 0.01);
    float d = box(p, pill, 100.0);
    float reach = drop.y - pill.y;
    if (reach > 1.0) {
        float t = clamp((p.y - pill.y) / reach, 0.0, 1.0);
        float away = abs(2.0 * t - 1.0);
        float width = min(waist + 13.0 * away * away * away, drop.w * 0.8);
        float neck = max((abs(p.x - drop.x) - width) * 0.9, max(pill.y - p.y, p.y - drop.y));
        d = join(d, neck, k);
    }
    return join(d, max(box(p, drop, corner), pill.y - p.y), k); // it never shows above the capsule's middle
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float sd = surface(p);
    float shape = clamp(0.5 - sd, 0.0, 1.0);
    if (shape <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    vec2 e = vec2(0.75, 0.0);
    vec2 grad = vec2(surface(p + e.xy) - surface(p - e.xy), surface(p + e.yx) - surface(p - e.yx)) / 1.5;

    // lit like liquid.frag: flat in the middle, curved at the edge
    vec3 lamp = normalize(vec3(-0.35, -0.85, 0.62));
    vec3 normal = normalize(vec3(grad * exp(sd / 3.2), 0.75));
    float spec = max(pow(max(dot(normal, lamp), 0.0), 14.0) - pow(lamp.z, 14.0), 0.0);
    float below = smoothstep(pill.y + pill.w - 3.0, pill.y + pill.w + 12.0, p.y);
    float depth = mix((p.y - pill.y) / pill.w, (p.y - drop.y) / max(drop.w, 1.0), below) * 0.5 + 0.5; // 0 top, 1 bottom
    float gather = exp(sd / 11.0) * smoothstep(0.35, 1.0, depth) * 0.26;
    float light = spec * 0.62 + gather + exp(sd / 1.4) * 0.22 * below;

    vec4 tint = mix(pillTint, dropTint, below); // premultiplied
    float a = clamp(tint.a + light * (1.0 - tint.a), 0.0, 1.0);
    vec3 rgb = min(tint.rgb + vec3(light) * (1.0 - tint.rgb * 0.35), vec3(a));
    fragColor = vec4(rgb, a) * shape * mix(pillShare, dropShare, below) * qt_Opacity;
}
