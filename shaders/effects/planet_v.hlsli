// planet_v.hlsli - what planet_v.hlsl and planet_v_transparent.hlsl share.

#pragma once

// Planet surface material (also for the two-sided name planet_v2s: aliases.txt). All lighting is
// per vertex with ONE directional light (LightDir_Dir0) plus up to 8 point lights:
//   COLOR0 = point lights + sunColor * (g_MatDiffuseStrength * max(N.L, 0)
//          + g_MatSpecularStrength * pow(R.V, g_MatSpecularPower) * min(3 * max(N.L, 0), 1))
//   COLOR1.x = 1 - 3 * max(N.L, 0)         (night side factor, clamped by the hardware to 0..1)
// The pixel shader: result rgb = COLOR0 * ColorMatrix(diffuse texture) + light_map.rgb * COLOR1.x,
// alpha = diffuse.a * g_AlphaValue. The ColorMatrix (brightness/contrast, saturation, hue) is computed from the
// parameters only (common/ColorMatrix.hlsli). The light is scaled by C_X3_PLANET_LIGHT_SCALE (the prelude).
// Technique: DEFAULT only.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 15
#endif
#include "../common/LightPoint__VS_INPUT.hlsli"

struct VS_OUTPUT
{
    float4 Pos : POSITION;
    float3 Diffuse : COLOR0;
    float Night : COLOR1;
    float2 Tex : TEXCOORD0;
};

struct PS_INPUT
{
    float3 Diffuse : COLOR0;
    float Night : COLOR1;
    half2 Tex : TEXCOORD0_centroid;
};

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 33
frame
#line 33
#endif
{
#if X3_EFFECT
#line 35
    bool g_EnableFog;
#line 35
#endif
    float3 g_LightAmbientIntensity : AMBIENT;
    float3 LightDir_Dir0 : SUNDIRECTION0;
    float3 LightDir_Color0 : SUNCOLOR0;
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 41
instance
#line 41
#endif
{
    int g_nNumLightPoint : POINTLIGHTCOUNT;
    LightPoint g_LightPoint[8] : POINTLIGHTS;
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
    float g_Saturation : SATURATION;
    float g_Hue : HUE;
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 52
material
#line 52
#endif
{
    float g_EnableGlow;
    float g_MatSpecularStrength = 1;
    float g_MatSpecularPower : SPECULARPOWER = 10;
    float4x3 g_MatColor = {1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0};
    int t_SamplerAddressMode = 0;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
    float g_MatDiffuseStrength = 1;
    Texture2D t_LightMapTexture;
    float g_Brightness = 1;
    float g_Contrast = 1;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 67
SamplerState DiffuseTexSampler : SS_Material
{
    Texture = t_DiffuseTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 73
#endif

#if !X3_EFFECT
SamplerState LightMapTexSampler;
#else
#line 75
SamplerState LightMapTexSampler : SS_Material
{
    Texture = t_LightMapTexture;
    MinFilter = LINEAR;
    MagFilter = LINEAR;
    MipFilter = LINEAR;
};
#line 81
#endif

VS_OUTPUT VS_Default(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.Pos, 1);
    float2 uv = mul(float3(IN.Tex, 1), g_TexMatrix);
    float3 wpos = x3WorldPosition(pos);
    float3 N = x3WorldNormal(IN.Normal);
    float3 V = x3CameraPosition() - wpos;

    // vertex point lights: N.L times 1 / (c + l*d + q*d*d), each factor saturated
    float3 plights = 0;
    for (int i = 0; i < g_nNumLightPoint; i++)
    {
        float3 L = g_LightPoint[i].pos - wpos;
        float d2 = dot(L, L);
        float inv = rsqrt(d2);
        L *= inv;
        float att = saturate(1 / dot(g_LightPoint[i].atten.xyz, dst(d2, inv).xyz));
        plights += saturate(dot(N, L)) * x3LegacyColorForDraw(g_LightPoint[i].color) * att;
    }

    float NdL = dot(N, LightDir_Dir0);
    float rv = dot(reflect(-LightDir_Dir0, N), normalize(V));
    float4 l = lit(NdL, rv, g_MatSpecularPower);    // y = max(N.L, 0), z = pow(abs(max(R.V, 0)), power) if N.L > 0
    const float3 sun = x3LegacySunColor(LightDir_Color0, x3DisplayReferred());
    OUT.Diffuse = plights + sun * (l.y * g_MatDiffuseStrength + l.z * min(l.y * 3, 1) * g_MatSpecularStrength);
    const float sunCosine = any(sun > 0) ? l.y : 0;
    OUT.Night = 1 - 3 * sunCosine;
    OUT.Pos = x3ClipPosition(pos);
    OUT.Tex = uv;
    return OUT;
}

#include "../common/ColorMatrix.hlsli"

half4 PS_Default(PS_INPUT IN) : COLOR
{
    float3 lightmap = x3LegacyColorForDraw(t_LightMapTexture.Sample(LightMapTexSampler, IN.Tex).rgb);
    half4 diffuse = t_DiffuseTexture.Sample(DiffuseTexSampler, IN.Tex);
    float3 color = x3LegacyColorForDraw(mul(float4(diffuse.rgb, 1), ColorMatrix()).rgb);
    float3 reflectedLight = (IN.Diffuse * C_X3_PLANET_LIGHT_SCALE) * color;
    return half4(reflectedLight + lightmap * (IN.Night * x3EmissiveScale()), diffuse.a * g_AlphaValue);
}

// Preserve the night mask's range while carrying full linear light to the pixel shader.
VS_OUTPUT VS_Default_Sat(VS_INPUT IN)
{
    VS_OUTPUT OUT = VS_Default(IN);
    OUT.Night = saturate(OUT.Night);
    return OUT;
}
