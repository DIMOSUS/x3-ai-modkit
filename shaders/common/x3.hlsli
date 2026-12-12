// x3.hlsli - the prelude of every effect (shaders/README.md): src/shader puts it before the effect's own text, so an
// effect does not include it. Compiled by DXC as SM 6.6. It defines the fixed frame and instance headers,
// the transform functions an effect uses instead of raw matrices, the loaders of the records, the shared samplers and
// states, the meshlet pools, the blend helper. Nothing here has a register: the front-end assigns them (x3Push gets b0).

#pragma once

static const float C_X3_EMISSIVE_SCALE = 4.0;
static const float C_X3_SKY_EXPOSURE_EV = 0.0;
static const float C_X3_PLANET_LIGHT_SCALE = 2.0; // incident light on planet and moon surfaces and atmospheres

// The working space is ACEScg. These D65/D60-adapted matrices match the OCIO CG configuration.
float3 x3Rec709ToWorking(float3 color)
{
	return mul(color, float3x3(0.61309743, 0.07019372, 0.02061559,
		0.33952314, 0.91635388, 0.10956977, 0.04737945, 0.01345240, 0.86981463));
}

// Legacy RGB assets use sRGB code values. Alpha, masks and linear render targets do not use this transfer.
float3 x3LegacyColorToLinear(float3 color)
{
	const float3 srgb = saturate(color);
	const float3 decoded = select(srgb <= 0.04045, srgb / 12.92, pow((srgb + 0.055) / 1.055, 2.4));
	return x3Rec709ToWorking(decoded + max(color - 1, 0)); // Preserve legacy emissive values above SDR white.
}

float3 x3EncodeSrgb(float3 color)
{
	const float3 positive = max(color, 0);
	return select(positive <= 0.0031308, positive * 12.92, 1.055 * pow(positive, 1.0 / 2.4) - 0.055);
}

float3 x3LinearToSrgb(float3 color)
{
	const float3 rec709 = mul(color, float3x3(1.70505095, -0.13025641, -0.02400336,
		-0.62179214, 1.14080477, -0.12896897, -0.08325887, -0.01054832, 1.15297234));
	return x3EncodeSrgb(rec709);
}

// The ACES 2.0 volumes of the OCIO CG configuration, built on the GPU once per device (x3_aces2.hlsli); their edge
// and shaper: x3_aces2_layout.h. The sector fog volume's depth cells: x3_sector_fog_layout.h.
#include "x3_aces2_layout.h"
#include "x3_sector_fog_layout.h"
float3 x3SampleAcesLut(uint index, SamplerState samplerState, float3 coord)
{
	Texture3D<float4> lut = ResourceDescriptorHeap[index];
	return lut.SampleLevel(samplerState, (saturate(coord) * (X3_ACES2_EDGE - 1) + 0.5) / X3_ACES2_EDGE, 0).rgb;
}

float3 x3AcesDisplay(float3 radiance, uint index, SamplerState samplerState)
{
	const float3 coord = log2(1 + max(radiance, 0) * X3_ACES2_SHAPER_SCALE) /
		log2(1 + X3_ACES2_HDR_MAX * X3_ACES2_SHAPER_SCALE);
	return x3SampleAcesLut(index, samplerState, coord);
}

float3 x3ExpandSkyColor(float3 srgb, uint index, SamplerState samplerState)
{
    return (index != 0 ? x3SampleAcesLut(index, samplerState, srgb) : x3LegacyColorToLinear(srgb)) * exp2(C_X3_SKY_EXPOSURE_EV);
}

// The alpha test's cut, one rule for every GBuffer writer (surface.hlsl, x3_opaque_effect.hlsli) and the ray queries
// (x3_ray_surface.hlsli x3RayHitOpaque), so the sun shadow of a grating matches its picture. A minified alpha map:
// the draw's own read at the sampled level, cut at 1/255 (the originals' alpha > 0). A magnified one (a texel larger
// than a pixel): the bilinear contour at 1/255 is a staircase of whole texels that no antialiasing smooths, so it is
// read with a cubic B-spline at level 0 and cut at 1/6 + 0.5/255 - on a straight edge the place of bilinear at 1/255
// (bars keep their width), the contour smooth. The cubic loads its 4x4 texels itself (wrap addressing): no sampler's
// filter (a point-filtered material) or address mode changes it, raster and rays read the same.
static const float C_X3_ALPHA_CUT = 1.0 / 255;
static const float C_X3_ALPHA_CUT_CUBIC = 1.0 / 6 + 0.5 / 255;

float x3AlphaCubic(Texture2D<float4> map, float2 uv, uint2 size)
{
	const float2 t = uv * float2(size) - 0.5, f = frac(t);
	const int2 base = int2(floor(t)) - 1, wrap = int2(size) - 1; // a power-of-two map only (x3AlphaMagnified)
	const float2 w0 = (1 - f) * (1 - f) * (1 - f) / 6, w1 = (4 - 6 * f * f + 3 * f * f * f) / 6, w3 = f * f * f / 6;
	const float2 w2 = 1 - w0 - w1 - w3;
	const float4 wx = float4(w0.x, w1.x, w2.x, w3.x), wy = float4(w0.y, w1.y, w2.y, w3.y);
	float a = 0;
	[unroll] for (int y = 0; y < 4; ++y)
	{
		const int ty = (base.y + y) & wrap.y; // (two's complement: -1 & (n - 1) = n - 1, the wrap)
		float row = 0;
		[unroll] for (int x = 0; x < 4; ++x)
			row += wx[x] * map.Load(int3((base.x + x) & wrap.x, ty, 0)).a;
		a += wy[y] * row;
	}
	return a;
}

