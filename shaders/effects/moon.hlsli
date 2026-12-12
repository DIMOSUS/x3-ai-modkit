// moon.hlsli - what moon.hlsl and moon_transparent.hlsl share.

#pragma once

// Moon / planet-without-atmosphere material. All lighting is done per vertex with ONE directional light
// (LightDir_Dir0) plus up to 8 point lights; the pixel shader only combines the results with the textures:
//   COLOR0 = point lights + sunColor * max(N.L, 0)            (diffuse)
//   COLOR1 = sunColor * 0.2 * specular(R.V, linear) * saturate(3 N.L) (specular, multiplied by the specular map .x)
//   TEXCOORD2.x = saturate(1 - 3 N.L)                        (night side factor: the light map is added scaled by it)
// Albedo = lerp(diffuse texture, detail texture (UV * 3), p_DetailMapBlendWeight).
// Result rgb = (COLOR0 + COLOR1 * spec_map.x) * albedo + light_map.rgb * night; alpha = diffuse.a * g_AlphaValue.
// The light is scaled by C_X3_PLANET_LIGHT_SCALE (the prelude). Technique: DEFAULT only.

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
    float3 Specular : COLOR1;
    float2 Tex : TEXCOORD0;
    float2 Tex2 : TEXCOORD1;                // 3 * UV (detail)
    float Night : TEXCOORD2;
};

struct PS_INPUT
{
    float3 Diffuse : COLOR0;
    float3 Specular : COLOR1;
    half2 Tex : TEXCOORD0_centroid;
    half2 Tex2 : TEXCOORD1;
    half Night : TEXCOORD2;
};

#if !X3_EFFECT
static const int g_CullMode = 2;
#else
#line 37
selection int g_CullMode = BACK : [NONE = 0, BACK = 2];
#line 37
#endif

#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 39
frame
#line 39
#endif
{
#if X3_EFFECT
#line 41
    bool g_EnableFog;
#line 41
#endif
    float3 g_LightAmbientIntensity : AMBIENT;
    float3 LightDir_Dir0 : SUNDIRECTION0;
    float3 LightDir_Color0 : SUNCOLOR0;
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 47
instance
#line 47
#endif
{
    int g_nNumLightPoint : POINTLIGHTCOUNT;
    LightPoint g_LightPoint[8] : POINTLIGHTS;
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
    float p_DetailMapBlendWeight;
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 57
material
#line 57
#endif
{
    float g_EnableGlow;
    float4 g_MatEmissiveColor : EMISSIVE;
    int t_FilterTypeDiffuse = 1;
    int t_MinFilterTypeDiffuse = 1;
    int t_SamplerAddressMode = 0;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
    Texture2D t_SpecularTexture : SPECULAR;
    Texture2D t_LightMapTexture;
    Texture2D t_DetailTexture;
    float g_NormalDetailStr = 1;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 72
SamplerState DiffuseTexSampler : SS_Material { Texture = t_DiffuseTexture; };
#line 72
#endif

#if !X3_EFFECT
SamplerState SpecularTexSampler;
#else
#line 74
SamplerState SpecularTexSampler : SS_Material { Texture = t_SpecularTexture; };
#line 74
#endif

#if !X3_EFFECT
SamplerState LightMapTexSampler;
#else
#line 76
SamplerState LightMapTexSampler : SS_Material { Texture = t_LightMapTexture; };
#line 76
#endif

#if !X3_EFFECT
SamplerState DetailTexSampler;
#else
#line 78
SamplerState DetailTexSampler : SS_Material { Texture = t_DetailTexture; };
#line 78
#endif

VS_OUTPUT VS_Default(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.Pos, 1);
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
    float4 l = lit(NdL, rv, 1);             // y = max(N.L, 0), z = max(R.V, 0) if N.L > 0
    const float3 sun = x3LegacySunColor(LightDir_Color0, x3DisplayReferred());
    OUT.Diffuse = plights + sun * l.y;
    const float sunCosine = any(sun > 0) ? l.y : 0;
    OUT.Night = saturate(1 - 3 * sunCosine);
    OUT.Specular = sun * (l.z * saturate(l.y * 3) * 0.2);
    OUT.Pos = x3ClipPosition(pos);
    OUT.Tex = mul(float3(IN.Tex, 1), g_TexMatrix);
    OUT.Tex2 = OUT.Tex * 3;
    return OUT;
}

half4 PS_Default(PS_INPUT IN) : COLOR
{
    half spec = t_SpecularTexture.Sample(SpecularTexSampler, IN.Tex).x;
    float3 lightmap = x3LegacyColorForDraw(t_LightMapTexture.Sample(LightMapTexSampler, IN.Tex).rgb);
    float3 detail = x3LegacyColorForDraw(t_DetailTexture.Sample(DetailTexSampler, IN.Tex2).rgb);
    half4 diffuse = t_DiffuseTexture.Sample(DiffuseTexSampler, IN.Tex);
    float3 light = (IN.Specular * spec + IN.Diffuse) * C_X3_PLANET_LIGHT_SCALE;
    float3 albedo = lerp(x3LegacyColorForDraw(diffuse.rgb), detail, p_DetailMapBlendWeight);
    float3 rgb = light * albedo + lightmap * (IN.Night * x3EmissiveScale());
    return half4(rgb, diffuse.a * g_AlphaValue);
}

// The vertex shader the passes name: the light keeps its HDR range (no clamp between the stages).
VS_OUTPUT VS_Default_Sat(VS_INPUT IN)
{
    return VS_Default(IN);
}
