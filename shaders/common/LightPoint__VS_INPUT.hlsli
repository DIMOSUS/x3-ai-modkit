// LightPoint__VS_INPUT.hlsli - the point light and the vertex input of moon and planet_v

#pragma once

struct LightPoint
{
    float3 pos;
    float3 color;
    float4 atten;           // constant, linear, quadratic
};

// ---------------------------------------------------------------------------------------------------------------
struct VS_INPUT
{
    float3 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float3 Normal : NORMAL;
};