// the raster's "magnified": a texel larger than a pixel along both screen axes (the derivatives of the map's uv), on a
// power-of-two map only (the ray records keep log2 sizes: a non-power-of-two map keeps the bilinear cut on both sides)
bool x3AlphaMagnified(float2 uvDx, float2 uvDy, uint2 size)
{
	const float2 dx = uvDx * float2(size), dy = uvDy * float2(size);
	return max(dot(dx, dx), dot(dy, dy)) < 1 && all((size & (size - 1)) == 0);
}

// what the alpha test clips by (kept when >= 0): magnified - the cubic times scale (the draw's instance and fog alpha),
// else alpha (the draw's own read, already scaled)
float x3AlphaTestValue(Texture2D<float4> map, float2 uv, uint2 size, bool magnified, float alpha, float scale)
{
	return magnified ? x3AlphaCubic(map, uv, size) * scale - C_X3_ALPHA_CUT_CUBIC : alpha - C_X3_ALPHA_CUT;
}

// SM6 blend record codes. Keep these values in sync with shader::BlendFactor in effect_desc.hpp.
static const uint X3_BLEND_ONE = 0;
static const uint X3_BLEND_ZERO = 1;
static const uint X3_BLEND_SRC_COLOR = 2;
static const uint X3_BLEND_INV_SRC_COLOR = 3;
static const uint X3_BLEND_SRC_ALPHA = 4;
static const uint X3_BLEND_INV_SRC_ALPHA = 5;
static const uint X3_BLEND_DEST_COLOR = 6;
static const uint X3_BLEND_INV_DEST_COLOR = 7;
static const uint X3_BLEND_DEST_ALPHA = 8;
static const uint X3_BLEND_INV_DEST_ALPHA = 9;
static const uint X3_BLEND_SRC_ALPHA_SAT = 10;
static const uint X3_BLEND_CONSTANT = 11;
static const uint X3_BLEND_INV_CONSTANT = 12;
static const uint X3_BLEND_BOTH_SRC_ALPHA = 13;
static const uint X3_BLEND_BOTH_INV_SRC_ALPHA = 14;
static const uint X3_BLEND_UNSPECIFIED = 15;

// Bilinear read of the RGBA16F scene for bloom. Clamp each of the 2x2 texels before filtering so a texel
// above 1 does not brighten its dark neighbours.
float4 x3SampleSaturated(Texture2D<float4> t, SamplerState s, float2 uv)
{
	float w, h;
	t.GetDimensions(w, h);
	const float2 f = frac(uv * float2(w, h) - 0.5);
	// (Gather's order: x (0, 1), y (1, 1), z (1, 0), w (0, 0) of the footprint)
	const float4 k = float4((1 - f.x) * f.y, f.x * f.y, f.x * (1 - f.y), (1 - f.x) * (1 - f.y));
	return float4(dot(saturate(t.GatherRed(s, uv)), k), dot(saturate(t.GatherGreen(s, uv)), k),
				  dot(saturate(t.GatherBlue(s, uv)), k), dot(saturate(t.GatherAlpha(s, uv)), k));
}

// The root constants of a draw or dispatch: where the generated entries find their records (descriptor heap indices
// of ByteAddressBuffers and byte offsets).
struct X3Push
{
	uint frameHeaderBuffer; // the renderer's frame header (X3FrameHeader: camera, suns, pools)
	uint frameHeaderOffset;
	uint frameBuffer; // this effect's frame record (its frame parameters, filled once per frame)
	uint frameOffset;
	uint instanceBuffer; // the common instance pool (X3InstanceHeader, 144 bytes each)
	uint instanceIndex;	 // the vertex path: the instance drawn
	uint materialBuffer; // the material pool
	uint materialOffset; // the vertex path: this draw's material record (the pool paths: the instance's)
	uint taskBase;		 // the meshlet and pool paths: this draw's first task in the frame's task list
	uint taskCount;
	uint cullBackFaces; // 1: the pipeline culls back faces - the shared meshlet entry may drop a whole meshlet by its
						// normal cone (x3MeshletBackfacing); a pass whose back faces the material culls
						// (BackFaceCull) asks the instance's material instead
	uint drawFlags; // draw flags: GPU task ranges and display-referred colour
};
ConstantBuffer<X3Push> x3Push;

static const uint X3_PUSH_TASK_RANGES = 1;
static const uint X3_PUSH_DISPLAY_REFERRED = 2;
static const uint X3_PUSH_MULTIPLY2X = 4;

bool x3DisplayReferred()
{
	return (x3Push.drawFlags & X3_PUSH_DISPLAY_REFERRED) != 0;
}

// the emission's gain: none for display-referred art (a pass without a draw's push says which: x3_ray_surface.hlsli)
float x3EmissiveScale(bool displayReferred)
{
	return displayReferred ? 1.0 : C_X3_EMISSIVE_SCALE;
}
float x3EmissiveScale()
{
	return x3EmissiveScale(x3DisplayReferred());
}

// Display-referred art retains its authored sRGB values for legacy composition after tone mapping.
float3 x3LegacyColorForDraw(float3 color, bool displayReferred = x3DisplayReferred())
{
	return select(displayReferred, color, x3LegacyColorToLinear(color));
}

