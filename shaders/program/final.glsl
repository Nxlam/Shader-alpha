#include "/lib/settings.glsl"
#include "/lib/common.glsl"

#ifdef VSH
out vec2 uv;
void main() {
    uv = gl_MultiTexCoord0.xy;
    gl_Position = ftransform();
}
#endif

#ifdef FSH
const bool colortex0MipmapEnabled = true;
uniform sampler2D colortex0;
in vec2 uv;
layout(location = 0) out vec4 outColor;

vec3 aces(vec3 x) {
    x *= 0.6;
    return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

vec3 agx(vec3 v) {
    const mat3 inM = mat3(
        0.842479062, 0.042328242, 0.042375655,
        0.078433600, 0.878468636, 0.078433600,
        0.079223745, 0.079166127, 0.879142974);
    const mat3 outM = mat3(
        1.196879005, -0.052896852, -0.052971636,
        -0.098020881, 1.151903126, -0.098043450,
        -0.099029744, -0.098961177, 1.151073673);
    const float lo = -12.47393, hi = 4.026069;
    v = inM * v;
    v = (clamp(log2(max(v, vec3(1e-10))), lo, hi) - lo) / (hi - lo);
    vec3 x2 = v * v, x4 = x2 * x2;
    v = 15.5 * x4 * x2 - 40.14 * x4 * v + 31.96 * x4 - 6.868 * x2 * v + 0.4298 * x2 + 0.1191 * v - 0.00232;
    v = pow(max(v, vec3(0.0)), vec3(1.22));
    v = mix(vec3(luma(v)), v, 1.2);
    return clamp(outM * v, 0.0, 1.0);
}

void main() {
    vec2 size = vec2(viewWidth, viewHeight);
    vec2 p = uv;
    if (isEyeInWater == 1)
        p += vec2(sin(uv.y * 24.0 + frameTimeCounter * 2.0), cos(uv.x * 20.0 + frameTimeCounter * 1.7)) * 0.0016;
    vec3 col = textureLod(colortex0, p, 0.0).rgb;

    vec2 t = 1.0 / size;
    vec3 n = textureLod(colortex0, p + vec2(0.0, t.y), 0.0).rgb;
    vec3 s = textureLod(colortex0, p - vec2(0.0, t.y), 0.0).rgb;
    vec3 e = textureLod(colortex0, p + vec2(t.x, 0.0), 0.0).rgb;
    vec3 w = textureLod(colortex0, p - vec2(t.x, 0.0), 0.0).rgb;
    vec3 mn = min(col, min(min(n, s), min(e, w)));
    vec3 mx = max(col, max(max(n, s), max(e, w)));
    col = clamp(col + (col * 4.0 - n - s - e - w) * SHARPEN * 0.25, mn, mx);

    vec3 bloom = vec3(0.0);
    for (int lod = 2; lod <= 7; lod++) {
        vec2 o = exp2(float(lod)) * t;
        vec3 sum = vec3(0.0);
        for (int x = -1; x <= 1; x++)
            for (int y = -1; y <= 1; y++) {
                float wt = (2.0 - abs(float(x))) * (2.0 - abs(float(y)));
                sum += textureLod(colortex0, p + vec2(x, y) * o, float(lod)).rgb * wt;
            }
        bloom += sum / 16.0;
    }
    bloom /= 6.0;
    col = mix(col, bloom, clamp(0.045 * BLOOM, 0.0, 1.0));
    col += max(bloom - 1.0, vec3(0.0)) * 0.035 * BLOOM;

#if defined DIM_NETHER
    float exposure = 1.35;
#elif defined DIM_END
    float exposure = 1.3;
#else
    float eyeSky = clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0);
    float day = smoothstep(-0.12, 0.3, dot(normalize(sunPosition), normalize(upPosition)));
    float exposure = mix(1.7, mix(1.8, 0.85, day), eyeSky);
#endif
    col *= exposure * EXPOSURE;

#if TONEMAP == 1
    col = agx(col);
#else
    col = pow(aces(col), vec3(1.0 / 2.2));
#endif
    col = mix(vec3(luma(col)), col, SATURATION);
    vec2 q = uv - 0.5;
    col *= 1.0 - dot(q, q) * 0.28;
    col += (dither(gl_FragCoord.xy) - 0.5) / 255.0;
    outColor = vec4(col, 1.0);
}
#endif
