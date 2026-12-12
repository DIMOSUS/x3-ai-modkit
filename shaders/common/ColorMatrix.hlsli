// ColorMatrix.hlsli - the material colour matrix (brightness and contrast, saturation, hue) of adeffects, effects,
// engine and planet_v

#pragma once

// Colour matrix for row vectors: brightness/contrast, then saturation (luminance weights 0.3086, 0.6094, 0.082),
// then a hue rotation about the grey axis. Depends on parameters only, so the compiler moves it to the preshader.
float4x4 ColorMatrix()
{
    float bc = g_Brightness * g_Contrast;
    float off = 0.5 - 0.5 * g_Contrast;
    float4x4 mBC = { bc, 0, 0, 0,
                     0, bc, 0, 0,
                     0, 0, bc, 0,
                     off, off, off, 1 };
    float s = g_Saturation;
    float rw = (1 - s) * 0.3086;
    float gw = (1 - s) * 0.6094;
    float bw = (1 - s) * 0.082;
    float4x4 mS = { rw + s, rw, rw, 0,
                    gw, gw + s, gw, 0,
                    bw, bw, bw + s, 0,
                    0, 0, 0, 1 };
    float a = radians(g_Hue);
    float c = cos(a);
    float t = (1 - c) / 3;
    float q = sin(a) * sqrt(1.0 / 3.0);
    float4x4 mH = { c + t, t - q, t + q, 0,
                    t + q, c + t, t - q, 0,
                    t - q, t + q, c + t, 0,
                    0, 0, 0, 1 };
    return mul(mul(mBC, mS), mH);
}