// The legacy directional-light RGB values are lighting coefficients. Preserve their channel weights.
float3 x3LegacySunColor(float3 color, bool displayReferred = false)
{
	return select(displayReferred, color, x3Rec709ToWorking(max(color, 0)));
}

template <typename T> T x3LoadRecord(uint buffer, uint offset)
{
	ByteAddressBuffer records = ResourceDescriptorHeap[buffer];
	return records.Load<T>(offset);
}

// The renderer's frame header (src/gpu/scene_layout.hpp GpuFrame; one per frame and view for every effect).
// The world the shaders see is relative to the camera: positions are integer world units on the CPU, the camera's is
// subtracted before anything becomes a float.
struct X3FrameHeader
{
	float4x4 viewProjection; // camera-relative view rotation * projection
	int3	 cameraPosition; // world units
	float	 worldScale;	 // world units -> scene units
	float4	 sunDirection0;	 // xyz: towards the light - the suns of a draw without a node (X3_SUN_FRAME below)
	float4	 sunColor0;
	float4	 sunDirection1;
	float4	 sunColor1;
	float4	 frustum[6]; // camera-relative planes (xyz . p + w >= 0 inside)
	uint	 poolPosition, poolAttribute, poolMeshlet, poolMeshletVertex;
	uint	 poolMeshletTriangle, poolMesh, poolInstance, poolMaterial;
	uint	 tasks;			 // (instance, meshlet) pairs, uint2 each: the meshlet and pool paths' draw lists
	uint	 instanceLights; // the renderer's per-instance light lists
	uint	 instanceEffect; // the effects' own instance data (X3InstanceHeader::effectData, byte addressed)
	uint	 lights;		 // the light table: X3LightRecord per slot (X3InstanceHeader::suns), byte addressed
	float4x4 prevViewProjection; // the previous frame's
	int3	 prevCameraPosition;
	float	 prevWorldScale;	// the previous frame's worldScale (motion vectors across a scene-scale change)
	float4x4 invViewProjection; // the inverse of viewProjection: clip -> camera-relative world (x3WorldFromDepth)
	float4	 viewport;			// xy: the view's top-left pixel in its target, zw: 1 / its size in pixels
	int3	 tlasOrigin;		// the scene TLAS's space: relative to this integer world position (world units) ...
	float	 tlasScale;			// ... in these units per world unit (today the view's own camera and worldScale: no
								// scene TLAS exists yet; the TLAS build will set them for every view it serves)
	uint	 tlas;				// the scene TLAS: a ResourceDescriptorHeap index - always a valid one (noTlas: none)
	uint	 sunLights;			// the view's directional lights: slots of lights, as X3InstanceHeader::suns
	// the view's scene textures (ResourceDescriptorHeap indices, always valid Texture2Ds): the screen semantics
	// SCENEDEPTH, SCENENORMAL, MOTIONVECTORS, SHADOWMASK, VISIBILITY. Without one: a 1 x 1 white (depth far, shadow
	// mask lit) or black (normals, motion vectors) texture; VISIBILITY has no buffer yet - nothing may read it
	uint sceneDepth, sceneNormal, motionVectors, shadowMask;
	uint visibility;
	uint noTlas; // the renderer's empty TLAS (one inactive instance: every ray misses): tlas == noTlas - no scene TLAS
	// the camera's axes in the world (xyz: right, up, forward), this frame's and the previous one's: the instances' turns
	// to the view (x3TurnToView)
	float4 viewAxes[3];
	float4 prevViewAxes[3];
	// the camera's roll about its z (its cosine, sine), this frame's (xy) and the previous one's (zw): the roll turn
	// (X3_TURN_ROLL_VIEW_AXES)
	float4 viewRoll;
	float2 jitter; // raster offset in pixels, previous projection is unjittered
	uint sectorFogVolume;
	float sectorFogInvRange; // reciprocal radial extent in camera-relative scene units
	uint sectorFogSampler;
	float2 sectorFogTanHalfFov;
};

// The common instance header (GpuInstance, 144 bytes): one pool, one stride, for every pipeline and for culling on the
// GPU - the transform, the previous one, the mesh, the material, the flags. The effect's own instance parameters (its
// instance block: the node's alpha, colour correction, quality colour, UV matrix ... - what the game fills per draw)
// live in the effect-data pool (x3Frame.instanceEffect) at effectData (a range the renderer allocates with the
// instance).
static const uint C_X3_INSTANCE_BYTES = 144;
struct X3InstanceHeader
{
	float4 rotationScale[3];	 // rows: the node's axes * scale (xyz) - before its turn to the view (flags)
	float4 prevRotationScale[3]; // the previous frame's
	int3   position;			 // world units
	uint   meshId;
	int3   prevPosition;
	uint   materialIndex;	// the material record (16-byte blocks of the material pool)
	uint   flags;			// bits 0-2: the turn to the view (X3_TURN_*, x3TurnToView)
	uint   effectData;		// bytes into x3Frame.instanceEffect: the effect's own instance record
	uint   effectDataBytes; // its size
	uint   suns;			// the node's directional lights: slots of x3Frame.lights, dir0 low 16 bits, dir1 high
							// (X3_SUN_NONE: no light, colour 0; X3_SUN_FRAME: the frame header's)
};

static X3FrameHeader	x3Frame;
static X3InstanceHeader x3Instance;
static uint				x3InstanceIndex; // the instance the records were loaded for

