#version 440
// SPDX-License-Identifier: GPL-3.0-or-later
// A bead of water: rounded body, crescent highlight, light gathered at the bottom,
// and one ring wave travelling out from the last touch.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float wave;     // 0..1 progress of the ring, 1 = still
    float strength; // how pronounced the lighting is
    vec2 size;
    vec2 touch;
    vec4 tint;
};

const float PAD = 2.0;

const vec3 SUN = normalize(vec3(-0.35, -0.85, 0.62));

float shine(float x) { // x to the 14th, without the logarithm that pow() needs
    float x2 = x * x;
    float x4 = x2 * x2;
    return x4 * x4 * x4 * x2;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float r = min(radius, min(size.x, size.y) * 0.5 - PAD);

    // ring wave: height and slope along the direction away from the touch. Still water, which is nearly always, skips it.
    float height = 0.0;
    vec2 slope = vec2(0.0);
    if (wave < 1.0) {
        vec2 away = p - touch;
        float d = max(length(away), 0.001);
        float x = (d - wave * length(size) * 1.05) / 9.0;
        float env = exp(-x * x * 0.55) * (1.0 - wave) * (1.0 - wave) * step(0.0001, wave);
        float crest = cos(x * 2.4);
        height = crest * env;
        slope = away / d * (-sin(x * 2.4) * 2.4 - x * 1.1 * crest) * env;
    }

    // distance to the edge of the rounded box, and the direction in which it grows
    vec2 c = p - size * 0.5;
    vec2 q = abs(c) - (size * 0.5 - PAD) + r;
    vec2 corner = max(q, 0.0);
    float bend = length(corner);
    float sd = bend + min(max(q.x, q.y), 0.0) - r + height * 1.3;
    float shape = clamp(0.5 - sd, 0.0, 1.0);
    vec2 grad = sign(c) * (bend > 0.0 ? corner / bend : q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));

    // curved only near the edge, flat in the middle
    vec2 n = grad * exp(sd / 3.2) + slope * 0.42;
    vec3 normal = normalize(vec3(n, 0.75));
    float spec = max(shine(max(dot(normal, SUN), 0.0)) - shine(SUN.z), 0.0);
    float gather = exp(sd / 11.0) * smoothstep(0.35, 1.0, qt_TexCoord0.y) * 0.26;
    float light = (spec * 0.62 + gather + height * 0.10) * strength;

    float a = clamp(tint.a + max(light, 0.0) * (1.0 - tint.a), 0.0, 1.0);
    vec3 rgb = tint.rgb + vec3(max(light, 0.0)) * (1.0 - tint.rgb * 0.35); // tint arrives premultiplied
    rgb *= 1.0 + min(light, 0.0);
    fragColor = vec4(min(rgb, vec3(a)), a) * shape * qt_Opacity;
}
