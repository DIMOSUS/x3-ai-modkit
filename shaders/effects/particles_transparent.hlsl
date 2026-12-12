// particles_transparent.hlsl - particles blended (the material's factors, or the pass's own); the code is particles.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#define X3_BLEND_EMISSION
#include "particles.hlsli"

float4 PS_Transparent(float4 color : COLOR0, float3 tex : TEXCOORD0, float4 position : SV_Position) : COLOR
{
    x3SetPixelFog(position);
    return PS_DEFAULT(color, tex);
}

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT_Sat();
        PixelShader = PS_Transparent();
        RenderState = RS_Transparent;
        CullMode = NONE;
        PoolVertices = false;
    }
}
#line 15
#endif