// An instance's turn to the view (X3InstanceHeader::flags bits 0-2, x3/gpu/device.hpp ViewTurn): a sprite turned to
// the camera of the frame that draws it. m: the rows of the rotation-scale before the turn; origin: the instance's
// position relative to the camera; view: the camera's axes (rows: right, up, forward); roll: the camera's roll about
// its z (cosine, sine)
static const uint X3_TURN_MASK = 7;
static const uint X3_TURN_VIEW_AXES = 1;	  // then the view's axes: parallel to the screen
static const uint X3_TURN_FACE_EYE = 2;		  // then a frame whose z runs from the eye to the origin, its y the world's up
static const uint X3_TURN_ROLL_TO_EYE = 3;	  // first a roll about its own z to the view-plane direction of the origin
static const uint X3_TURN_ROLL_VIEW_AXES = 4; // then the camera's roll, then the view's axes
static const uint X3_TURN_AXIS_TO_EYE = 5;	  // about its own y: its z towards the eye's side of y, its x across both
float3x3 x3TurnToView(float3x3 m, uint turn, float3 origin, float3x3 view, float2 roll)
{
	if (turn == X3_TURN_VIEW_AXES)
		return mul(m, view);
	if (turn == X3_TURN_ROLL_VIEW_AXES)
		return mul(mul(m, float3x3(roll.x, roll.y, 0, -roll.y, roll.x, 0, 0, 0, 1)), view);
	if (turn == X3_TURN_AXIS_TO_EYE)
	{
		// its x the y axis across the line of sight (none where the line runs along y), its z the x across y; the x and
		// z rows each keep their own scale, the y row is kept
		const float3 a = m[1] / max(length(m[1]), 1e-30);
		const float3 across = cross(a, origin);
		const float3 side = dot(across, across) > 0 ? normalize(across) : float3(0, 0, 0);
		return float3x3(length(m[0]) * side, m[1], length(m[2]) * cross(side, a));
	}
	if (turn == X3_TURN_FACE_EYE)
	{
		// its y the world's up made normal to the line of sight (the view's x where the line runs along it)
		const float3 forward = dot(origin, origin) > 0 ? normalize(origin) : view[2];
		const float3 across = cross(float3(0, 1, 0), forward);
		const float3 side = dot(across, across) > 1e-12 ? normalize(across) : view[0];
		return mul(m, float3x3(side, cross(forward, side), forward));
	}
	if (turn == X3_TURN_ROLL_TO_EYE)
	{
		// the roll's cosine and sine: the origin's view x and y, normalised (none at the view's axis); the x and y rows
		// turned in their plane, each keeping its own scale
		const float2 v = float2(dot(origin, view[0]), dot(origin, view[1]));
		const float2 cs = dot(v, v) > 0 ? normalize(v) : float2(1, 0);
		const float	 l0 = length(m[0]), l1 = length(m[1]);
		const float3 a = m[0] / max(l0, 1e-30), b = m[1] / max(l1, 1e-30);
		return float3x3(l0 * (cs.x * a + cs.y * b), l1 * (cs.x * b - cs.y * a), m[2]);
	}
	return m;
}

void x3LoadHeaders(uint instance)
{
	x3InstanceIndex = instance;
	x3Frame = x3LoadRecord<X3FrameHeader>(x3Push.frameHeaderBuffer, x3Push.frameHeaderOffset);
	x3Instance = x3LoadRecord<X3InstanceHeader>(x3Push.instanceBuffer, instance * C_X3_INSTANCE_BYTES);
	const uint turn = x3Instance.flags & X3_TURN_MASK;
	if (turn != 0)
	{
		// the instance as every transform below reads it: turned by this frame's camera, the previous frame's rows by
		// the previous one's (motion vectors)
		float3x3 m = float3x3(x3Instance.rotationScale[0].xyz, x3Instance.rotationScale[1].xyz,
							  x3Instance.rotationScale[2].xyz);
		m = x3TurnToView(m, turn, float3(x3Instance.position - x3Frame.cameraPosition),
						 float3x3(x3Frame.viewAxes[0].xyz, x3Frame.viewAxes[1].xyz, x3Frame.viewAxes[2].xyz),
						 x3Frame.viewRoll.xy);
		float3x3 p = float3x3(x3Instance.prevRotationScale[0].xyz, x3Instance.prevRotationScale[1].xyz,
							  x3Instance.prevRotationScale[2].xyz);
		p = x3TurnToView(p, turn, float3(x3Instance.prevPosition - x3Frame.prevCameraPosition),
						 float3x3(x3Frame.prevViewAxes[0].xyz, x3Frame.prevViewAxes[1].xyz, x3Frame.prevViewAxes[2].xyz),
						 x3Frame.viewRoll.zw);
		[unroll] for (uint i = 0; i < 3; ++i)
		{
			x3Instance.rotationScale[i].xyz = m[i];
			x3Instance.prevRotationScale[i].xyz = p[i];
		}
	}
}
// the effect's loader (the headers, then its own records into its parameters): the front-end writes it after the
// effect's code; an entry the author writes himself (a mesh, amplification or compute shader) calls it first
void x3LoadRecords(uint x3Index, bool x3ByInstance);

// ---------------------------------------------------------------------------------------------------- transforms
// The way an effect places its geometry (never the raw matrices): positions relative to the camera, the instance's
// integer position minus the camera's first, so a float never holds a large world coordinate.

