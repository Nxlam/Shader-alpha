uniform sampler2D shadowtex0, shadowtex1, shadowcolor0;

vec3 toShadowScreen(vec3 playerPos) {
    vec4 c = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    return distortShadow(c.xyz) * 0.5 + 0.5;
}

vec2 vogel(int i, int n, float a) {
    float r = sqrt((float(i) + 0.5) / float(n));
    float t = float(i) * 2.39996 + a;
    return r * vec2(cos(t), sin(t));
}

vec3 getShadow(vec3 playerPos, vec3 n, float dith) {
#ifdef NO_SUN
    return vec3(1.0);
#else
    float dist = length(playerPos);
    if (dist > shadowDistance) return vec3(1.0);
    vec4 c = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    float f = length(c.xy) * 0.9 + 0.1;
    float texel = 2.0 * shadowDistance / float(shadowMapResolution) * f;
    vec3 s = toShadowScreen(playerPos + n * (texel * 1.6 + 0.02));
    if (any(lessThan(s, vec3(0.0))) || any(greaterThan(s, vec3(1.0)))) return vec3(1.0);
    float ref = s.z - 0.00006;
    float ang = dith * 6.2831853;
    float uvPerBlock = 0.5 / (shadowDistance * f);
    // blocker search -> contact hardening
    float sum = 0.0, cnt = 0.0;
    for (int i = 0; i < 6; i++) {
        float z = texture(shadowtex0, s.xy + vogel(i, 6, ang) * 0.6 * uvPerBlock).r;
        if (z < ref) { sum += z; cnt += 1.0; }
    }
    float gap = cnt > 0.0 ? (ref - sum / cnt) * 512.0 : 0.0;
    float radius = clamp(0.03 + gap * 0.018 * SHADOW_SOFTNESS, 0.03, 0.7) * uvPerBlock;
    vec3 res = vec3(0.0);
    for (int i = 0; i < SHADOW_SAMPLES; i++) {
        vec2 p = s.xy + vogel(i, SHADOW_SAMPLES, ang) * radius;
        float solid = step(ref, texture(shadowtex1, p).r);
        float all_ = step(ref, texture(shadowtex0, p).r);
        vec4 col = texture(shadowcolor0, p);
        res += solid * mix(mix(vec3(1.0), toLinear(col.rgb), col.a), vec3(1.0), all_);
    }
    res /= float(SHADOW_SAMPLES);
    return mix(res, vec3(1.0), smoothstep(0.85, 1.0, dist / shadowDistance));
#endif
}
