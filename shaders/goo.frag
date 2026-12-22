#version 440
// SPDX-License-Identifier: GPL-3.0-or-later
// Two capsules joined by surface tension: `lead` runs ahead, `trail` catches up.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lead;  // centre x, px
    float trail;
    float half_; // half width, px
    vec2 size;
    vec4 tint;
};

float capsule(vec2 p, float cx, vec2 h) {
    vec2 q = abs(p - vec2(cx, size.y * 0.5)) - h + h.y;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - h.y;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float gap = abs(lead - trail);
    float thin = clamp(gap / (half_ * 2.0), 0.0, 1.0);
    // volume is kept: the further they are apart, the smaller each bead
    vec2 h = vec2(half_ * (1.0 - 0.38 * thin), (size.y * 0.5 - 1.0) * (1.0 - 0.22 * thin));
    float a = capsule(p, lead, h);
    float b = capsule(p, trail, h * (1.0 - 0.25 * thin));
    float k = 26.0;
    float m = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    float sd = mix(b, a, m) - k * m * (1.0 - m) * thin;

    float shape = clamp(0.5 - sd, 0.0, 1.0);
    float rim = exp(sd / 2.4);
    float v = qt_TexCoord0.y;
    float light = rim * mix(0.55, 0.16, v) + exp(sd / 8.0) * smoothstep(0.5, 1.0, v) * 0.16;
    float al = clamp(tint.a + light * (1.0 - tint.a), 0.0, 1.0);
    vec3 rgb = min(tint.rgb + vec3(light), vec3(al)); // tint arrives premultiplied
    fragColor = vec4(rgb, al) * shape * qt_Opacity;
}