float3x3 x3InstanceRotationScale()
{
	return float3x3(x3Instance.rotationScale[0].xyz, x3Instance.rotationScale[1].xyz, x3Instance.rotationScale[2].xyz);
}
// an object-space point in the camera-relative world
float3 x3WorldPosition(float3 objectPos)
{
	return mul(objectPos, x3InstanceRotationScale()) +
		   float3(x3Instance.position - x3Frame.cameraPosition) * x3Frame.worldScale;
}
float3 x3WorldPosition(float4 objectPos) // w = 1
{
	return x3WorldPosition(objectPos.xyz);
}
// the same point a frame ago (motion vectors)
float3 x3PrevWorldPosition(float3 objectPos)
{
	const float3x3 r = float3x3(x3Instance.prevRotationScale[0].xyz, x3Instance.prevRotationScale[1].xyz,
								x3Instance.prevRotationScale[2].xyz);
	return mul(objectPos, r) +
		   float3(x3Instance.prevPosition - x3Frame.prevCameraPosition) * x3Frame.prevWorldScale;
}
// clip space
float4 x3ClipFromWorld(float3 worldPos)
{
	return mul(float4(worldPos, 1), x3Frame.viewProjection);
}
float4 x3ClipFromWorld(float4 worldPos)
{
	return mul(worldPos, x3Frame.viewProjection);
}
float4 x3ClipPosition(float3 objectPos)
{
	return x3ClipFromWorld(x3WorldPosition(objectPos));
}
float4 x3ClipPosition(float4 objectPos) // w = 1
{
	return x3ClipFromWorld(x3WorldPosition(objectPos.xyz));
}
float4 x3PrevClipPosition(float3 objectPos)
{
	return mul(float4(x3PrevWorldPosition(objectPos), 1), x3Frame.prevViewProjection);
}
// the instance's rotation alone: the rows of the rotation-scale are the node's axes times the scale of each axis
// (size * scale[i] * sceneScale), so normalising them takes the scale out
float3x3 x3InstanceRotation()
{
	const float3x3 m = x3InstanceRotationScale();
	// (a zero scale on an axis leaves that row zero instead of NaN)
	return float3x3(m[0] * rsqrt(max(dot(m[0], m[0]), 1e-30)), m[1] * rsqrt(max(dot(m[1], m[1]), 1e-30)),
					m[2] * rsqrt(max(dot(m[2], m[2]), 1e-30)));
}
// a normal into the world: rotated only, unit length kept - what D3D9's g_mWorldIT gave (material.cpp setMatrices:
// the inverse transpose of m_worldBasisMatrix, which camera.cpp buildWorldNodeMatrices fills with the pure rotation)
float3 x3WorldNormal(float3 n)
{
	return mul(n, x3InstanceRotation());
}
// a tangent or binormal into the world: the same rotation (the effects sent them through g_mWorldIT too)
float3 x3WorldTangent(float3 t)
{
	return mul(t, x3InstanceRotation());
}
// the camera in the camera-relative world
float3 x3CameraPosition()
{
	return float3(0, 0, 0);
}
// the instance's world matrix in the camera-relative world (row vectors), and the previous frame's
float4x4 x3InstanceWorld()
{
	const float3 t = float3(x3Instance.position - x3Frame.cameraPosition) * x3Frame.worldScale;
	return float4x4(float4(x3Instance.rotationScale[0].xyz, 0), float4(x3Instance.rotationScale[1].xyz, 0),
					float4(x3Instance.rotationScale[2].xyz, 0), float4(t, 1));
}
float4x4 x3InstancePrevWorld()
{
	const float3 t = float3(x3Instance.prevPosition - x3Frame.prevCameraPosition) * x3Frame.worldScale;
	return float4x4(float4(x3Instance.prevRotationScale[0].xyz, 0), float4(x3Instance.prevRotationScale[1].xyz, 0),
					float4(x3Instance.prevRotationScale[2].xyz, 0), float4(t, 1));
}
// WORLDINVERSETRANSPOSE as a matrix (declared by semantic): D3D9's g_mWorldIT, the inverse transpose of the pure
// rotation - the rotation itself, the last row (0, 0, 0, 1)
float4x4 x3InstanceWorldIT()
{
	const float3x3 r = x3InstanceRotation();
	return float4x4(float4(r[0], 0), float4(r[1], 0), float4(r[2], 0), float4(0, 0, 0, 1));
}

