// VS_DEFAULT_Sat.hlsli - the vertex shader of particles and stardust, its colour outputs saturated

#pragma once

// VS_DEFAULT with its COLOR outputs saturated, as the original vs_1_1/ps_1_1 pair clamped them between the stages
VS_OUTPUT VS_DEFAULT_Sat(VS_INPUT IN)
{
    VS_OUTPUT OUT = VS_DEFAULT(IN);
    OUT.Color = saturate(OUT.Color);
    return OUT;
}
