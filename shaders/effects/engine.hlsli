// engine.hlsli - the code of engine_transparent.hlsl (engine draws blended only: there is no opaque engine.hlsl).

#pragma once

// Engine exhaust / thruster glow. The shaders are those of effects.hlsli (see there): DEFAULT / INSTANCE draw the
// diffuse texture through the colour matrix (brightness and contrast, saturation, hue: common/ColorMatrix.hlsli), rgb
// scaled by g_AlphaValue and distance fog (factor passed in COLOR0.x), alpha = texture alpha; INSTANCE_BULLETS draws
// instanced quads with rgb = texture * vertex colour alpha.
// The difference to effects is only in the render states: no separate alpha blend (SeparateAlphaBlendEnable = 0).
// g_MatColor and g_MatQualityColor are declared for the game's materials; no shader of this effect reads them.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 11
#endif
#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 12
frame
#line 12
#endif
{
#if X3_EFFECT
#line 14
    bool g_EnableFog;
#line 14
#endif
#if X3_EFFECT
#line 15
    float2 g_FogClip = {1, 0};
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
    float g_Saturation : SATURATION;
    float g_Hue : HUE;
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 27
material
#line 27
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
#line 38
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 44
#endif

#include "../common/ColorMatrix.hlsli"

#include "../common/VS_INPUT.hlsli"

#include "../common/VS_OUTPUT__VS_INSTANCE_BULLETS_Sat.hlsli"