// The point lights of the instance (the renderer's per-instance light lists, x3Frame.instanceLights; up to 8):
// positions relative to the camera (stored as integer world units, the camera subtracted in integers like
// x3WorldPosition), colour, attenuation (constant, linear, quadratic)
// as stored: a light (48 bytes) and an instance's list (400 bytes, one per instance slot)
struct X3LightRecord
{
	int4   position; // xyz: world units (w unused)
	float4 color;	 // rgb
	float4 atten;	 // constant, linear, quadratic
};
struct X3InstanceLights
{
	uint		  count;
	uint3		  pad;
	X3LightRecord lights[8];
};
// the node's directional lights (SUNDIRECTION0/1, SUNCOLOR0/1): material.cpp setDirectionalLights gave each node the
// direction from the node to its light (the integer world positions' difference, normalised) and the light's colour -
// per node, not per frame. The table holds the lights' integer positions; the direction is made here from
// the instance's position, so a moving node or light changes one record only
static const uint X3_SUN_NONE = 0xffff;
static const uint X3_SUN_FRAME = 0xfffe;
uint x3SunSlot(uint i)
{
	return (x3Instance.suns >> (16 * i)) & 0xffff;
}
float3 x3SunTowards(uint i)
{
	const uint slot = x3SunSlot(i);
	if (slot >= X3_SUN_FRAME) // (none: the colour is 0, the direction only has to be a direction)
		return i == 0 ? x3Frame.sunDirection0.xyz : x3Frame.sunDirection1.xyz;
	const X3LightRecord l = x3LoadRecord<X3LightRecord>(x3Frame.lights, slot * 48);
	const float3		d = float3(l.position.xyz - x3Instance.position); // integers first, as the original
	const float			n = dot(d, d);
	return n > 0 ? d * rsqrt(n) : float3(0, 0, 0);
}
float3 x3SunColor(uint i)
{
	const uint slot = x3SunSlot(i);
	if (slot == X3_SUN_FRAME)
		return i == 0 ? x3Frame.sunColor0.xyz : x3Frame.sunColor1.xyz;
	if (slot == X3_SUN_NONE)
		return float3(0, 0, 0);
	return x3LoadRecord<X3LightRecord>(x3Frame.lights, slot * 48).color.rgb;
}

// as the effects use it
struct X3Light
{
	float3 position;
	float3 color;
	float4 atten;
};
uint x3InstanceLightCount()
{
	ByteAddressBuffer lights = ResourceDescriptorHeap[x3Frame.instanceLights];
	return min(lights.Load(x3InstanceIndex * 400), 8u);
}
X3Light x3InstanceLight(uint i)
{
	ByteAddressBuffer	lights = ResourceDescriptorHeap[x3Frame.instanceLights];
	const X3LightRecord r = lights.Load<X3LightRecord>(x3InstanceIndex * 400 + 16 + i * 48);
	X3Light				l;
	l.position = float3(r.position.xyz - x3Frame.cameraPosition) * x3Frame.worldScale;
	l.color = r.color.rgb;
	l.atten = r.atten;
	return l;
}

// ---------------------------------------------------------------------------------------------------- rays
// Inline ray tracing (RayQuery; no pipeline objects, no hit groups). Rays are made in the camera-relative world of the
// view, like everything else here; the scene TLAS has its own space (tlasOrigin, tlasScale - today the view's own, so
// the conversion is exactly the identity; the TLAS build will anchor it at the main view's camera): a ray goes into it
// through x3TlasRay, and its parameter t stays the same in both spaces (the direction is scaled with the origin).

// is there a scene TLAS? x3SceneTlas() is valid either way: without one it is the renderer's empty TLAS (rays miss)
bool x3HasSceneTlas()
{
	return x3Frame.tlas != x3Frame.noTlas;
}
// the scene's acceleration structure (the frame header's: uniform per draw - no NonUniformResourceIndex)
RaytracingAccelerationStructure x3SceneTlas()
{
	return ResourceDescriptorHeap[x3Frame.tlas];
}
// a point and a direction of the camera-relative world in the TLAS's space (integers first, as x3WorldPosition; the
// ratio of the scales is exactly 1 where they are equal)
float3 x3TlasFromWorld(float3 worldPos)
{
	return worldPos * (x3Frame.tlasScale / x3Frame.worldScale) +
		   float3(x3Frame.cameraPosition - x3Frame.tlasOrigin) * x3Frame.tlasScale;
}
float3 x3TlasDirection(float3 worldDir)
{
	return worldDir * (x3Frame.tlasScale / x3Frame.worldScale);
}
RayDesc x3TlasRay(RayDesc worldRay)
{
	RayDesc r = worldRay;
	r.Origin = x3TlasFromWorld(worldRay.Origin);
	r.Direction = x3TlasDirection(worldRay.Direction);
	return r;
}
// Reconstruct the camera-relative world point from SV_Position.xy at the pixel centre and depth (0 near, 1 far).
float3 x3WorldFromDepth(float2 pixel, float depth)
{
	const float2 ndc = (pixel - x3Frame.viewport.xy) * x3Frame.viewport.zw * float2(2, -2) + float2(-1, 1);
	const float4 h = mul(float4(ndc, depth, 1), x3Frame.invViewProjection);
	return h.xyz / h.w;
}
// the primary ray of a pixel: from the camera (the origin) through the pixel's point on the near plane, unit direction,
// camera-relative world (x3TlasRay for the TLAS)
RayDesc x3PixelRay(float2 pixel)
{
	RayDesc r;
	r.Origin = x3CameraPosition();
	r.Direction = normalize(x3WorldFromDepth(pixel, 0) - r.Origin);
	r.TMin = 0;
	r.TMax = 3.402823466e+38;
	return r;
}
// a ray's origin moved off the surface it starts on (p: a point on it, n: its geometric normal towards the side the ray
// leaves to): a few ulps of p's integer representation along n, a fixed offset near the origin where ulps vanish -
// Waechter and Binder, "A Fast and Robust Method for Avoiding Self-Intersection" (Ray Tracing Gems, ch. 6). For an exact
// point (a hit); a point reconstructed from depth carries the depth's error and needs a bias of its own on top
float3 x3OffsetRayOrigin(float3 p, float3 n)
{
	const float	 origin = 1.0 / 32.0, floatScale = 1.0 / 65536.0, intScale = 256.0;
	const int3	 o = int3(intScale * n);
	const float3 moved = asfloat(asint(p) + select(p < 0, -o, o));
	return select(abs(p) < origin, p + floatScale * n, moved);
}
// the view's directional lights (sunLights: X3_SUN_FRAME - the frame header's direction, X3_SUN_NONE - colour 0, else
// a slot of the light table) towards a camera-relative world point: per pixel, the light's integer position minus the
// camera's first (a screen pass has no node: x3SunTowards is the instance's)
uint x3ViewSunSlot(uint i)
{
	return (x3Frame.sunLights >> (16 * i)) & 0xffff;
}
float3 x3SunTowardsPoint(uint i, float3 worldPos)
{
	const uint slot = x3ViewSunSlot(i);
	if (slot >= X3_SUN_FRAME)
		return i == 0 ? x3Frame.sunDirection0.xyz : x3Frame.sunDirection1.xyz;
	const X3LightRecord l = x3LoadRecord<X3LightRecord>(x3Frame.lights, slot * 48);
	const float3		d = float3(l.position.xyz - x3Frame.cameraPosition) * x3Frame.worldScale - worldPos;
	const float			n = dot(d, d);
	return n > 0 ? d * rsqrt(n) : float3(0, 0, 0);
}
float3 x3ViewSunColor(uint i)
{
	const uint slot = x3ViewSunSlot(i);
	if (slot == X3_SUN_FRAME)
		return i == 0 ? x3Frame.sunColor0.xyz : x3Frame.sunColor1.xyz;
	if (slot == X3_SUN_NONE)
		return float3(0, 0, 0);
	return x3LoadRecord<X3LightRecord>(x3Frame.lights, slot * 48).color.rgb;
}

