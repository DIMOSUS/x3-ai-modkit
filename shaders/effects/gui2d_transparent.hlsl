// gui2d_transparent.hlsl - gui2d blended (the material's factors, or the pass's own); the code is gui2d.hlsli.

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
        RenderState = RS_Transparent;
        Targets = TG_Ui;
        CullMode = NONE;
        DepthTest = false;
        PoolVertices = false;
        SeparateAlphaBlend = true;
        SrcBlendAlpha = ZERO;
        DestBlendAlpha = ZERO;
    }
}
#line 20
#endif

#if X3_EFFECT
#line 22
technique INSTANCE
{
    pass P0
    {
        VertexShader = VS_Instance_Sat();
        PixelShader = PS_Instance();
        Targets = TG_Ui;
        CullMode = NONE;
        DepthTest = false;
        DepthWrite = false;
        ColorWriteMask = 7;
        BlendEnable = true;
        SrcBlend = SRC_ALPHA;
        DestBlend = INV_SRC_ALPHA;
    }
}
#line 37
#endif
