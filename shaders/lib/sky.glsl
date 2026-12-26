const vec3 BETA_R = vec3(5.8e-6, 13.5e-6, 33.1e-6);
const float BETA_M = 21e-6, H_R = 8000.0, H_M = 1200.0;
const float R_E = 6371000.0, R_A = 6471000.0;

float airMass(float c) {
    c = max(c, 0.0);
    return 1.0 / (c + 0.025 * exp(-11.0 * c));
}
vec3 sunTransmittance(float y) {
    return exp(-(BETA_R * H_R + vec3(BETA_M * 1.1 * H_M)) * airMass(y));
}

vec3 atmosphere(vec3 rd, vec3 sunDir, int steps) {
    rd.y = max(rd.y, 0.0);
    rd = normalize(rd + vec3(0.0, 1e-4, 0.0));
    float r0 = R_E + 500.0;
    float b = r0 * rd.y;
    float tMax = -b + sqrt(b * b + (R_A - r0) * (R_A + r0));
    vec3 sumR = vec3(0.0), sumM = vec3(0.0);
    float oR = 0.0, oM = 0.0, prev = 0.0;
    for (int i = 1; i <= steps; i++) {
        float f = float(i) / float(steps);
        float t = tMax * f * f;
        float dt = t - prev;
        vec3 p = vec3(0.0, r0, 0.0) + rd * (prev + 0.5 * dt);
        prev = t;
        float len = length(p);
        float h = max(len - R_E, 0.0);
        float dR = exp(-h / H_R), dM = exp(-h / H_M);
        oR += dR * dt;
        oM += dM * dt;
        float c = dot(p / len, sunDir);
        float am = airMass(c);
        vec3 T = exp(-(BETA_R * (oR + dR * H_R * am) + vec3(BETA_M * 1.1 * (oM + dM * H_M * am))))
               * smoothstep(-0.12, 0.03, c);
        sumR += T * dR * dt;
        sumM += T * dM * dt;
    }
    float mu = dot(rd, sunDir);
    float g = 0.76;
    float pR = 3.0 / (16.0 * PI) * (1.0 + mu * mu);
    float pM = 3.0 / (8.0 * PI) * ((1.0 - g * g) * (1.0 + mu * mu))
             / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
    vec3 col = 22.0 * (pR * BETA_R * sumR + pM * BETA_M * sumM);
    col += vec3(0.015, 0.028, 0.055) * smoothstep(-0.1, 0.3, sunDir.y);
    col += vec3(0.0012, 0.002, 0.0045);
    float grey = luma(col);
    return mix(col, vec3(grey * 0.85, grey * 0.9, grey), rainStrength * 0.9);
}

void lightSetup(out vec3 sunDir, out vec3 lightDir, out vec3 lightCol, out vec3 ambCol) {
    sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
#if defined DIM_NETHER
    lightCol = vec3(0.0);
    ambCol = toLinear(fogColor) * 0.6 + vec3(0.11, 0.075, 0.055);
#elif defined DIM_END
    lightCol = vec3(0.40, 0.32, 0.55);
    ambCol = vec3(0.11, 0.09, 0.16);
#else
    vec3 sunCol = sunTransmittance(sunDir.y) * 4.2 * smoothstep(-0.02, 0.09, sunDir.y);
    vec3 moonCol = vec3(0.055, 0.080, 0.130) * smoothstep(0.02, 0.15, -sunDir.y);
    lightCol = (sunCol + moonCol) * (1.0 - 0.92 * rainStrength);
    vec3 side = vec3(sunDir.x, 0.0, sunDir.z) + vec3(1e-4, 0.0, 0.0);
    side = normalize(side);
    vec3 a = atmosphere(vec3(0.0, 1.0, 0.0), sunDir, 8) * 1.3
           + atmosphere(vec3(side.x, 0.3, side.z), sunDir, 8) * 0.45
           + atmosphere(vec3(-side.x, 0.3, -side.z), sunDir, 8) * 0.55;
    ambCol = mix(a, vec3(luma(a)), 0.2) + vec3(0.010, 0.015, 0.027);
#endif
}

float vnoise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    vec2 uv = i.xy + vec2(37.0, 17.0) * i.z + f.xy + 0.5;
    float a = textureLod(noisetex, uv / 256.0, 0.0).r;
    float b = textureLod(noisetex, (uv + vec2(37.0, 17.0)) / 256.0, 0.0).r;
    return mix(a, b, f.z);
}

