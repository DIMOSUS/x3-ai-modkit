// stardust.hlsl - star dust / space dust particle points. Diffuse texture modulated: rgb unchanged, alpha scaled by the
// vertex colour alpha; alpha blend (SRCALPHA / INVSRCALPHA), no depth write, no culling.
// Depth test: the dust camera draws after the scene camera, so the streaks test the depth of the scene view they are
// drawn over (LessEqual; the dust camera's depth terms are the scene camera's) and never cover a nearer hull, such as
// the player's own ship in the external and chase views.
// Texture sampler is trilinear with clamped addressing.
// One technique, INSTANCE_NODES: the stardust nodes are kept nodes, drawn only as instance batches (one batch from
// one node); VS_INSTANCE transforms the instanced vertices by g_mViewProjection (their positions are in world space).
// The texture matrix and g_AlphaValue are declared but not used.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 11
#endif
struct VS_INPUT
{
    float3 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float4 Color : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos : POSITION;
    float4 Color : COLOR0;
    float3 Tex : TEXCOORD0;     // z is always 0
};

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 26
frame
#line 26
#endif
{
#if X3_EFFECT
#line 28
    bool g_EnableFog;
#line 28
#endif
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 31
instance
#line 31
#endif
{
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 38
material
#line 38
#endif
{
    float g_EnableGlow;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 45
SamplerState DiffuseTexSampler : SS_LinearClamp
{
    Texture = t_DiffuseTexture;
    MaxAnisotropy = t_SamplerMaxAnisotropy;
    MaxMipLevel = 0;
};
#line 50
#endif

VS_OUTPUT VS_INSTANCE(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.Pos = x3ClipFromWorld(IN.Pos);
    OUT.Tex = float3(IN.Tex, 0);
    OUT.Color = IN.Color;
    return OUT;
}

float4 PS_Common(float4 Color : COLOR0, float3 Tex : TEXCOORD0) : COLOR
{
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    return float4(x3LegacyColorForDraw(c.rgb), c.a * Color.a * 0.25);
}

float4 PS_INSTANCE(float4 Color : COLOR0, float3 Tex : TEXCOORD0, float4 position : SV_Position) : COLOR
{
    x3SetPixelFog(position);
    return PS_Common(Color, Tex);
}

// VS_INSTANCE with its COLOR outputs saturated, as the original vs_1_1/ps_1_1 pair clamped them between the stages
VS_OUTPUT VS_INSTANCE_Sat(VS_INPUT IN)
{
    VS_OUTPUT OUT = VS_INSTANCE(IN);
    OUT.Color = saturate(OUT.Color);
    return OUT;
}

#include "../common/x3_instance_nodes.hlsli"

// INSTANCE drawn as GPU instances: a body group's vertices once per node, the node's matrix, alpha and UV
// animation per instance - the merged vertex VS_INSTANCE read, made in the shader
VS_OUTPUT VS_INSTANCE_NODES_Sat(VS_INPUT_NODES IN)
{
    VS_INPUT v;
    v.Pos = x3InstanceWorld(IN);
    v.Tex = x3InstanceUv(IN);
    v.Color = IN.Color;
    return VS_INSTANCE_Sat(v);
}

#if X3_EFFECT
technique INSTANCE_NODES
{
    pass P0
    {
        VertexShader = VS_INSTANCE_NODES_Sat();
        PixelShader = PS_INSTANCE();
        Targets = TG_SceneBlend;
        CullMode = NONE;
        DepthTest = true;
        DepthWrite = false;
        ColorWriteMask = 7;
        BlendEnable = true;
        SrcBlend = SRC_ALPHA;
        DestBlend = INV_SRC_ALPHA;
    }
}
#endif
