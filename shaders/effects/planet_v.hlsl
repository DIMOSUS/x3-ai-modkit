// planet_v.hlsl - planet_v drawn without blending (opaque, alpha-tested); the code is planet_v.hlsli.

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
        RenderState = RS_Material;
        ColorWriteMask = 7;
    }
}
#line 14
#endif

#define X3_OPAQUE_EFFECT 18
#include "../common/x3_opaque_effect.hlsli"