float cloudDensity(vec3 wp, int octaves) {
    float h = (wp.y - CLOUD_HEIGHT) / CLOUD_THICK;
    if (h < 0.0 || h > 1.0) return 0.0;
    vec3 p = wp * 0.0065 + vec3(frameTimeCounter * 0.012, 0.0, frameTimeCounter * 0.004);
    float n = 0.0, a = 0.5;
    for (int i = 0; i < octaves; i++) {
        n += a * vnoise3(p);
        p = p * 2.7 + vec3(7.1, 3.3, 1.7);
        a *= 0.5;
    }
    n += a;
    float cov = mix(CLOUD_COVERAGE, 0.85, rainStrength);
    float shape = smoothstep(0.0, 0.2, h) * (1.0 - smoothstep(0.35, 1.0, h));
    return clamp((n - (1.0 - cov) - (1.0 - shape) * 0.22) * 4.5, 0.0, 1.0);
}

// rgb = light scattered by clouds, a = transmittance
vec4 clouds(vec3 rd, vec3 lightDir, vec3 lightCol, vec3 ambCol, float maxDist, int steps, float jit) {
#if defined CLOUDS && !defined NO_SUN
    if (abs(rd.y) < 0.01) return vec4(0.0, 0.0, 0.0, 1.0);
    float t0 = (CLOUD_HEIGHT - cameraPosition.y) / rd.y;
    float t1 = (CLOUD_HEIGHT + CLOUD_THICK - cameraPosition.y) / rd.y;
    float tn = max(min(t0, t1), 0.0);
    float tf = min(max(t0, t1), min(maxDist, 7000.0));
    if (tf <= tn) return vec4(0.0, 0.0, 0.0, 1.0);
    tf = min(tf, tn + 800.0);
    float dt = (tf - tn) / float(steps);
    float mu = dot(rd, lightDir);
    float g = 0.6;
    float hg = 0.25 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5);
    float T = 1.0;
    vec3 L = vec3(0.0);
    for (int i = 0; i < steps; i++) {
        vec3 p = cameraPosition + rd * (tn + dt * (float(i) + jit));
        float d = cloudDensity(p, 5);
        if (d < 0.001) continue;
        float od = 0.0;
        for (int j = 1; j <= 4; j++) od += cloudDensity(p + lightDir * float(j) * 11.0, 3) * 11.0;
        float h = clamp((p.y - CLOUD_HEIGHT) / CLOUD_THICK, 0.0, 1.0);
        vec3 S = lightCol * (exp(-od * 0.07) + 0.15 * exp(-od * 0.012)) * (0.3 + 0.5 * min(hg, 2.5))
               + ambCol * mix(0.45, 1.1, h);
        float st = exp(-d * dt * 0.07);
        L += T * (1.0 - st) * S;
        T *= st;
        if (T < 0.02) break;
    }
    float fade = exp(-tn * 0.00035);
    return vec4(L * fade, mix(1.0, T, fade));
#else
    return vec4(0.0, 0.0, 0.0, 1.0);
#endif
}

vec3 skyColor(vec3 rd, vec3 sunDir, int steps, bool discs) {
#if defined DIM_NETHER
    return toLinear(fogColor);
#elif defined DIM_END
    float n = vnoise3(rd * 6.0) * 0.6 + vnoise3(rd * 17.0) * 0.4;
    vec3 c = vec3(0.006, 0.003, 0.012) + vec3(0.05, 0.02, 0.09) * n * n;
    c += vec3(0.6, 0.5, 0.8) * step(0.985, vnoise3(rd * 160.0));
    return c;
#else
    vec3 col = atmosphere(rd, sunDir, steps);
    if (discs && rd.y > -0.02) {
        float clear = 1.0 - rainStrength;
        float mu = dot(rd, sunDir);
        col += sunTransmittance(sunDir.y) * 60.0 * smoothstep(0.99988, 0.99993, mu) * clear;
        float moon = smoothstep(0.99975, 0.99982, -mu);
        col += vec3(0.55, 0.62, 0.75) * moon * (0.65 + 0.5 * vnoise3(rd * 260.0)) * clear;
        float stars = step(0.83, vnoise3(rd * 230.0)) * step(0.62, vnoise3(rd * 71.0));
        col += vec3(0.35) * stars * smoothstep(0.0, 0.2, -sunDir.y) * smoothstep(0.0, 0.15, rd.y) * clear;
    }
    return col;
#endif
}
