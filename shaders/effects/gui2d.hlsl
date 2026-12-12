// gui2d.hlsl - gui2d drawn without blending (opaque, alpha-tested); the code is gui2d.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#include "gui2d.hlsli"

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_Default();
        PixelShader = PS_Default();
        RenderState = RS_Material;
        Targets = TG_Ui;
        CullMode = NONE;
        DepthTest = false;
        DepthWrite = false;
        ColorWriteMask = 7;
        Meshlets = false;
    }
}
#line 19
#endif
