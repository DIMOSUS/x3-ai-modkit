// adeffects_transparent.hlsl - adeffects blended (the material's factors, or the pass's own); the code is adeffects.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#define X3_BLEND_EMISSION
#include "adeffects.hlsli"

half4 PS_Transparent(half2 tex : TEXCOORD0, float4 position : SV_Position) : COLOR
{
    x3SetPixelFog(position);
    return PS_DEFAULT(tex);
}

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT();
        PixelShader = PS_Transparent();
        RenderState = RS_Transparent;
        ColorWriteMask = 15;
        SeparateAlphaBlend = true;
        SrcBlendAlpha = ONE;
        DestBlendAlpha = ONE;
    }
}
#line 17
#endif