// The auto-constants every renderer frame provides (x3/shader/auto_constants.hpp; the renderer registers them by
// semantic). Declared here once; an effect that uses one has it in its own frame record. An effect may declare its own
// frame parameters as well (a provider in C++ + the declaration, nothing else).
#if !X3_EFFECT
cbuffer X3_frame_1 // the editor's view of the block
#else
#line 432
frame
#line 432
#endif
{
	Texture2D t_BlueNoise : BLUENOISE; // device-wide 64x64 RGBA noise tile
	float3	 g_Ambient : AMBIENT;
	float2	 g_FogClip : FOGCLIP = {1, 0}; // fog factor = saturate(x - y * distance to the camera)
	bool	 g_EnableFog : FOGENABLE;
	float2	 g_ViewportSize : VIEWPORTSIZE;		  // the render target's size in pixels
	float2	 g_ViewportSizeInv : VIEWPORTSIZEINV; // 1 / size
	float	 g_Time : TIME;						  // seconds of game time
	float4x4 g_mView : VIEW;					  // camera-relative
	float4x4 g_mProj : PROJECTION;
	float4x4 g_mViewInverse : VIEWINVERSE; // camera-relative (its translation is 0)
	// computed, not stored: the node's directional lights, towards the light (x3SunTowards: the light table and the
	// instance's position; a draw without a node: the frame header's)
	float3 g_SunDirection0 : SUNDIRECTION0;
	float3 g_SunColor0 : SUNCOLOR0;
	float3 g_SunDirection1 : SUNDIRECTION1;
	float3 g_SunColor1 : SUNCOLOR1;
}

// a point of the camera-relative world into view space (particles and other vertices the CPU writes itself: their
// positions are camera-relative floats - the CPU subtracts the camera in integer world units, like the instances). A
// macro, not a function: a prelude function naming g_mView would put VIEW into the frame record of every effect
#define x3ViewFromWorld(worldPos) mul(float4((worldPos), 1), g_mView).xyz

// the shared samplers (SS_Material, SS_LinearClamp ...): an effect samples with them by name
#include "x3_samplers.hlsli"
// the shared states (RS_Material, RS_Transparent ...) and the alpha-test selection
#include "x3_states.hlsli"
// the scene pools of the generated meshlet and pool-vertex entries
#include "x3_meshlets.hlsli"

// the first 32 bytes of a material record of an effect whose blend or alpha reference comes from the material
// (EffectDesc::materialHeader; docs/arch/dx12_prep.md, "Контракт данных сцены", section 5). The renderer fills all of
// it; the generated entries read only blendFactors and alphaRef - the other fields are the renderer's own (its
// material system's bookkeeping, its scene shader), never read by an effect
struct X3MaterialHeader
{
	uint effectId;	   // the renderer's
	uint techniquePass; // the renderer's
	uint flags;		   // the renderer's
	uint blendFactors; // color source/destination in bits 0..7, alpha source/destination in 8..15, enable in bit 16
	uint samplerSet;   // the renderer's
	uint alphaRef;	   // read when the pass's AlphaRef names a material parameter: 0..255
	uint alphaSource;  // the renderer's
	uint pad;
};

// the pixel shader's two outputs of the one dual-source blend state: result = A + dst * B
struct X3BlendOut
{
	float4 a : SV_Target0;
	float4 b : SV_Target1;
};

// Emissive part of the pixel colour, set by the effect before the generated blend entry runs.
static float3 x3PixelEmission = 0;
static bool x3EmissionOnlyWhenAdditive = false;
static float3 x3PixelRadianceOffset = 0; // HDR source radiance above the colour used to compute the blend factors

// A linear term reserves depth resolution for kilometre-scale structures well beyond the camera.
static const float C_X3_FOG_LINEAR_DEPTH_SHARE = 0.25;
float x3FogRadialFraction(float layer)
{
	return layer * lerp(C_X3_FOG_LINEAR_DEPTH_SHARE, 1, layer);
}

