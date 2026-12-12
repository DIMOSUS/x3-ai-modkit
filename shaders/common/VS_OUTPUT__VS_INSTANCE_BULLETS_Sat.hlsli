// VS_OUTPUT__VS_INSTANCE_BULLETS_Sat.hlsli - the vertex and pixel shaders effects and engine share

#pragma once

struct VS_OUTPUT
{
    float4 Pos : POSITION;
    float3 Color : COLOR0;      // x = fog * g_AlphaValue, y = z = 0
    float2 Tex : TEXCOORD0;
};

// Fog fade: saturate(x - y * distance to the camera) * g_AlphaValue.
float FogAlpha(float3 wpos)
{
    [branch] if (g_EnableFog)
    {
        float3 V = x3CameraPosition() - wpos;
        return saturate(g_FogClip.x - g_FogClip.y * length(V)) * g_AlphaValue;
    }
    return g_AlphaValue;
}

VS_OUTPUT VS_DEFAULT(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.Pos, 1);
    OUT.Pos = x3ClipPosition(pos);
    OUT.Tex = mul(float3(IN.Tex, 1), g_TexMatrix);
    OUT.Color = float3(FogAlpha(x3WorldPosition(pos)), 0, 0);
    return OUT;
}

// Diffuse texture through the colour matrix, rgb scaled by the (fogged) alpha factor from the vertex shader;
// the output alpha is the texture alpha.
half4 PS_Body(float3 Color, half2 Tex)
{
    half4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex);
    half3 rgb = mul(float4(c.rgb, 1), ColorMatrix()).rgb;
    float3 emission = x3LegacyColorForDraw(rgb) * Color.x;
#ifdef X3_BLEND_EMISSION
    x3PixelEmission = emission;
#else
    emission *= x3EmissiveScale();
#endif
    return half4(emission, c.a);
}

half4 PS_DEFAULT(float3 Color : COLOR0, half2 Tex : TEXCOORD0, float4 position : SV_Position) : COLOR
{
    x3SetPixelFog(position);
    return PS_Body(Color, Tex);
}

struct VS_INPUT_BULLET
{
    float3 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float4 Color : COLOR0;
};

struct VS_OUTPUT_BULLET
{
    float4 Pos : POSITION;
    float4 Color : COLOR0;
    float3 Tex : TEXCOORD0;     // z is always 0
};

// Instanced bullets/tracers: world-space positions, per-vertex colour (alpha = brightness).
VS_OUTPUT_BULLET VS_INSTANCE_BULLETS(VS_INPUT_BULLET IN)
{
    VS_OUTPUT_BULLET OUT;
    OUT.Pos = x3ClipFromWorld(IN.Pos);
    OUT.Tex = float3(IN.Tex, 0);
    OUT.Color = IN.Color;
    return OUT;
}

float4 PS_INSTANCE_BULLETS(float4 Color : COLOR0, float3 Tex : TEXCOORD0, float4 position : SV_Position) : COLOR
{
    x3SetPixelFog(position);
    float4 c = t_DiffuseTexture.Sample(DiffuseTexSampler, Tex.xy);
    const float3 emission = x3LegacyColorForDraw(c.rgb) * Color.a;
    x3PixelEmission = emission;
    return float4(emission, c.a);
}

// VS_DEFAULT with its COLOR outputs saturated, as the original vs_2_0/ps_2_0 pair clamped them between the stages
VS_OUTPUT VS_DEFAULT_Sat(VS_INPUT IN)
{
    VS_OUTPUT OUT = VS_DEFAULT(IN);
    OUT.Color = saturate(OUT.Color);
    return OUT;
}

// VS_INSTANCE_BULLETS with its COLOR outputs saturated, as the original vs_1_1/ps_1_1 pair clamped them between the stages
VS_OUTPUT_BULLET VS_INSTANCE_BULLETS_Sat(VS_INPUT_BULLET IN)
{
    VS_OUTPUT_BULLET OUT = VS_INSTANCE_BULLETS(IN);
    OUT.Color = saturate(OUT.Color);
    return OUT;
}
