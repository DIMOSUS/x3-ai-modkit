// planet_haze.hlsl - the atmosphere haze shell drawn over a planet (additive-ish blend, no depth write). The diffuse texture is a lookup
// ramp, not a picture: the vertex shader computes a Fresnel-like term F = max(1 - N.V, 0.1) and uses it as the
// U coordinate (V = 0.5) of three samples of the ramp, taken at F, F + 0.01 and F + 0.02 and averaged; the sum is
// multiplied by an intensity from the sun light
//   w = (2 * pow(R.V, 6) + 0.5 * N.L + 0.7) * min(4 * N.L, 1)      (N.L clamped to >= 0 by lit(), R.V = Phong highlight)
// Result rgb = (s0 + s1 + s2) / 3 * w, alpha = 0.05; the sun is scaled by C_X3_PLANET_LIGHT_SCALE (the prelude).
// Technique: DEFAULT only.

// ---------------------------------------------------------------------------------------------------------------
#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 15
#endif

struct VS_INPUT
{
    float3 Pos : POSITION;
    float3 Normal : NORMAL;
};

struct VS_OUTPUT
{
    float4 Pos : POSITION;
    float3 Intensity : TEXCOORD0;
    float3 Ramp0 : TEXCOORD1;               // (F, 0.5, 0)
    float3 Ramp1 : TEXCOORD2;               // (F + 0.01, 0.5, 0)
    float3 Ramp2 : TEXCOORD3;               // (F + 0.02, 0.5, 0)
};

struct PS_INPUT
{
    float3 Intensity : TEXCOORD0;
    float3 Ramp0 : TEXCOORD1;
    float3 Ramp1 : TEXCOORD2;
    float3 Ramp2 : TEXCOORD3;
};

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
    float3x2 g_TexMatrix : TEXMATRIX;
    float g_AlphaValue : ALPHA;
    float4 g_MatQualityColor : QUALITYCOLOR;   // FL: new parameter
}

#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 54
material
#line 54
#endif
{
    float g_EnableGlow;
    int t_SamplerMaxAnisotropy = 4;
    Texture2D t_DiffuseTexture : DIFFUSE;
}

#if !X3_EFFECT
SamplerState DiffuseTexSampler;
#else
#line 61
SamplerState DiffuseTexSampler : SS_LinearClamp
{
    Texture = t_DiffuseTexture;
    MaxAnisotropy = t_SamplerMaxAnisotropy;
    MaxMipLevel = 0;
};
#line 66
#endif

VS_OUTPUT VS_Default(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.Pos, 1);
    OUT.Pos = x3ClipPosition(pos);
    float3 wpos = x3WorldPosition(pos);
    float3 N = x3WorldNormal(IN.Normal);
    float3 V = normalize(x3CameraPosition() - wpos);
    float NdL = dot(N, LightDir_Dir0);
    float rv = dot(reflect(-LightDir_Dir0, N), V);
    float4 l = lit(NdL, rv, 6);             // y = max(N.L, 0), z = pow(abs(R.V), 6) for N.L > 0 and R.V > 0
    float F = max(1 - dot(N, V), 0.1);
    // SRC_COLOR squares the source RGB when blending, so apply the tint and light scale under the square root.
    const float3 sun = sqrt(max(0, x3LegacySunColor(LightDir_Color0, x3DisplayReferred()) * C_X3_PLANET_LIGHT_SCALE));
    OUT.Intensity = sun * ((l.z * 2 + l.y * 0.5 + 0.7) * min(l.y * 4, 1));
    OUT.Ramp0 = float3(F, 0.5, 0);
    OUT.Ramp1 = float3(F + 0.01, 0.5, 0);
    OUT.Ramp2 = float3(F + 0.02, 0.5, 0);
    return OUT;
}

// The atmosphere ramps carry authored RGB; the lighting and the sum are linear HDR.
float4 PS_Default(PS_INPUT IN) : COLOR
{
    float3 s0 = x3LegacyColorForDraw(t_DiffuseTexture.Sample(DiffuseTexSampler, IN.Ramp0.xy).rgb);
    float3 s1 = x3LegacyColorForDraw(t_DiffuseTexture.Sample(DiffuseTexSampler, IN.Ramp1.xy).rgb);
    float3 s2 = x3LegacyColorForDraw(t_DiffuseTexture.Sample(DiffuseTexSampler, IN.Ramp2.xy).rgb);
    float3 sum = s0 + s1 + s2;
    return float4(sum * (IN.Intensity / 3.0), 0.05);
}

#if X3_EFFECT
#line 98
technique DEFAULT
{
    pass P0
    {
        VertexShader = VS_Default();
        PixelShader = PS_Default();
        Targets = TG_SceneBlend;
        DepthWrite = false;
        BlendEnable = true;
        SrcBlend = SRC_COLOR;
        DestBlend = ONE;
        SeparateAlphaBlend = true;
        SrcBlendAlpha = ZERO;
        DestBlendAlpha = ZERO;
    }
}
#line 113
#endif
