// nebulafog.hlsl - the nebula fog layer. Same vertex shader as nebula (common/VS_DEFAULT.hlsli); the pixel shader
// scales the RGB (not the alpha) of the
// diffuse texture by g_AlphaValue, so the layer fades out with the ONE / INVSRCCOLOR blend (SrcBlend 2, DestBlend 4).
// No depth test or write, no culling. Trilinear sampler with clamped addressing.
// Drawn from the scene's pools (PoolVertices, the ordered path - VS_DEFAULT reads POSITION and TEXCOORD0 only):
// consecutive fog parts - the dust plates of any bodies - are one draw in the caller's order, each instance with its
// own transform, instance record and material (src/gpu/scene.cpp assembleTasks).

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 8
#endif
#include "../common/VS_INPUT.hlsli"

#include "../common/VS_OUTPUT.hlsli"

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 13
frame
#line 13
#endif
{
#if X3_EFFECT
#line 15
    bool g_EnableFog;
#line 15
#endif
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 18
instance
#line 18
#endif
{
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 25
material
#line 25
#endif
{
    float g_EnableGlow;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
    uint g_SkyInverseLut;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 32
SamplerState DiffuseTexSampler : SS_LinearClamp
{
    Texture = t_DiffuseTexture;
    MaxAnisotropy = t_SamplerMaxAnisotropy;
    MaxMipLevel = 0;
};
#line 37
#endif

#include "../common/VS_DEFAULT.hlsli"

float4 PS_DEFAULT(float3 Tex : TEXCOORD0) : COLOR
{
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    const float3 sky = (x3DisplayReferred() ? c.rgb : x3ExpandSkyColor(c.rgb, g_SkyInverseLut, SS_LinearClamp)) * g_AlphaValue;
    const float3 coverage = saturate(x3LegacyColorForDraw(c.rgb) * g_AlphaValue);
    x3PixelRadianceOffset = sky - coverage;
    return float4(coverage, c.a);
}

#if X3_EFFECT
#line 47
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_DEFAULT();
        PixelShader = PS_DEFAULT();
        Targets = TG_SceneBlend;
        CullMode = NONE;
        DepthTest = false;
        DepthWrite = false;
        ColorWriteMask = 7;
        BlendEnable = true;
        SrcBlend = ONE;
        DestBlend = INV_SRC_COLOR;
        PoolVertices = true;
    }
}
#line 62
#endif
