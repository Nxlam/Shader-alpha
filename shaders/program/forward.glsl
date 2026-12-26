#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/sky.glsl"

#ifdef VSH
out vec2 uv, lm;
out vec4 vcol;
out vec3 nW, playerPos;
flat out vec3 sunDir, lightDir, lightCol, ambCol;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667, 0.0, 1.0);
    vcol = gl_Color;
    vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
    nW = mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal);
    playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    lightSetup(sunDir, lightDir, lightCol, ambCol);
    gl_Position = ftransform();
    gl_Position.xy += taaJitter() * gl_Position.w;
}
#endif

#ifdef FSH
#include "/lib/shadow.glsl"
#include "/lib/lighting.glsl"
uniform sampler2D gtexture;
uniform vec4 entityColor;
in vec2 uv, lm;
in vec4 vcol;
in vec3 nW, playerPos;
flat in vec3 sunDir, lightDir, lightCol, ambCol;

#if defined DAMAGE || defined GLINT
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
void main() {
    vec4 tex = texture(gtexture, uv) * vcol;
    if (tex.a < 0.01) discard;
#ifdef GLINT
    tex.rgb *= 0.6;
#endif
    outColor = tex;
}
#elif defined WEATHER
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
void main() {
    vec4 tex = texture(gtexture, uv) * vcol;
    if (tex.a < 0.05) discard;
    vec3 light = ambCol * lm.y + lightCol * 0.15 + blockLight(lm.x);
    outColor = vec4(toLinear(tex.rgb) * light, tex.a * 0.4);
}
#else
/* RENDERTARGETS: 0,1 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outData;
void main() {
#ifdef BASIC
    vec4 tex = vcol;
#else
    vec4 tex = texture(gtexture, uv) * vcol;
#endif
#ifdef ENTITY
    tex.rgb = mix(tex.rgb, entityColor.rgb, entityColor.a);
#endif
    if (tex.a < 0.02) discard;
#ifdef EMISSIVE
    if (tex.a < 0.5 || dot(tex.rgb, vec3(1.0)) < 0.05) discard;
#endif
    vec3 albedo = toLinear(tex.rgb);
    vec3 N = dot(nW, nW) > 0.01 ? normalize(nW) : vec3(0.0, 1.0, 0.0);
    vec3 col;
#if defined EMISSIVE
    col = albedo * 3.0;
#elif defined TRANSLUCENT
    vec3 sh = getShadow(playerPos, N, dither(gl_FragCoord.xy));
    col = shade(albedo, N, -normalize(playerPos), lightDir, lightCol, ambCol, sh,
                lm, 0.5, 0.04, 0.0, 1.0, 1.0, MAT_SOLID);
#else
    vec3 sh = getShadow(playerPos, vec3(0.0, 1.0, 0.0), dither(gl_FragCoord.xy));
    float sky = smoothstep(0.03, 0.25, lm.y);
    col = albedo * (ambCol * lm.y * lm.y + lightCol * 0.5 * sh * sky + blockLight(lm.x) + vec3(0.005));
#endif
    outColor = vec4(col, tex.a);
    outData = vec4(octEncode(N), float(MAT_LIT) / 255.0, 1.0);
}
#endif
#endif
