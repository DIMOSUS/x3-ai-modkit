// particles.hlsli - what particles.hlsl and particles_transparent.hlsl share.

#pragma once

// Camera-facing particle sprites. The vertex shader transforms the particle centre to view space, adds the
// per-vertex corner offset (TEXCOORD0) there, and projects with g_mProj, so sprites always face the camera.
// Pixel shader: rgb = texture * vertex colour; alpha = lerp(vertex alpha, texture alpha, g_TextureAlpha).
// Blending is set by the engine through g_* parameters; no depth write, no culling.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 9
#endif
struct VS_INPUT
{
    float3 Pos : POSITION;
    float2 Offset : TEXCOORD0;      // billboard corner offset in view space
    float2 Tex : TEXCOORD1;
    float4 Color : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos : POSITION;
    float4 Color : COLOR0;
    float3 Tex : TEXCOORD0;         // z is always 0
};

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
#if X3_EFFECT
#line 28
    float4x4 g_mProj : PROJECTION;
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
    int t_SamplerAddressMode = 0;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
    float g_TextureAlpha = 1;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 47
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 53
#endif

VS_OUTPUT VS_DEFAULT(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 vpos = float4(x3ViewFromWorld(IN.Pos), 1);
    vpos.xy += IN.Offset;
    OUT.Pos = mul(vpos, g_mProj);
    OUT.Tex = float3(IN.Tex, 0);
    OUT.Color = IN.Color;
    return OUT;
}

float4 PS_DEFAULT(float4 Color : COLOR0, float3 Tex : TEXCOORD0) : COLOR
{
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    // g_TextureAlpha selects between the vertex alpha (0) and the texture alpha (1)
    float a = Color.a * (1 - g_TextureAlpha) + c.a * g_TextureAlpha;
    const float3 color = x3LegacyColorForDraw(c.rgb) * x3LegacyColorForDraw(Color.rgb);
#ifdef X3_BLEND_EMISSION
    x3PixelEmission = color;
    x3EmissionOnlyWhenAdditive = true;
#endif
    return float4(color, a);
}

#include "../common/VS_DEFAULT_Sat.hlsli"
