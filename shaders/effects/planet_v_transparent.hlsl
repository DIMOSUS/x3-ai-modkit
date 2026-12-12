// planet_v_transparent.hlsl - planet_v blended (the material's factors, or the pass's own); the code is planet_v.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#include "planet_v.hlsli"

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_Default_Sat();
        PixelShader = PS_Default();
        RenderState = RS_Transparent;
    }
}
#line 13
#endif
