// example_compute.hlsl - a compute effect in the effect language (shaders/README.md). It fills a
// buffer with i * g_Scale (squared in the other variant); tests/shader runs it on the GPU and checks the values.

// the dispatch's own record (a "dispatch" block is the material record of a compute effect): values, and resources
// by name - read (Texture2D, StructuredBuffer<T>, ByteAddressBuffer ...) or written (RW...), no registers
#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 5
#endif
#if !X3_EFFECT
cbuffer X3_dispatch_1 // the editor's view of the block
#else
#line 6
dispatch
#line 6
#endif
{
	RWByteAddressBuffer o_Values; // written: one float per element
	uint				g_Count;
	float				g_Scale = 2;
}

// a variant is one line, as for the draw effects
#if !X3_EFFECT
static const bool g_Square = false;
#else
#line 14
selection bool g_Square = false : [false, true];
#line 14
#endif

[numthreads(64, 1, 1)]
void Fill(uint3 id : SV_DispatchThreadID, uniform bool square)
{
	if (id.x >= g_Count)
		return;
	float v = id.x * g_Scale;
	if (square)
		v *= v;
	o_Values.Store(id.x * 4, asuint(v));
}

#if X3_EFFECT
#line 27
technique Fill
{
	pass Main
	{
		ComputeShader = Fill(g_Square);
		Precache = false; // an example
	}
}
#line 34
#endif
