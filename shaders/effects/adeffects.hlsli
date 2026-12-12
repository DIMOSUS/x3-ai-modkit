// adeffects.hlsli - what adeffects.hlsl and adeffects_transparent.hlsl share.

#pragma once

// Advertisement / additive overlay material: the diffuse texture's rgb goes through the colour matrix (brightness and
// contrast, saturation, hue: common/ColorMatrix.hlsli) and is written with a constant alpha of 0.4.
// Separate alpha blend (ONE / ONE for alpha); the other states are the material's g_* parameters.
// The vertex shader applies g_TexMatrix to the texture coordinate. g_MatColor and g_MatQualityColor are declared for
// the game's materials; no shader of this effect reads them.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 9
#endif
#include "../common/VS_INPUT.hlsli"

#include "../common/VS_OUTPUT.hlsli"

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 14
frame
#line 14
#endif
{
#if X3_EFFECT
#line 16
    bool g_EnableFog;
#line 16
#endif
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 19
instance
#line 19
#endif
{
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
    float g_Saturation : SATURATION;
    float g_Hue : HUE;
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 28
material
#line 28
#endif
{
    float g_EnableGlow;
    float4x3 g_MatColor = {1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0};
    int t_SamplerAddressMode = 0;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
    float g_Brightness = 1;
    float g_Contrast = 1;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 39
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 45
#endif

#include "../common/VS_DEFAULT.hlsli"

#include "../common/ColorMatrix.hlsli"

half4 PS_DEFAULT(half2 Tex : TEXCOORD0) : COLOR
{
    half3 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex).rgb;
    float3 emission = x3LegacyColorForDraw(mul(float4(c, 1), ColorMatrix()).rgb);
#ifdef X3_BLEND_EMISSION
    x3PixelEmission = emission;
#else
    emission *= x3EmissiveScale();
#endif
    return half4(emission, 0.4);
}
