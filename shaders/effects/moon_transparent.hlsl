// moon_transparent.hlsl - moon blended (the material's factors, or the pass's own); the code is moon.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#include "moon.hlsli"

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_Default_Sat();
        PixelShader = PS_Default();
        RenderState = RS_Transparent;
        CullMode = g_CullMode;
    }
}
#line 14
#endif
