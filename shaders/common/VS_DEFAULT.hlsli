// VS_DEFAULT.hlsli - the vertex shader of adeffects, nebula and nebulafog

#pragma once

VS_OUTPUT VS_DEFAULT(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.Pos = x3ClipPosition(IN.Pos);
    OUT.Tex = float3(mul(float3(IN.Tex, 1), g_TexMatrix), 0);
    return OUT;
}
