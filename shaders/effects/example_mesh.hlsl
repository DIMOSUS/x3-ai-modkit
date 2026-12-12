// example_mesh.hlsl - a pass with its own amplification and mesh shaders (the meshlet path: shaders/README.md).
// The entries are the functions as written, without arguments; each loads the records of its
// instance itself (x3LoadRecords(index, true): the renderer's headers, then this effect's instance tail). The mesh
// shader's vertices are the pixel entry's link: the pixel function's inputs in its order, the instance
// (nointerpolation uint : X3INSTANCE, whose records the pixel entry loads), SV_Position last. tests/shader draws it: one
// triangle over the whole target in g_Tint.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 7
#endif
#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 8
instance
#line 8
#endif
{
	float4 g_Tint = {1, 0.5, 0.25, 1};
}

struct ExamplePayload
{
	uint instance;
};

struct ExampleVertex
{
	float4				 color : COLOR0;
	nointerpolation uint instance : X3INSTANCE;
	float4				 position : SV_Position;
};

groupshared ExamplePayload s_Payload;

// one instance per group: a transparent tint draws nothing
[numthreads(1, 1, 1)]
void AS_Example(uint group : SV_GroupID)
{
	const uint instance = x3Push.instanceIndex + group;
	x3LoadRecords(instance, true);
	s_Payload.instance = instance;
	DispatchMesh(g_Tint.a > 0 ? 1 : 0, 1, 1, s_Payload);
}

// a triangle covering the target (clockwise on screen: a front face)
[outputtopology("triangle")]
[numthreads(3, 1, 1)]
void MS_Example(uint thread : SV_GroupThreadID, in payload ExamplePayload payload,
				out vertices ExampleVertex vertices[3], out indices uint3 triangles[1])
{
	x3LoadRecords(payload.instance, true);
	SetMeshOutputCounts(3, 1);
	const float2 corner = float2(thread == 2 ? 3 : -1, thread == 1 ? 3 : -1);
	vertices[thread].color = g_Tint;
	vertices[thread].instance = payload.instance;
	vertices[thread].position = float4(corner, 0.5, 1);
	if (thread == 0)
		triangles[0] = uint3(0, 1, 2);
}

float4 PS_Example(float4 color : COLOR0) : COLOR
{
	return color;
}

#if X3_EFFECT
#line 58
technique DEFAULT
{
	pass P0
	{
		AmplificationShader = AS_Example();
		MeshShader = MS_Example();
		PixelShader = PS_Example();
		Blend = NONE;
		Precache = false; // an example
	}
}
#line 68
#endif
