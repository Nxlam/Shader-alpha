vec3 blockLight(float x) {
    return vec3(1.0, 0.55, 0.24) * (0.30 * x * x + 1.7 * pow(x, 6.0)) * BLOCKLIGHT;
}

vec3 shade(vec3 albedo, vec3 n, vec3 v, vec3 L, vec3 lightCol, vec3 ambCol, vec3 shadow,
           vec2 lm, float rough, float f0, float emis, float ao, float ssao, int mat) {
    bool metal = f0 > 229.5 / 255.0;
    vec3 F0 = metal ? albedo : vec3(clamp(f0, 0.02, 0.9));
    vec3 diffCol = metal ? albedo * 0.25 : albedo;
    float NoL = max(dot(n, L), 0.0);
    float NoV = max(dot(n, v), 0.05);
    float diff = NoL;
    if (mat == MAT_FOLIAGE)
        diff = clamp((dot(n, L) + 0.5) / 1.5, 0.0, 1.0) * 0.8 + 0.7 * pow(max(dot(-v, L), 0.0), 6.0);
    vec3 H = normalize(v + L);
    float a = max(rough * rough, 0.015);
    float NoH = max(dot(n, H), 0.0);
    float d = NoH * NoH * (a * a - 1.0) + 1.0;
    float D = a * a / (PI * d * d);
    float k = a * 0.5;
    float G = 0.25 / ((NoL * (1.0 - k) + k) * (NoV * (1.0 - k) + k));
    vec3 F = F0 + (1.0 - F0) * pow(1.0 - max(dot(v, H), 0.0), 5.0);
    vec3 spec = min(F * D * G * NoL * PI, vec3(6.0));
    float sky = smoothstep(0.03, 0.25, lm.y);
    vec3 col = (diffCol * diff + spec) * lightCol * shadow * sky;

#ifdef NO_SUN
    float skyAmb = 1.0;
#else
    float skyAmb = lm.y * lm.y;
#endif
    vec3 amb = ambCol * (0.6 + 0.4 * n.y) * skyAmb;
    amb += lightCol * 0.05 * (0.6 - 0.4 * n.y) * lm.y * lm.y; // ground bounce
    amb += vec3(0.0045, 0.0050, 0.0065) + vec3(0.25) * nightVision;
    col += diffCol * (amb + blockLight(lm.x)) * ao * ssao;
    col += albedo * emis * 5.0;
    return col;
}
