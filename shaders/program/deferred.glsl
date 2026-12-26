#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/sky.glsl"

#ifdef VSH
out vec2 uv;
flat out vec3 sunDir, lightDir, lightCol, ambCol;
void main() {
    uv = gl_MultiTexCoord0.xy;
    lightSetup(sunDir, lightDir, lightCol, ambCol);
    gl_Position = ftransform();
}
#endif

#ifdef FSH
#include "/lib/shadow.glsl"
#include "/lib/lighting.glsl"
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA8;
const int colortex7Format = RGBA16F;
*/
uniform sampler2D colortex0, colortex1, colortex2, colortex3, depthtex0;
in vec2 uv;
flat in vec3 sunDir, lightDir, lightCol, ambCol;

/* RENDERTARGETS: 0,4 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outAlbedo;

float ambientOcclusion(vec3 pos, vec3 n, float dith) {
#ifdef SSAO
    float radius = 0.7;
    float sr = radius * gbufferProjection[1][1] * 0.5 / max(-pos.z, 0.7);
    float occ = 0.0;
    for (int i = 0; i < 10; i++) {
        float r = (float(i) + 0.5) / 10.0;
        float a = float(i) * 2.39996 + dith * 6.2831853;
        vec2 s = uv + vec2(cos(a) * viewHeight / viewWidth, sin(a)) * r * sr;
        vec3 diff = screenToView(s, texture(depthtex0, s).r) - pos;
        float len = length(diff) + 1e-4;
        occ += max(dot(n, diff / len) - 0.12, 0.0) * (1.0 - smoothstep(radius * 0.4, radius * 1.6, len));
    }
    return clamp(1.0 - occ * 0.2, 0.25, 1.0);
#else
    return 1.0;
#endif
}

void main() {
    float depth = texture(depthtex0, uv).r;
    vec3 base = texture(colortex0, uv).rgb;
    vec3 viewPos = screenToView(uv, depth);
    vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    vec3 rd = normalize(mat3(gbufferModelViewInverse) * viewPos);
    float dith = dither(gl_FragCoord.xy);
    vec4 data = texture(colortex1, uv);
    int mat = int(data.b * 255.0 + 0.5);
    float maxDist = length(playerPos);
    vec3 col;
    outAlbedo = vec4(base, 1.0);

    if (depth >= 1.0) {
        col = skyColor(rd, sunDir, 16, true);
        maxDist = 1e6;
    } else if (mat == MAT_LIT) {
        col = base;
    } else {
        if (mat == MAT_HAND) {
            viewPos = screenToView(uv, (depth * 2.0 - 1.0) / MC_HAND_DEPTH * 0.5 + 0.5);
            playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
        }
        vec3 albedo = toLinear(base);
        vec3 N = octDecode(data.rg);
        vec3 light = texture(colortex2, uv).rgb;
        vec3 m = texture(colortex3, uv).rgb;
        vec2 lm = light.xy;
        float held = float(max(heldBlockLightValue, heldBlockLightValue2));
        lm.x = max(lm.x, clamp((held - length(playerPos)) / 15.0, 0.0, 1.0));
        vec3 sh = vec3(1.0);
        if (lm.y > 0.02) sh = getShadow(playerPos, N, dith);
#if defined CLOUDS && !defined NO_SUN
        vec3 wp = playerPos + cameraPosition;
        if (lightDir.y > 0.05 && wp.y < CLOUD_HEIGHT) {
            vec3 q = wp + lightDir * ((CLOUD_HEIGHT + CLOUD_THICK * 0.35 - wp.y) / lightDir.y);
            sh *= 1.0 - 0.75 * min(cloudDensity(q, 3) * 1.4, 1.0);
        }
#endif
        vec3 viewN = mat3(gbufferModelView) * N;
        float ssao = (mat == MAT_HAND || mat == MAT_FOLIAGE) ? 1.0 : ambientOcclusion(viewPos, viewN, dith);
        col = shade(albedo, N, -rd, lightDir, lightCol, ambCol, sh, lm, m.r, m.g, m.b, light.b, ssao, mat);
        maxDist = length(playerPos);
    }

    if (mat != MAT_HAND || depth >= 1.0) {
        vec4 cl = clouds(rd, lightDir, lightCol, ambCol, maxDist, CLOUD_STEPS, dith);
        col = col * cl.a + cl.rgb;
    }
    outColor = vec4(col, 1.0);
}
#endif
