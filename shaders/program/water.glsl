#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/sky.glsl"

#ifdef VSH
in vec2 mc_Entity;
out vec2 uv, lm;
out vec4 vcol;
out vec3 nW, playerPos;
flat out int blockId;
flat out vec3 sunDir, lightDir, lightCol, ambCol;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667, 0.0, 1.0);
    vcol = gl_Color;
    vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
    nW = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    blockId = int(mc_Entity.x + 0.5);
    lightSetup(sunDir, lightDir, lightCol, ambCol);
    gl_Position = gl_ProjectionMatrix * vec4(viewPos, 1.0);
    gl_Position.xy += taaJitter() * gl_Position.w;
}
#endif

#ifdef FSH
#include "/lib/shadow.glsl"
#include "/lib/lighting.glsl"
uniform sampler2D gtexture;
in vec2 uv, lm;
in vec4 vcol;
in vec3 nW, playerPos;
flat in int blockId;
flat in vec3 sunDir, lightDir, lightCol, ambCol;

/* RENDERTARGETS: 0,1,2 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outData;
layout(location = 2) out vec4 outLight;

void main() {
    vec3 N = normalize(nW);
    int mat = MAT_GLASS;
    if (blockId == 10001) {
        mat = MAT_WATER;
        if (N.y > 0.9) N = waveNormal(playerPos.xz + cameraPosition.xz);
        outColor = vec4(0.0);
    } else {
        vec4 tex = texture(gtexture, uv) * vcol;
        if (tex.a < 0.004) discard;
        vec3 albedo = toLinear(tex.rgb);
        vec3 sh = getShadow(playerPos, N, dither(gl_FragCoord.xy));
        float emis = blockId == 10004 ? 0.35 : 0.0;
        vec3 col = shade(albedo, N, -normalize(playerPos), lightDir, lightCol, ambCol, sh,
                         lm, 0.08, 0.04, emis, 1.0, 1.0, mat);
        outColor = vec4(col, tex.a);
    }
    outData = vec4(octEncode(N), float(mat) / 255.0, 1.0);
    outLight = vec4(lm, 1.0, 1.0);
}
#endif
