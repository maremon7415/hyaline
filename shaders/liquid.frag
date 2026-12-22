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

float box(vec2 p, float r) {
    vec2 q = abs(p - size * 0.5) - (size * 0.5 - PAD) + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float r = min(radius, min(size.x, size.y) * 0.5 - PAD);

    // ring wave: height and slope along the direction away from the touch
    vec2 away = p - touch;
    float d = max(length(away), 0.001);
    float reach = length(size) * 1.05;
    float x = (d - wave * reach) / 9.0;
    float fade = (1.0 - wave) * (1.0 - wave) * step(0.0001, wave);
    float env = exp(-x * x * 0.55) * fade;
    float height = cos(x * 2.4) * env;
    vec2 slope = away / d * (-sin(x * 2.4) * 2.4 - x * 1.1 * cos(x * 2.4)) * env;

    float sd = box(p, r) + height * 1.3;
    float shape = clamp(0.5 - sd, 0.0, 1.0);
    vec2 e = vec2(0.75, 0.0);
    vec2 grad = vec2(box(p + e.xy, r) - box(p - e.xy, r), box(p + e.yx, r) - box(p - e.yx, r)) / 1.5;

    // curved only near the edge, flat in the middle
    float rim = exp(sd / 3.2);
    float bowl = exp(sd / 11.0);
    vec2 n = grad * rim + slope * 0.42;
    vec3 normal = normalize(vec3(n, 0.75));
    float spec = pow(max(dot(normal, normalize(vec3(-0.35, -0.85, 0.62))), 0.0), 14.0);
    float base = pow(normalize(vec3(-0.35, -0.85, 0.62)).z, 14.0);
    spec = max(spec - base, 0.0);
    float gather = bowl * smoothstep(0.35, 1.0, qt_TexCoord0.y) * 0.26;
    float light = (spec * 0.62 + gather + height * 0.10) * strength;

    float a = clamp(tint.a + max(light, 0.0) * (1.0 - tint.a), 0.0, 1.0);
    vec3 rgb = tint.rgb + vec3(max(light, 0.0)) * (1.0 - tint.rgb * 0.35); // tint arrives premultiplied
    rgb *= 1.0 + min(light, 0.0);
    fragColor = vec4(min(rgb, vec3(a)), a) * shape * qt_Opacity;
}