float x3FogLayer(float radialFraction)
{
	const float r = saturate(radialFraction);
	const float a = C_X3_FOG_LINEAR_DEPTH_SHARE;
	return 2 * r / (a + sqrt(a * a + 4 * (1 - a) * r));
}

// Each voxel stores radiance and transmission integrated from the camera to a radial cell boundary.
float4 x3SampleSectorFog(uint volume, SamplerState smp, float2 uv, float radialFraction)
{
	Texture3D<float4> fog = ResourceDescriptorHeap[volume];
	const float layer = x3FogLayer(radialFraction) * X3_FOG_DEPTH_CELLS;
	return fog.SampleLevel(smp, float3(uv, (layer + 0.5) / (X3_FOG_DEPTH_CELLS + 1)), 0);
}

static float4 x3PixelFog = float4(0, 0, 0, 1);

void x3SetPixelFog(float4 position)
{
	[branch] if (x3Frame.sectorFogVolume != 0)
	{
		const float2 uv = (position.xy - x3Frame.viewport.xy) * x3Frame.viewport.zw;
		const float2 ndc = uv * float2(2, -2) + float2(-1, 1);
		// Inverse projection gives reciprocal clip W from this draw's raster depth, including its near/far variant.
		// The separate ray slopes keep translations baked into particle instance matrices out of the distance.
		const float reciprocalW = mul(float4(ndc, position.z, 1), x3Frame.invViewProjection).w;
		const float3 rayPerClipW = float3(ndc * x3Frame.sectorFogTanHalfFov, 1);
		const float fraction = length(rayPerClipW) * x3Frame.sectorFogInvRange / max(reciprocalW, 1e-12);
		SamplerState smp = SamplerDescriptorHeap[x3Frame.sectorFogSampler];
		x3PixelFog = x3SampleSectorFog(x3Frame.sectorFogVolume, smp, uv, fraction);
	}
}

// Factors expressible from source color alone. Destination color in the source factor is handled by x3Blend.
// A pass whose destination factor would require a nonlinear read of the target is rejected by the front end.
float4 x3BlendFactor(float factor, float4 s)
{
	float4 f = float4(1, 1, 1, 1);
	if (factor == X3_BLEND_ZERO)
		f = float4(0, 0, 0, 0);
	else if (factor == X3_BLEND_SRC_COLOR)
		f = s;
	else if (factor == X3_BLEND_INV_SRC_COLOR)
		f = 1 - s;
	else if (factor == X3_BLEND_SRC_ALPHA)
		f = s.aaaa;
	else if (factor == X3_BLEND_INV_SRC_ALPHA)
		f = 1 - s.aaaa;
	return f;
}

// Additive blending of source s with the native factors as the two
// outputs of result = A + dst * B: s * F(src) + dst * F(dst) for the colour, the same with the alpha factors for alpha.
// DESTCOLOR as the source factor: s * dst + dst * F = dst * (s + F) - all in B; INVDESTCOLOR: s * (1 - dst) + dst * F =
// s + dst * (F - s). Blending off: A = s, B = 0. The scene target is RGBA16F: B outside [0, 1] (DESTCOLOR + SRCCOLOR =
// 2x modulate) is kept as it is (an UNORM target would clamp it).
void x3Blend(float4 s, float enable, float src, float dst, float srcAlpha, float dstAlpha, out float4 a, out float4 b)
{
	// Evaluate blend factors on the original colour. The HDR gain applies to radiance, not coverage.
	const bool boost = !x3EmissionOnlyWhenAdditive || (enable != 0 && (dst == X3_BLEND_ONE || dst == X3_BLEND_INV_SRC_COLOR));
	const float3 source = s.rgb + x3PixelRadianceOffset + (boost ? x3PixelEmission * (x3EmissiveScale() - 1) : 0);
	a = s;
	a.rgb = source;
	b = float4(0, 0, 0, 0);
	if (enable != 0)
	{
		const float4 fs = x3BlendFactor(src, s), fd = x3BlendFactor(dst, s);
		const float4 fsa = x3BlendFactor(srcAlpha, s), fda = x3BlendFactor(dstAlpha, s);
		a.rgb = src == X3_BLEND_DEST_COLOR ? float3(0, 0, 0) : src == X3_BLEND_INV_DEST_COLOR ? source : source * fs.rgb;
		b.rgb = src == X3_BLEND_DEST_COLOR ? s.rgb + fd.rgb : src == X3_BLEND_INV_DEST_COLOR ? fd.rgb - s.rgb : fd.rgb;
		if (x3Push.drawFlags & X3_PUSH_MULTIPLY2X)
		{
			// The SDR pipeline multiplies A by destination colour, applying both terms before UNORM clamping.
			a.rgb = s.rgb;
			b.rgb = s.rgb;
		}
		a.a = srcAlpha == X3_BLEND_DEST_COLOR ? 0 : srcAlpha == X3_BLEND_INV_DEST_COLOR ? s.a : s.a * fsa.a;
		b.a = srcAlpha == X3_BLEND_DEST_COLOR ? s.a + fda.a : srcAlpha == X3_BLEND_INV_DEST_COLOR ? fda.a - s.a : fda.a;
	}
	// Destination already contains the foreground fog. For A + B * dst the source supplies only its missing share.
	a.rgb = a.rgb * x3PixelFog.a + (1 - b.rgb) * x3PixelFog.rgb;
}
