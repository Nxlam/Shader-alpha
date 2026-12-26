#include "/lib/settings.glsl"
#include "/lib/common.glsl"

#ifdef VSH
in vec2 mc_Entity;
in vec4 mc_midTexCoord;
in vec4 at_tangent;
out vec2 uv, lm;
out vec4 vcol, tanW;
out vec3 nW, playerPos;
flat out int blockId;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667, 0.0, 1.0);
    vcol = gl_Color;
    vec3 viewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
    nW = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    tanW = vec4(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * at_tangent.xyz), at_tangent.w);
    playerPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    blockId = 0;
    gl_Position = gl_ProjectionMatrix * vec4(viewPos, 1.0);
#ifdef TERRAIN
    blockId = int(mc_Entity.x + 0.5);
    float top = gl_MultiTexCoord0.y < mc_midTexCoord.y ? 1.0 : 0.0;
    vec3 off = plantWave(blockId, playerPos + cameraPosition, top, lm.y);
    if (dot(off, off) > 0.0) {
        playerPos += off;
        gl_Position = gl_ProjectionMatrix * (gbufferModelView * vec4(playerPos, 1.0));
    }
#endif
    gl_Position.xy += taaJitter() * gl_Position.w;
}
#endif

#ifdef FSH
uniform sampler2D gtexture, normals, specular;
uniform vec4 entityColor;
in vec2 uv, lm;
in vec4 vcol, tanW;
in vec3 nW, playerPos;
flat in int blockId;

/* RENDERTARGETS: 0,1,2,3 */
layout(location = 0) out vec4 outAlbedo;
layout(location = 1) out vec4 outData;
layout(location = 2) out vec4 outLight;
layout(location = 3) out vec4 outMat;

void main() {
    vec4 tex = texture(gtexture, uv) * vec4(vcol.rgb, 1.0);
    if (tex.a < 0.1) discard;

    vec3 geoN = normalize(nW);
    if (!gl_FrontFacing) geoN = -geoN;
    vec3 N = geoN;
    float rough = 0.85, f0 = 0.04, emis = 0.0, ao = 1.0;
    bool hasSpec = false;
#ifdef RESOURCE_PBR
    vec4 nt = texture(normals, uv);
    vec4 st = texture(specular, uv);
    if (nt.x + nt.y > 0.01 && dot(tanW.xyz, tanW.xyz) > 0.1) {
        vec2 xy = nt.xy * 2.0 - 1.0;
        vec3 T = normalize(tanW.xyz);
        vec3 B = normalize(cross(T, geoN)) * (tanW.w < 0.0 ? -1.0 : 1.0);
        N = normalize(mat3(T, B, geoN) * vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.0))));
        ao = nt.b;
    }
    if (st.r + st.g > 0.0) { rough = 1.0 - st.r; f0 = st.g; hasSpec = true; }
    if (st.a < 254.5 / 255.0) emis = st.a;
#endif

    int mat = MAT_SOLID;
#ifdef TERRAIN
    ao *= vcol.a;
    if (blockId == 10002 || blockId == 10006) { mat = MAT_FOLIAGE; N = vec3(0.0, 1.0, 0.0); }
    if (blockId == 10003) mat = MAT_FOLIAGE;
    if (blockId == 10004) emis = max(emis, smoothstep(0.45, 0.9, luma(tex.rgb)) * 0.8);
    if (blockId == 10005) emis = max(emis, 0.15 + 0.5 * smoothstep(0.2, 0.8, luma(tex.rgb)));
    if (blockId == 10007 && !hasSpec) { rough = 0.28; f0 = 1.0; }
#if defined RAIN_PUDDLES && !defined NO_SUN
    float wet = wetness * smoothstep(0.85, 0.95, lm.y);
    if (wet > 0.001 && mat == MAT_SOLID) {
        vec2 wp = playerPos.xz + cameraPosition.xz;
        float puddle = smoothstep(0.48, 0.62, vnoise(wp * 0.22) * 0.7 + vnoise(wp * 0.9) * 0.3) * step(0.9, geoN.y);
        tex.rgb *= 1.0 - 0.28 * wet;
        rough = mix(rough, mix(0.45, 0.07, puddle), wet);
        N = normalize(mix(N, geoN, puddle * wet));
    }
#endif
#endif
#ifdef ENTITY
    tex.rgb = mix(tex.rgb, entityColor.rgb, entityColor.a);
#endif
#ifdef HAND
    mat = MAT_HAND;
#endif

    outAlbedo = vec4(tex.rgb, 1.0);
    outData = vec4(octEncode(N), float(mat) / 255.0, 1.0);
    outLight = vec4(lm, ao, 1.0);
    outMat = vec4(rough, f0, emis, 1.0);
}
#endif
