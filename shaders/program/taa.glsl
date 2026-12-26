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
const bool colortex7Clear = false;
uniform sampler2D colortex0, colortex7, depthtex0;
in vec2 uv;
/* RENDERTARGETS: 0,7 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outHistory;

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec3 cur = texelFetch(colortex0, px, 0).rgb;
#ifdef TAA
    float d = texture(depthtex0, uv).r;
    vec2 prevUv = uv;
    if (d > 0.56) {
        vec3 view = screenToView(uv, d);
        vec3 prevView;
        if (d >= 1.0) {
            prevView = mat3(gbufferPreviousModelView) * (mat3(gbufferModelViewInverse) * view);
        } else {
            vec3 p = (gbufferModelViewInverse * vec4(view, 1.0)).xyz + cameraPosition - previousCameraPosition;
            prevView = (gbufferPreviousModelView * vec4(p, 1.0)).xyz;
        }
        vec4 c = gbufferPreviousProjection * vec4(prevView, 1.0);
        prevUv = c.xy / c.w * 0.5 + 0.5;
    }
    vec3 lo = cur, hi = cur;
    for (int x = -1; x <= 1; x++)
        for (int y = -1; y <= 1; y++) {
            vec3 s = texelFetch(colortex0, max(px + ivec2(x, y), ivec2(0)), 0).rgb;
            lo = min(lo, s);
            hi = max(hi, s);
        }
    vec3 hist = texture(colortex7, prevUv).rgb;
    bool ok = all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0))) && !any(isnan(hist));
    if (ok) {
        hist = clamp(hist, lo, hi);
        float motion = length((prevUv - uv) * vec2(viewWidth, viewHeight));
        float w = mix(0.92, 0.75, clamp(motion / 20.0, 0.0, 1.0));
        vec3 a = cur / (1.0 + luma(cur));
        vec3 b = hist / (1.0 + luma(hist));
        vec3 r = mix(a, b, w);
        cur = r / max(1.0 - luma(r), 1e-4);
    }
#endif
    outColor = vec4(cur, 1.0);
    outHistory = vec4(cur, 1.0);
}
#endif
