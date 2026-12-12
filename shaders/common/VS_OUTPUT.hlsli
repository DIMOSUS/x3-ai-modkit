// VS_OUTPUT.hlsli - the vertex output of adeffects, gui2d, nebula and nebulafog

#pragma once

struct VS_OUTPUT
{
    float4 Pos : POSITION;
    float3 Tex : TEXCOORD0;     // z is always 0
};
