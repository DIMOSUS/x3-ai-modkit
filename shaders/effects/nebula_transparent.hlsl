// nebula_transparent.hlsl - nebula blended (the material's factors, or the pass's own); the code is nebula.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#define X3_BLEND_SKY_RADIANCE
#include "nebula.hlsli"

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT();
        PixelShader = PS_DEFAULT();
        RenderState = RS_Transparent;
    }
}
#line 13
#endif
