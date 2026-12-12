// z_only.hlsl - the depth-only pre-pass effect: writes no colour (ColorWriteEnable = 0), only Z.
// Techniques: Z_Only_Alpha (samples the diffuse texture and alpha-tests it, AlphaFunc GREATEREQUAL ref 1,
// so cut-out geometry gets the right depth) and Z_Only_Fast (position only, no pixel shader).
// The alpha variant passes the texture coordinate through unchanged
// (g_TexMatrix is declared but not applied).

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 10
#endif
struct VS_INPUT_ALPHA
{
    float3 Pos : POSITION;
    float2 Tex : TEXCOORD0;
};

struct VS_OUTPUT_ALPHA
{
    float4 Pos : POSITION;
    float2 Tex : TEXCOORD0;
};

#if !X3_EFFECT
static const int g_CullMode = 2;
#else
#line 23
selection int g_CullMode = BACK : [NONE = 0, BACK = 2];
#line 23
#endif

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 25
frame
#line 25
#endif
{
#if X3_EFFECT
#line 27
    bool g_EnableFog;
#line 27
#endif
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 30
instance
#line 30
#endif
{
    float3x2 g_TexMatrix : TEXMATRIX;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 36
material
#line 36
#endif
{
    float g_EnableGlow;
    int t_SamplerAddressMode = 0;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 44
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = POINT;
    MagFilter = POINT;
    MipFilter = POINT;
};
#line 50
#endif

VS_OUTPUT_ALPHA VS_Alpha(VS_INPUT_ALPHA IN)
{
    VS_OUTPUT_ALPHA OUT;
    OUT.Pos = x3ClipPosition(IN.Pos);
    OUT.Tex = IN.Tex;
    return OUT;
}

float4 VS_Fast(float3 Pos : POSITION) : POSITION
{
    return x3ClipPosition(Pos);
}

float4 PS_Alpha(float2 Tex : TEXCOORD0) : COLOR
{
    return t_DiffuseTexture.Sample(DiffuseTexSampler, Tex);
}

#if X3_EFFECT
#line 70
technique Z_Only_Alpha
{
    pass P0
    {
        VertexShader = VS_Alpha();
        PixelShader = PS_Alpha();
        CullMode = g_CullMode;
        ColorWriteMask = 0;
        AlphaTest = true;
        AlphaRef = 1;
        BlendEnable = false;
    }
}
#line 82
#endif

#if X3_EFFECT
#line 84
technique Z_Only_Fast
{
    pass P0
    {
        VertexShader = VS_Fast();
        CullMode = g_CullMode;
        ColorWriteMask = 0;
        BlendEnable = false;
    }
}
#line 93
#endif
