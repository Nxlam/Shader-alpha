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
uniform sampler2D colortex0, colortex1, colortex2, colortex3, colortex4, depthtex0, depthtex1;
in vec2 uv;
flat in vec3 sunDir, lightDir, lightCol, ambCol;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

vec4 traceReflection(vec3 origin, vec3 R, float dith) {
#ifdef SSR
    float stepLen = 0.3;
    vec3 p = origin;
    for (int i = 0; i < SSR_STEPS; i++) {
        vec3 prev = p;
        p += R * stepLen * (i == 0 ? 0.5 + dith : 1.0);
        if (p.z > -0.1) break;
        vec3 s = viewToScreen(p);
        if (any(lessThan(s.xy, vec2(0.0))) || any(greaterThan(s.xy, vec2(1.0)))) break;
        float d = texture(depthtex1, s.xy).r;
        if (d < 1.0 && d > 0.56) {
            float behind = screenToView(s.xy, d).z - p.z;
            if (behind > 0.0 && behind < stepLen * 1.5 + 0.3) {
                vec3 a = prev, b = p;
                for (int j = 0; j < 5; j++) {
                    vec3 mid = (a + b) * 0.5;
                    vec3 ms = viewToScreen(mid);
                    if (screenToView(ms.xy, texture(depthtex1, ms.xy).r).z > mid.z) b = mid; else a = mid;
                }
                s = viewToScreen(b);
                vec2 e = smoothstep(vec2(0.0), vec2(0.08), s.xy) * (1.0 - smoothstep(vec2(0.92), vec2(1.0), s.xy));
                return vec4(texture(colortex0, s.xy).rgb, e.x * e.y);
            }
        }
        stepLen *= 1.17;
    }
#endif
    return vec4(0.0);
}

vec3 reflection(vec3 viewPos, vec3 N, float skyLm, float dith, out float fres) {
    vec3 V = normalize(viewPos);
    vec3 nv = normalize(mat3(gbufferModelView) * N);
    vec3 R = reflect(V, nv);
    vec3 rw = normalize(mat3(gbufferModelViewInverse) * R);
    fres = pow(clamp(1.0 + dot(V, nv), 0.0, 1.0), 5.0);
    vec3 sky = skyColor(rw, sunDir, 8, false);
    vec4 cl = clouds(rw, lightDir, lightCol, ambCol, 1e6, 8, dith);
    sky = sky * cl.a + cl.rgb;
#ifndef NO_SUN
    sky *= smoothstep(0.45, 0.95, skyLm);
#endif
    vec4 hit = traceReflection(viewPos, R, dith);
    return mix(sky, hit.rgb, hit.a);
}

