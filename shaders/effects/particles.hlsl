// particles.hlsl - particles drawn without blending (opaque, alpha-tested); the code is particles.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#include "particles.hlsli"

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT_Sat();
        PixelShader = PS_DEFAULT();
        RenderState = RS_Material;
        CullMode = NONE;
        DepthWrite = false;
        Meshlets = false;
        Pin g_AlphaTest = false;
    }
}
#line 17
#endif
