#version 440
// SPDX-License-Identifier: GPL-3.0-or-later
// A glass sphere partly filled with liquid.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float level; // 0..1
    float phase; // radians
    float slosh; // 0 = flat surface
    float px;    // item size in pixels
    vec4 tint;
};

const float R = 0.91; // inside of the glass wall

void main() {
    vec2 p = qt_TexCoord0 * 2.0 - 1.0;
    float d = length(p);
    float aa = 2.5 / px;
    float ball = 1.0 - smoothstep(1.0 - aa, 1.0, d);
    float inner = 1.0 - smoothstep(R - aa, R, d);
    float z = sqrt(max(0.0, 1.0 - d * d)); // sphere normal, towards the viewer

    // Seen from slightly above, the surface is a flat ellipse between a far and a near edge.
    float y = R - 2.0 * R * mix(0.05, 1.0, level); // the last drop stays visible
    float bow = 0.17 * sqrt(max(0.0, R * R - y * y - p.x * p.x));
    // Whole multiples of phase, so it can wrap at a full turn without a jump.
    float near = y + bow + slosh * (0.085 * sin(p.x * 3.4 + phase) + 0.030 * sin(p.x * 7.0 - phase * 2.0));
    float far = y - bow + slosh * 0.060 * sin(p.x * 3.0 - phase + 1.9);
    float has = step(0.004, level) * inner;
    float body = smoothstep(near - aa, near + aa, p.y) * has;
    float surface = smoothstep(far - aa, far + aa, p.y) * has;

    // Smoked glass, so white text reads on any wallpaper.
    vec4 c = vec4(0.030, 0.036, 0.055, 1.0) * mix(0.34, 0.62, smoothstep(0.55, 1.0, d));

    vec3 top = mix(tint.rgb * 0.62, tint.rgb * 0.95 + 0.16, smoothstep(far, near + 0.02, p.y));
    c = mix(c, vec4(top, 1.0) * 0.92, surface);

    float depth = clamp((p.y - near) / 1.5, 0.0, 1.0);
    vec3 liquid = tint.rgb * mix(0.98, 0.52, depth) * mix(1.0, 0.66, smoothstep(0.45, R, d));
    vec2 k = (p - vec2(0.16, 0.66)) / vec2(0.62, 0.30);
    liquid += (tint.rgb * 0.60 + 0.06) * exp(-dot(k, k) * 1.7); // light focused through the drop
    c = mix(c, vec4(liquid, 1.0) * 0.97, body);
    // Meniscus: brightest at the wall, faint in the middle where the caption sits.
    float across = p.x * p.x / max(0.0001, R * R - y * y);
    c.rgb += mix(0.06, 0.50, smoothstep(0.12, 0.9, across)) * step(across, 1.0) * exp(-abs(p.y - near) / (aa * 1.1)) * surface;

    // Glass: a bright edge lit from the top left, its echo at the bottom right, one soft window.
    float edge = pow(1.0 - z, 1.5);
    float lit = dot(p / max(d, 0.001), vec2(-0.50, -0.866));
    float shine = edge * (0.10 + 0.95 * smoothstep(0.0, 1.0, lit) + 0.50 * smoothstep(0.35, 1.0, -lit));
    vec2 w = mat2(0.88, 0.47, -0.47, 0.88) * (p - vec2(-0.36, -0.58));
    w /= vec2(0.36, 0.145);
    shine += 0.62 * (1.0 - smoothstep(0.60, 1.0, length(w))) * (0.65 - 0.35 * w.y);
    c += vec4(shine) * (1.0 - c * 0.35);

    c.a = clamp(c.a, 0.0, 1.0);
    c.rgb = clamp(c.rgb, vec3(0.0), vec3(c.a));
    fragColor = c * ball * qt_Opacity;
}