void main() {
    vec3 col = texture(colortex0, uv).rgb;
    float d0 = texture(depthtex0, uv).r;
    float d1 = texture(depthtex1, uv).r;
    vec4 data = texture(colortex1, uv);
    int mat = int(data.b * 255.0 + 0.5);
    vec3 viewPos = screenToView(uv, d0);
    vec3 playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    float dist = length(playerPos);
    vec3 rd = normalize(mat3(gbufferModelViewInverse) * viewPos);
    float dith = dither(gl_FragCoord.xy);
    float eyeSky = clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0);

    if (d0 < 1.0 && mat == MAT_WATER && d0 < d1) {
        vec3 N = octDecode(data.rg);
        float skyLm = texture(colortex2, uv).y;
        if (isEyeInWater == 0) {
            vec2 ruv = uv + N.xz * 0.05 / (1.0 + dist * 0.06);
            if (texture(depthtex1, ruv).r <= d0) ruv = uv;
            vec3 floorView = screenToView(ruv, texture(depthtex1, ruv).r);
            vec3 floorPos = (gbufferModelViewInverse * vec4(floorView, 1.0)).xyz;
            float thick = distance(floorPos, playerPos);
            col = texture(colortex0, ruv).rgb;
            vec2 cp = floorPos.xz + cameraPosition.xz;
            float c = 1.0 - abs(waveHeight(cp * 1.4) - waveHeight(cp * 1.4 + vec2(5.2, 1.3))) * 3.0;
            col *= 1.0 + pow(clamp(c, 0.0, 1.0), 6.0) * 0.9 * skyLm * smoothstep(0.0, 0.3, thick) * exp(-thick * 0.15) * min(luma(lightCol), 1.0);
            vec3 absorb = exp(-vec3(0.42, 0.11, 0.075) * thick);
            vec3 scatter = vec3(0.015, 0.075, 0.085) * (ambCol + lightCol * 0.25) * skyLm * skyLm;
            col = col * absorb + scatter * (1.0 - absorb);

            float fres;
            vec3 refl = reflection(viewPos, N, skyLm, dith, fres);
            col = mix(col, refl, 0.02 + 0.98 * fres);

            vec3 H = normalize(lightDir - rd);
            float spec = pow(max(dot(N, H), 0.0), 600.0) * 12.0;
            col += lightCol * spec * getShadow(playerPos, N, dith) * skyLm;
        }
    } else if (d0 < 1.0 && (mat == MAT_GLASS || mat == MAT_SOLID)) {
        vec3 m = texture(colortex3, uv).rgb;
        float rough = mat == MAT_GLASS ? 0.05 : m.r;
        if (rough < 0.4) {
            vec3 N = octDecode(data.rg);
            float fres;
            vec3 refl = reflection(viewPos, N, texture(colortex2, uv).y, dith, fres);
            float gloss = 1.0 - rough / 0.4;
            if (mat == MAT_SOLID && m.g > 229.5 / 255.0) {
                col = mix(col, refl * toLinear(texture(colortex4, uv).rgb), gloss * 0.85);
            } else {
                float f0 = mat == MAT_GLASS ? 0.04 : max(m.g, 0.02);
                col = mix(col, refl, (f0 + (1.0 - f0) * fres) * gloss);
            }
        }
    }

    float sunLow = 1.0 - smoothstep(0.08, 0.45, sunDir.y);

    if (isEyeInWater == 1) {
        vec3 T = exp(-vec3(0.16, 0.055, 0.04) * dist);
        vec3 water = vec3(0.012, 0.070, 0.095) * (ambCol + lightCol * 0.25) * (0.15 + eyeSky);
        col = col * T + water * (1.0 - T);
    } else if (isEyeInWater == 2) {
        col = mix(col, vec3(1.2, 0.25, 0.02), 1.0 - exp(-dist * 1.5));
    } else if (isEyeInWater == 3) {
        col = mix(col, vec3(0.6, 0.68, 0.8), 1.0 - exp(-dist * 1.2));
    } else {
#if defined DIM_NETHER
        float f = 1.0 - exp(-dist * 0.009 * FOG_DENSITY);
        f = max(f, smoothstep(far * 0.7, far, dist));
        col = mix(col, toLinear(fogColor), f);
#elif defined DIM_END
        float f = 1.0 - exp(-dist * 0.0025 * FOG_DENSITY);
        if (d0 < 1.0) col = mix(col, vec3(0.012, 0.007, 0.022), f);
#else
        if (d0 < 1.0) {
            vec3 fogCol = atmosphere(vec3(rd.x, max(rd.y, 0.0) * 0.5 + 0.02, rd.z), sunDir, 8) * eyeSky;
            float density = FOG_DENSITY * (0.0007 + 0.0016 * sunLow + 0.007 * rainStrength);
            float f = 1.0 - exp(-dist * density * eyeSky);
            f = max(f, smoothstep(far * 0.78, far * 0.98, length(playerPos.xz)) * eyeSky);
            col = mix(col, fogCol, f);
        }
#endif
    }

#if defined VL && !defined NO_SUN
    if (isEyeInWater <= 1) {
        float len = min(d0 < 1.0 ? dist : shadowDistance, shadowDistance * 0.75);
        vec3 dir = playerPos / max(dist, 0.001);
        float acc = 0.0;
        for (int i = 0; i < VL_STEPS; i++) {
            vec3 s = toShadowScreen(dir * len * (float(i) + dith) / float(VL_STEPS));
            acc += step(s.z - 0.0001, texture(shadowtex1, s.xy).r);
        }
        acc /= float(VL_STEPS);
        float mu = dot(rd, lightDir);
        float g = 0.65;
        float phase = (1.0 - g * g) / (4.0 * PI * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
        float amount = (1.0 - exp(-len * 0.012)) * (phase * 0.35 + 0.008) * VL_STRENGTH
                     * (0.35 + sunLow * 1.2 + rainStrength * 0.3) * max(eyeSky, 0.2);
        vec3 tint = isEyeInWater == 1 ? vec3(0.15, 0.55, 0.7) * 3.0 : vec3(1.0);
        col += lightCol * tint * acc * amount;
    }
#endif

    col *= 1.0 - blindness * smoothstep(1.0, 6.0, dist);
    outColor = vec4(max(col, vec3(0.0)), 1.0);
}
#endif
