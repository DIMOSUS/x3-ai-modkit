// effects_transparent.hlsl - effects blended (the material's factors, or the pass's own); the code is effects.hlsli.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 2
#endif
#define X3_BLEND_EMISSION
#include "effects.hlsli"
#include "../common/x3_instance_nodes.hlsli"

// INSTANCE_BULLETS drawn as GPU instances: a body group's vertices once per node, the node's matrix, alpha
// and UV animation per instance - the merged vertex VS_INSTANCE_BULLETS read, made in the shader
VS_OUTPUT_BULLET VS_INSTANCE_BULLETS_NODES_Sat(VS_INPUT_NODES IN)
{
    VS_INPUT_BULLET v;
    v.Pos = x3InstanceWorld(IN);
    v.Tex = x3InstanceUv(IN);
    v.Color = IN.Color;
    return VS_INSTANCE_BULLETS_Sat(v);
}

#if X3_EFFECT
#line 5
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT_Sat();
        PixelShader = PS_DEFAULT();
        RenderState = RS_Transparent;
        CullMode = g_CullMode;
        ColorWriteMask = 15;
        SeparateAlphaBlend = true;
        SrcBlendAlpha = ONE;
        DestBlendAlpha = INV_SRC_COLOR;
    }
}
#line 18
#endif

#if X3_EFFECT
technique INSTANCE_BULLETS_NODES
{
    pass P0
    {
        VertexShader = VS_INSTANCE_BULLETS_NODES_Sat();
        PixelShader = PS_INSTANCE_BULLETS();
        Targets = TG_SceneBlend;
        CullMode = NONE;
        DepthWrite = false;
        BlendEnable = true;
        SrcBlend = ONE;
        DestBlend = INV_SRC_COLOR;
    }
}
#endif
