// effects.hlsli - the code of effects_transparent.hlsl (effects draws blended only: there is no opaque effects.hlsl).

#pragma once

// Generic additive effect sprites and meshes: explosions, flashes, shots.
// DEFAULT / INSTANCE: the diffuse texture goes through the colour matrix (brightness and contrast, saturation, hue:
//   common/ColorMatrix.hlsli), rgb is scaled by g_AlphaValue (faded by distance
//   fog when g_EnableFog is set; the factor travels in COLOR0.x), alpha is the texture alpha.
//   DEFAULT uses g_mWorldViewProjection and g_TexMatrix, INSTANCE uses g_mViewProjection on world-space instance
//   vertices and no texture matrix.
// INSTANCE_BULLETS: instanced bullets; rgb = texture * vertex colour alpha, alpha = texture alpha.
// Blend: separate alpha blend ONE / INVSRCCOLOR (DestBlendAlpha 4). g_MatColor and g_MatQualityColor are declared for
// the game's materials; no shader of this effect reads them.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 13
#endif
#if !X3_EFFECT
static const int g_CullMode = 2;
#else
#line 14
selection int g_CullMode = BACK : [NONE = 0, BACK = 2];
#line 14
#endif

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 16
frame
#line 16
#endif
{
#if X3_EFFECT
#line 18
    bool g_EnableFog;
#line 18
#endif
#if X3_EFFECT
#line 19
    float2 g_FogClip = {1, 0};
#line 19
#endif
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 22
instance
#line 22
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
#line 31
material
#line 31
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
#line 42
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 48
#endif

#include "../common/ColorMatrix.hlsli"

#include "../common/VS_INPUT.hlsli"

#include "../common/VS_OUTPUT__VS_INSTANCE_BULLETS_Sat.hlsli"
