#version 440
// The wallpaper's light, computed in float and dithered once. `source` is the
// flat layers (base, image, dim, tint) rendered to a 16-bit float texture;
// over it go three pools of light, source-over, then a darkening vignette.
// Last, up to about ±1 level of triangular noise per channel before the
// 8-bit write, so the slow dark gradients come out smooth instead of banded.
// The noise is fixed in screen space, so drifting pools don't shimmer.
// Rebuild after editing: qsb --qt6 -o wallpaper.frag.qsb wallpaper.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 p0; vec4 p1; vec4 p2;   // centre x, y, radius (item px), strength
    vec4 c0; vec4 c1; vec4 c2;
    float vignette;
};
layout(binding = 1) uniform sampler2D source;

// Interleaved gradient noise: cheap, even, and free of visible structure.
float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// The pool's falloff: alpha 0.42 at the centre, 0.20 at 35%, 0.06 at 70%,
// nothing at the edge (linear between, as the old gradient stops were).
float falloff(float t) {
    if (t >= 1.0) return 0.0;
    if (t < 0.35) return mix(0.42, 0.20, t / 0.35);
    if (t < 0.70) return mix(0.20, 0.06, (t - 0.35) / 0.35);
    return mix(0.06, 0.0, (t - 0.70) / 0.30);
}

vec3 pool(vec3 under, vec2 px, vec4 p, vec4 c) {
    float a = falloff(distance(px, p.xy) / p.z) * p.w * c.a;
    return mix(under, c.rgb, a);
}

void main() {
    vec4 s = texture(source, qt_TexCoord0);
    vec2 px = qt_TexCoord0 * size;
    vec3 col = s.rgb;   // opaque: the base gradient covers everything
    col = pool(col, px, p0, c0);
    col = pool(col, px, p1, c1);
    col = pool(col, px, p2, c2);

    float t = distance(px, size * 0.5) / (length(size) * 0.5);
    col *= 1.0 - vignette * clamp((t - 0.55) / 0.45, 0.0, 1.0);

    vec2 f = gl_FragCoord.xy;
    col += (ign(f) + ign(f + vec2(47.0, 113.0)) - 1.0) / 255.0;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
