#include "/lib/settings.glsl"
#include "/lib/common.glsl"

#ifdef VSH
in vec2 mc_Entity;
in vec4 mc_midTexCoord;
out vec2 uv;
out vec4 vcol;
flat out int blockId;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vcol = gl_Color;
    blockId = int(mc_Entity.x + 0.5);
    vec3 pos = (shadowModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).xyz;
    float top = gl_MultiTexCoord0.y < mc_midTexCoord.y ? 1.0 : 0.0;
    pos += plantWave(blockId, pos + cameraPosition, top, 1.0);
    gl_Position = gl_ProjectionMatrix * (shadowModelView * vec4(pos, 1.0));
    gl_Position.xyz = distortShadow(gl_Position.xyz);
}
#endif

#ifdef FSH
uniform sampler2D gtexture;
in vec2 uv;
in vec4 vcol;
flat in int blockId;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
    vec4 tex = texture(gtexture, uv) * vec4(vcol.rgb, 1.0);
    if (blockId == 10001) tex = vec4(0.55, 0.82, 0.88, 0.35);
    if (tex.a < 0.1) discard;
    outColor = tex;
}
#endif
