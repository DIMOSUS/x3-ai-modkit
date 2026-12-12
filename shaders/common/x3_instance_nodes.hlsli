#pragma once

// x3_instance_nodes.hlsli - the instance batches as GPU instances: a body
// group's vertices (stream 0: POSITION, TEXCOORD0 as the game's body points give them) drawn once per node of the
// batch, the node's values per instance (stream 1, src/particle/particle.cpp InstanceNodeRecord): the instance matrix's
// columns x, y, z (its rows' first three components and the translation), the vertex colour (the node's alpha), the
// UV animation's 3x2 matrix. The world position and the UV are computed as the original's CPU did for its merged
// vertices - the same operations in the same order, no contraction (precise) - so the vertex the INSTANCE shaders
// read is the same (an animated UV: in float, the original's double may round its last bit otherwise).

struct VS_INPUT_NODES
{
    float3 Pos : POSITION;
    float2 Tex : TEXCOORD0;
    float4 AxisX : NORMAL0;       // (_11, _21, _31, _41)
    float4 AxisY : TANGENT0;      // (_12, _22, _32, _42)
    float4 AxisZ : BINORMAL0;     // (_13, _23, _33, _43)
    float4 Color : COLOR0;        // the node's alpha (rgb 0)
    float4 UvMatrix : BLENDWEIGHT0; // the 16.16 UV transform's [0], [1], [4], [5] (identity: 1, 0, 0, 1)
    float2 UvOffset : PSIZE0;     // ... its [8], [9]
};

// (v, 1) * m as x3::math::vec3Transform: ((x * m1 + y * m2) + z * m3) + m4 per axis, in float
float3 x3InstanceWorld(VS_INPUT_NODES IN)
{
    precise float x = IN.Pos.x * IN.AxisX.x + IN.Pos.y * IN.AxisX.y + IN.Pos.z * IN.AxisX.z + IN.AxisX.w;
    precise float y = IN.Pos.x * IN.AxisY.x + IN.Pos.y * IN.AxisY.y + IN.Pos.z * IN.AxisY.z + IN.AxisY.w;
    precise float z = IN.Pos.x * IN.AxisZ.x + IN.Pos.y * IN.AxisZ.y + IN.Pos.z * IN.AxisZ.z + IN.AxisZ.w;
    return float3(x, y, z);
}

// the UV as the original's merge made it: u = [4] * v + [0] * u + [8], v = [1] * u + [5] * v + [9], in that order - in
// float (the original: double; no double in a shader - an optional device feature): an animated UV may differ in its
// last bit; the identity gives the vertex's own exactly
float2 x3InstanceUv(VS_INPUT_NODES IN)
{
    precise float u = IN.UvMatrix.z * IN.Tex.y + IN.UvMatrix.x * IN.Tex.x + IN.UvOffset.x;
    precise float v = IN.UvMatrix.y * IN.Tex.x + IN.UvMatrix.w * IN.Tex.y + IN.UvOffset.y;
    return float2(u, v);
}
