// nebula.hlsli - what nebula.hlsl and nebula_transparent.hlsl share.

#pragma once

// Nebula / sector background billboard. One technique, DEFAULT: position through g_mWorldViewProjection,
// texture coordinate through g_TexMatrix, output = diffuse texture with alpha * g_AlphaValue. Blending, depth and
// culling are all controlled by the g_* state parameters set by the engine. Trilinear sampler (filters = LINEAR).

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
    int t_SamplerAddressMode = 0;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
    uint g_SkyInverseLut;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 33
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 39
#endif

#include "../common/VS_DEFAULT.hlsli"

float4 PS_DEFAULT(float3 Tex : TEXCOORD0) : COLOR
{
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    const float3 sky = (x3DisplayReferred() ? c.rgb : x3ExpandSkyColor(c.rgb, g_SkyInverseLut, SS_LinearClamp));
#ifdef X3_BLEND_SKY_RADIANCE
    const float3 coverage = saturate(x3LegacyColorForDraw(c.rgb));
    x3PixelRadianceOffset = sky - coverage;
    return float4(coverage, c.a * g_AlphaValue);
#else
    return float4(sky, c.a * g_AlphaValue);
#endif
}
