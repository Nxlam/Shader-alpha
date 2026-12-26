uniform sampler2D noisetex;
uniform mat4 gbufferModelView, gbufferModelViewInverse, gbufferProjection, gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView, gbufferPreviousProjection;
uniform mat4 shadowModelView, shadowProjection, shadowModelViewInverse;
uniform vec3 sunPosition, shadowLightPosition, upPosition, cameraPosition, previousCameraPosition, fogColor;
uniform float viewWidth, viewHeight, frameTimeCounter, rainStrength, wetness, near, far, nightVision, blindness;
uniform int frameCounter, isEyeInWater, heldBlockLightValue, heldBlockLightValue2;
uniform ivec2 eyeBrightnessSmooth;

#if defined DIM_NETHER || defined DIM_END
#define NO_SUN
#endif
#ifndef MC_HAND_DEPTH
#define MC_HAND_DEPTH 0.125
#endif

#define MAT_SOLID 1
#define MAT_FOLIAGE 2
#define MAT_HAND 3
#define MAT_LIT 4
#define MAT_WATER 5
#define MAT_GLASS 6

const float PI = 3.14159265;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 toLinear(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

vec2 octEncode(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 s = vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * s;
    return e * 0.5 + 0.5;
}
vec3 octDecode(vec2 e) {
    e = e * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.x += n.x >= 0.0 ? -t : t;
    n.y += n.y >= 0.0 ? -t : t;
    return normalize(n);
}

vec2 taaJitter() {
#ifdef TAA
    const vec2 h[8] = vec2[8](
        vec2(0.0, -0.1667), vec2(-0.25, 0.1667), vec2(0.25, -0.3889), vec2(-0.375, -0.0556),
        vec2(0.125, 0.2778), vec2(-0.125, -0.2778), vec2(0.375, 0.0556), vec2(-0.4375, 0.3889));
    return h[frameCounter % 8] * 2.0 / vec2(viewWidth, viewHeight);
#else
    return vec2(0.0);
#endif
}

vec3 screenToView(vec2 uv, float depth) {
    vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
    ndc.xy -= taaJitter();
    vec4 v = gbufferProjectionInverse * vec4(ndc, 1.0);
    return v.xyz / v.w;
}
vec3 viewToScreen(vec3 v) {
    vec4 c = gbufferProjection * vec4(v, 1.0);
    vec3 n = c.xyz / c.w;
    n.xy += taaJitter();
    return n * 0.5 + 0.5;
}

float dither(vec2 p) {
    float n = fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
#ifdef TAA
    n = fract(n + float(frameCounter % 32) * 0.61803399);
#endif
    return n;
}

float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return textureLod(noisetex, (i + f + 0.5) / 256.0, 0.0).r;
}

float waveHeight(vec2 p) {
    float t = frameTimeCounter;
    return vnoise(p * 0.45 + t * vec2(0.45, 0.28)) * 0.50
         + vnoise(p * 1.10 - t * vec2(0.30, 0.70)) * 0.22
         + vnoise(p * 2.60 + t * vec2(-0.90, 0.45)) * 0.08;
}
vec3 waveNormal(vec2 p) {
    float e = 0.08;
    float h = waveHeight(p);
    float k = 0.22 * WATER_WAVES;
    float dx = (waveHeight(p + vec2(e, 0.0)) - h) / e;
    float dz = (waveHeight(p + vec2(0.0, e)) - h) / e;
    return normalize(vec3(-dx * k, 1.0, -dz * k));
}

vec3 plantWave(int id, vec3 wp, float top, float sky) {
#ifdef WAVING_PLANTS
    float w = 0.0;
    if (id == 10002) w = top * 0.6;
    else if (id == 10006) w = 0.6 + top * 0.4;
    else if (id == 10003) w = 0.3;
    if (w > 0.0) {
        float t = frameTimeCounter;
        vec3 o = vec3(sin(t * 1.7 + wp.x * 0.8 + wp.z * 0.5), 0.0, cos(t * 1.3 + wp.z * 0.9 + wp.x * 0.4));
        return o * 0.055 * w * (1.0 + rainStrength * 1.5) * sky;
    }
#endif
    return vec3(0.0);
}

vec3 distortShadow(vec3 p) {
    float f = length(p.xy) * 0.9 + 0.1;
    return vec3(p.xy / f, p.z * 0.5);
}
