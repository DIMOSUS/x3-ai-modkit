// adeffects.hlsl - adeffects drawn without blending (opaque, alpha-tested); the code is adeffects.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#include "adeffects.hlsli"

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT();
        PixelShader = PS_DEFAULT();
        RenderState = RS_Material;
        ColorWriteMask = 15;
    }
}
#line 14
#endif

#define X3_OPAQUE_EFFECT 15
#include "../common/x3_opaque_effect.hlsli"
