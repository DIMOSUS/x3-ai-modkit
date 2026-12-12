// gui2d.hlsli - what gui2d.hlsl and gui2d_transparent.hlsl share.

#pragma once

// 2D GUI / HUD quad material.
// DEFAULT: vertex position goes through g_mWorldViewProjection, texture coordinate through g_TexMatrix; the pixel
//   shader outputs the diffuse texture with its alpha multiplied by g_AlphaValue. No depth, culling mode 1 (none),
//   separate alpha blend (one/one for alpha).
// INSTANCE: instanced quads, positions are already in clip space (w = 1, no matrix), vertex colour alpha scales
//   the texture alpha; plain alpha blending (SRCALPHA / INVSRCALPHA).

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 11
#endif
#include "../common/VS_INPUT.hlsli"

struct VS_INPUT_INST
{
    float3 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float4 Color : COLOR0;
};

#include "../common/VS_OUTPUT.hlsli"

struct VS_OUTPUT_INST
{
    float4 Pos : POSITION;
    float4 Color : COLOR0;
    float3 Tex : TEXCOORD0;
};

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 30
frame
#line 30
#endif
{
#if X3_EFFECT
#line 32
    bool g_EnableFog;
#line 32
#endif
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 35
instance
#line 35
#endif
{
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 42
material
#line 42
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
#line 50
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = POINT;
    MagFilter = POINT;
    MipFilter = NONE;
};
#line 56
#endif

VS_OUTPUT VS_Default(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.Pos = x3ClipPosition(IN.Pos);
    OUT.Tex = float3(mul(float3(IN.Tex, 1), g_TexMatrix), 0);
    return OUT;
}

VS_OUTPUT_INST VS_Instance(VS_INPUT_INST IN)
{
    VS_OUTPUT_INST OUT;
    OUT.Pos = float4(IN.Pos, 1);
    OUT.Tex = float3(IN.Tex, 0);
    OUT.Color = IN.Color;
    return OUT;
}

float4 PS_Default(float3 Tex : TEXCOORD0) : COLOR
{
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    return float4(x3LegacyColorForDraw(c.rgb), c.a * g_AlphaValue);
}

float4 PS_Instance(float4 Color : COLOR0, float3 Tex : TEXCOORD0) : COLOR
{
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    return float4(x3LegacyColorForDraw(c.rgb), c.a * Color.a);
}

// VS_Instance with its COLOR outputs saturated, as the original vs_1_1/ps_1_1 pair clamped them between the stages
VS_OUTPUT_INST VS_Instance_Sat(VS_INPUT_INST IN)
{
    VS_OUTPUT_INST OUT = VS_Instance(IN);
    OUT.Color = saturate(OUT.Color);
    return OUT;
}
