// x3_meshlets.hlsli - the scene pools as the generated meshlet and pool-vertex entries read them (the prelude
// includes it). Layouts: docs/arch/dx12_prep.md, "Контракт данных сцены" sections 1-3, and the renderer's
// src/gpu/scene_layout.hpp (one u32 per meshlet triangle). The front-end builds, for every pass whose vertex
// function takes only what a pool vertex has (POSITION, TEXCOORD0, NORMAL, TANGENT, BINORMAL, COLOR0), an
// amplification entry (one task = instance x meshlet per thread, frustum culling of the meshlet's sphere) and a mesh
// entry (the meshlet's vertices through the effect's own vertex function, its triangles) - the author writes the vertex
// function once, the pass is drawn either way. Everything is an index into the descriptor heap (X3FrameHeader's
// pool* fields), passed in: these functions come before the records in the compiled text.

#pragma once

static const uint C_X3_TASKS_PER_GROUP = 32; // the amplification group: one task per thread
static const uint C_X3_MESHLET_VERTICES = 64;
static const uint C_X3_MESHLET_TRIANGLES = 124;
static const uint C_X3_POOL_VERTICES = C_X3_MESHLET_TRIANGLES * 3; // a pool-path draw: DrawInstanced(this, tasks)
static const uint C_X3_MESH_THREADS = 128; // the mesh group: a vertex and a triangle per thread

// what the amplification group hands to its mesh groups: the resolved instance and meshlet of each visible task
struct X3MeshletPayload
{
	uint2 tasks[C_X3_TASKS_PER_GROUP];
};

// The pools' records as stored (the renderer fills them; the generated gen/shaders/x3_shader_layouts.hpp has their C++
// twins with static_asserts - the one definition: shaders/README.md, "Записи рендера")

// a meshlet of the meshlet pool (32 bytes)
struct X3MeshletRecord
{
	uint   vertexOffset;   // first entry in the meshlet-vertex pool
	uint   triangleOffset; // first entry in the meshlet-triangle pool (u32 each)
	uint   counts;		   // vertex count | triangle count << 8
	uint   cone;		   // axis s8 x3 | cutoff s8 << 24 (mesh space)
	float4 sphere;		   // centre, radius (mesh space)
};
// a task of the frame's task list (8 bytes): the meshlet and pool paths' draw lists
struct X3TaskRecord
{
	uint instance;
	uint meshlet;
};
// a mesh of the mesh pool (48 bytes): its vertices and meshlets in the pools
struct X3MeshRecord
{
	uint   vertexBase;
	uint   vertexCount;
	uint   meshletBase;
	uint   meshletCount;
	float4 sphere;
	uint   nextLod; // 0xffffffff: none
	float  lodDistance;
	uint   flags; // bit 0: tangents
	uint   pad;
};
// a vertex of the attribute pool (32 bytes; its position: float3 in the position pool)
struct X3AttributeRecord
{
	float4 uv;		// TEXCOORD0: xy primary UVs, zw secondary UVs
	uint  normal;	// octahedral snorm16x2
	uint  tangent;	// octahedral snorm16x2
	uint  binormal; // octahedral snorm16x2
	uint  color;	// RGBA8
};

// a meshlet as the entries use it
struct X3Meshlet
{
	uint   vertexOffset;
	uint   triangleOffset;
	uint   vertexCount;
	uint   triangleCount;
	uint   cone; // axis s8 x3 | cutoff s8 << 24 (mesh space; meshoptimizer)
	float4 sphere;
};

X3Meshlet x3LoadMeshlet(uint pool, uint index)
{
	ByteAddressBuffer	  b = ResourceDescriptorHeap[pool];
	const X3MeshletRecord r = b.Load<X3MeshletRecord>(index * 32);
	X3Meshlet			  m;
	m.vertexOffset = r.vertexOffset;
	m.triangleOffset = r.triangleOffset;
	m.vertexCount = r.counts & 0xff;
	m.triangleCount = (r.counts >> 8) & 0xff;
	m.cone = r.cone;
	m.sphere = r.sphere;
	return m;
}

// Dense ordered draws carry task pairs. GPU opaque draws carry a header
// with their actual task/range counts, followed by sorted instance ranges.
uint x3DrawTaskCount(uint pool)
{
	if ((x3Push.drawFlags & X3_PUSH_TASK_RANGES) == 0)
		return x3Push.taskCount;
	ByteAddressBuffer b = ResourceDescriptorHeap[pool];
	return b.Load(x3Push.taskBase * 8 + 4);
}

uint2 x3LoadTask(uint pool, uint index)
{
	ByteAddressBuffer b = ResourceDescriptorHeap[pool];
	if ((x3Push.drawFlags & X3_PUSH_TASK_RANGES) == 0)
	{
		const X3TaskRecord t = b.Load<X3TaskRecord>(index * 8);
		return uint2(t.instance, t.meshlet);
	}
	const uint task = index - x3Push.taskBase;
	const uint base = x3Push.taskBase * 8 + 8;
	uint lo = 0, hi = b.Load(base - 8);
	[loop] while (lo + 1 < hi)
	{
		const uint mid = lo + (hi - lo) / 2;
		if (b.Load(base + mid * 16) <= task)
			lo = mid;
		else
			hi = mid;
	}
	const uint3 range = b.Load3(base + lo * 16);
	return uint2(range.y, range.z + task - range.x);
}

X3MeshRecord x3LoadMesh(uint pool, uint meshId)
{
	ByteAddressBuffer b = ResourceDescriptorHeap[pool];
	return b.Load<X3MeshRecord>(meshId * 48);
}

uint x3LoadMeshletVertexIndex(uint pool, X3Meshlet m, uint i)
{
	ByteAddressBuffer b = ResourceDescriptorHeap[pool];
	return b.Load((m.vertexOffset + i) * 4);
}

uint3 x3LoadMeshletTriangle(uint pool, X3Meshlet m, uint t)
{
	ByteAddressBuffer b = ResourceDescriptorHeap[pool];
	const uint		  packed = b.Load((m.triangleOffset + t) * 4);
	return uint3(packed & 0xff, (packed >> 8) & 0xff, (packed >> 16) & 0xff);
}

// a pool vertex: what the vertex function's input members are filled from, by semantic
struct X3PoolVertex
{
	float3 position; // POSITION
	float4 uv;		 // TEXCOORD0 (zw: the second UV set)
	float3 normal;	 // NORMAL
	float3 tangent;	 // TANGENT
	float3 binormal; // BINORMAL
	float4 color;	 // COLOR0
};

// octahedral snorm16x2; 0x80008000 (-32768, -32768: outside the encoder's range) is the zero vector - a vertex without
// a tangent frame (the game's generateTangents leaves zero vectors where the UVs are degenerate): the originals bent
// nothing there (n = nz * N), a decoded +z would bend every such pixel by the normal map
static const uint X3_OCTAHEDRAL_ZERO = 0x80008000u;
float3 x3UnpackOctahedral(uint packed)
{
	if (packed == X3_OCTAHEDRAL_ZERO)
		return float3(0, 0, 0);
	const float2 e = float2(int2(packed << 16, packed) >> 16) / 32767.0;
	float3		 n = float3(e, 1 - abs(e.x) - abs(e.y));
	const float	 t = saturate(-n.z);
	n.xy += float2(n.x >= 0 ? -t : t, n.y >= 0 ? -t : t);
	return normalize(n);
}

// vertex v of a mesh: x3PoolPosition (float3, 12 bytes), x3PoolAttribute (32 bytes)
X3PoolVertex x3LoadPoolVertex(uint positions, uint attributes, uint v)
{
	ByteAddressBuffer		p = ResourceDescriptorHeap[positions];
	ByteAddressBuffer		a = ResourceDescriptorHeap[attributes];
	const X3AttributeRecord r = a.Load<X3AttributeRecord>(v * 32);
	X3PoolVertex			o;
	o.position = asfloat(p.Load3(v * 12));
	o.uv = r.uv;
	o.normal = x3UnpackOctahedral(r.normal);
	o.tangent = x3UnpackOctahedral(r.tangent);
	o.binormal = x3UnpackOctahedral(r.binormal);
	o.color = float4(r.color & 0xff, (r.color >> 8) & 0xff, (r.color >> 16) & 0xff, r.color >> 24) / 255.0;
	return o;
}

// is a meshlet's sphere (mesh space) inside the frame's frustum? Its centre placed like a vertex (camera-relative),
// the radius scaled by the instance's largest axis, against the frame's planes (xyz . p + w >= 0 inside)
bool x3MeshletVisible(float4 sphere)
{
	const float3 centre = x3WorldPosition(sphere.xyz);
	const float	 scale = max(length(x3Instance.rotationScale[0].xyz),
							 max(length(x3Instance.rotationScale[1].xyz), length(x3Instance.rotationScale[2].xyz)));
	bool		 visible = true;
	[unroll] for (uint i = 0; i < 6; ++i)
		visible = visible && dot(x3Frame.frustum[i].xyz, centre) + x3Frame.frustum[i].w >= -sphere.w * scale;
	return visible;
}

// does every triangle of a meshlet face away from the camera? meshoptimizer's normal cone (s8 axis and cutoff, mesh
// space), the sphere form: dot(normalize(centre - camera), axis) >= cutoff + radius / distance. Only where back faces
// are culled (cull: the pipeline's x3Push.cullBackFaces, or the instance's material for a pass with BackFaceCull) and
// not for a mirrored instance (its winding is reversed on screen)
bool x3MeshletBackfacing(X3Meshlet m, bool cull)
{
	const int	   cutoff = int(m.cone) >> 24;
	const float3x3 rotationScale = x3InstanceRotationScale();
	if (!cull || cutoff >= 127 || determinant(rotationScale) <= 0)
		return false;
	// a non-uniform scale or a shear turns normals otherwise than the axis (the inverse transpose): no cone test then -
	// equal row lengths and orthogonal rows (a similarity) only
	const float3 lengths = float3(length(rotationScale[0]), length(rotationScale[1]), length(rotationScale[2]));
	if (max(lengths.x, max(lengths.y, lengths.z)) > 1.001 * min(lengths.x, min(lengths.y, lengths.z)))
		return false;
	const float tolerance = 0.001 * lengths.x * lengths.x;
	if (abs(dot(rotationScale[0], rotationScale[1])) > tolerance ||
		abs(dot(rotationScale[0], rotationScale[2])) > tolerance ||
		abs(dot(rotationScale[1], rotationScale[2])) > tolerance)
		return false;
	// the dequantised axis as meshoptimizer's cutoff margin assumes it (not normalised), turned by the rotation
	const float3 axisMesh = float3(int3(m.cone << 24, m.cone << 16, m.cone << 8) >> 24) / 127.0;
	const float3 axis = mul(axisMesh, x3InstanceRotation());
	const float3 centre = x3WorldPosition(m.sphere.xyz); // camera-relative: the camera is the origin
	const float	 scale = lengths.x;
	const float	 distance = length(centre);
	return distance > m.sphere.w * scale &&
		   dot(centre / distance, axis) >= float(cutoff) / 127.0 + m.sphere.w * scale / distance;
}

// ---------------------------------------------------------------------------------------------------- ray hits
// What a ray hit is in the scene's pools (shaders/README.md "Попадание"). A BLAS has one geometry per meshlet of its
// mesh - geometry i is the mesh's meshlet meshletBase + i, its primitives the meshlet's triangles in order - and a TLAS
// instance's InstanceID is the renderer's instance slot. The key is the same for rays and (later) the visibility
// buffer: the instance, the global meshlet, the triangle of the meshlet.
struct X3HitKey
{
	uint instance; // the instance slot (X3InstanceHeader in x3Frame.poolInstance)
	uint meshlet;  // global: an index of the meshlet pool
	uint meshletTriangle; // the triangle of the meshlet ("triangle" is an HLSL keyword)
};
// the key from a hit's ids (InstanceID, GeometryIndex, PrimitiveIndex): the instance's mesh gives the meshlet base
X3HitKey x3HitKey(uint instanceId, uint geometryIndex, uint primitiveIndex)
{
	const uint	 meshId = x3LoadRecord<X3InstanceHeader>(x3Frame.poolInstance, instanceId * C_X3_INSTANCE_BYTES).meshId;
	X3HitKey	 k;
	k.instance = instanceId;
	k.meshlet = x3LoadMesh(x3Frame.poolMesh, meshId).meshletBase + geometryIndex;
	k.meshletTriangle = primitiveIndex;
	return k;
}
// the key of a RayQuery's committed triangle hit (any RayQuery<flags>)
template <typename Query> X3HitKey x3CommittedHitKey(Query q)
{
	return x3HitKey(q.CommittedInstanceID(), q.CommittedGeometryIndex(), q.CommittedPrimitiveIndex());
}
// the key of its candidate triangle (the loop over non-opaque candidates)
template <typename Query> X3HitKey x3CandidateHitKey(Query q)
{
	return x3HitKey(q.CandidateInstanceID(), q.CandidateGeometryIndex(), q.CandidatePrimitiveIndex());
}

// the hit triangle as the pools hold it: the instance's header, the mesh, the three corners (mesh space, decoded as the
// generated mesh and pool entries decode them) and their pool vertex indices
struct X3HitTriangle
{
	X3InstanceHeader instance;
	X3MeshRecord	 mesh;
	X3PoolVertex	 corners[3];
	uint3			 vertices; // pool vertex indices (mesh.vertexBase + the meshlet's mesh-local index)
};
X3HitTriangle x3LoadHitTriangle(X3HitKey k)
{
	X3HitTriangle h;
	h.instance = x3LoadRecord<X3InstanceHeader>(x3Frame.poolInstance, k.instance * C_X3_INSTANCE_BYTES);
	h.mesh = x3LoadMesh(x3Frame.poolMesh, h.instance.meshId);
	const X3Meshlet m = x3LoadMeshlet(x3Frame.poolMeshlet, k.meshlet);
	const uint3		corners = x3LoadMeshletTriangle(x3Frame.poolMeshletTriangle, m, k.meshletTriangle);
	[unroll] for (uint i = 0; i < 3; ++i)
	{
		h.vertices[i] = h.mesh.vertexBase + x3LoadMeshletVertexIndex(x3Frame.poolMeshletVertex, m, corners[i]);
		h.corners[i] = x3LoadPoolVertex(x3Frame.poolPosition, x3Frame.poolAttribute, h.vertices[i]);
	}
	return h;
}
// a point of the hit instance's mesh in the camera-relative world (x3WorldPosition of that instance, not x3Instance)
float3 x3HitWorldPosition(X3HitTriangle h, float3 objectPos)
{
	const float3x3 r = float3x3(h.instance.rotationScale[0].xyz, h.instance.rotationScale[1].xyz,
								h.instance.rotationScale[2].xyz);
	return mul(objectPos, r) + float3(h.instance.position - x3Frame.cameraPosition) * x3Frame.worldScale;
}

// the barycentrics of a hit and their screen derivatives: the weights b of corners 1 and 2 (corner 0: 1 - b.x - b.y)
// where the ray meets the triangle's plane, and how they change to the neighbouring ray in x and in y
struct X3HitBarycentrics
{
	float2 b;
	float2 dx;
	float2 dy;
};
// a ray against the plane of p0 + e1 * b.x + e2 * b.y (Moeller-Trumbore without the inside test: the neighbours' rays
// may leave the triangle); false where the ray runs along the plane (|sin| of the angle below 1e-6: no intersection a
// float can hold)
bool x3RayPlaneBarycentrics(float3 p0, float3 e1, float3 e2, float3 origin, float3 dir, out float2 b)
{
	const float3 s = cross(dir, e2);
	const float	 det = dot(e1, s);
	const float3 q = origin - p0;
	b = float2(0, 0);
	if (!(abs(det) > 1e-6 * length(cross(e1, e2)) * length(dir)))
		return false;
	b = float2(dot(q, s), dot(dir, cross(q, e1))) / det;
	return all(isfinite(b));
}
// the corners, the ray and its differentials in one space (the camera-relative world: x3HitWorldPosition); the
// neighbours' rays are origin + dOrigin, dir + dDir (x3PixelRayDifferentials, x3RayConeDifferentials). Each of the
// three rays is intersected with the plane, so the derivatives are differences of exact intersections, not a linear
// estimate. A neighbour ray at a grazing angle (along the plane) gives a zero derivative, never inf or NaN
X3HitBarycentrics x3HitBarycentrics(float3 p0, float3 p1, float3 p2, float3 origin, float3 dir, float3 dOriginDx,
									float3 dOriginDy, float3 dDirDx, float3 dDirDy)
{
	const float3	  e1 = p1 - p0, e2 = p2 - p0;
	X3HitBarycentrics h;
	float2			  nx, ny;
	x3RayPlaneBarycentrics(p0, e1, e2, origin, dir, h.b);
	h.dx = x3RayPlaneBarycentrics(p0, e1, e2, origin + dOriginDx, dir + dDirDx, nx) ? nx - h.b : float2(0, 0);
	h.dy = x3RayPlaneBarycentrics(p0, e1, e2, origin + dOriginDy, dir + dDirDy, ny) ? ny - h.b : float2(0, 0);
	return h;
}
// the differentials of x3PixelRay(pixel) (unit direction from the camera through the near-plane point): the unit
// directions of the next pixel's rays in x and in y minus its own - the neighbours' rays exactly (x3HitBarycentrics:
// dir + dDir), the same scale as x3PixelRay's direction (a cone spread is length(dDirDx))
void x3PixelRayDifferentials(float2 pixel, out float3 dDirDx, out float3 dDirDy)
{
	const float3 dir = normalize(x3WorldFromDepth(pixel, 0) - x3CameraPosition());
	dDirDx = normalize(x3WorldFromDepth(pixel + float2(1, 0), 0) - x3CameraPosition()) - dir;
	dDirDy = normalize(x3WorldFromDepth(pixel + float2(0, 1), 0) - x3CameraPosition()) - dir;
}
// the differentials of a secondary ray from its ray cone (Akenine-Moeller et al., "Texture Level of Detail Strategies
// for Real-Time Ray Tracing", Ray Tracing Gems ch. 20): width at the origin and spread angle (radians a unit of t)
// along two directions perpendicular to the unit direction - isotropic, the footprint width + spread * t at the hit
void x3RayConeDifferentials(float3 dir, float width, float spread, out float3 dOriginDx, out float3 dOriginDy,
							out float3 dDirDx, out float3 dDirDy)
{
	const float3 a = abs(dir.x) < 0.9 ? float3(1, 0, 0) : float3(0, 1, 0);
	const float3 u = normalize(cross(dir, a));
	const float3 v = cross(dir, u);
	dOriginDx = u * width;
	dOriginDy = v * width;
	dDirDx = u * spread;
	dDirDy = v * spread;
}
// a corner attribute at the hit, and its change to the neighbouring ray (db: X3HitBarycentrics.dx or .dy)
float4 x3HitInterpolate(float4 a0, float4 a1, float4 a2, float2 b)
{
	return a0 + (a1 - a0) * b.x + (a2 - a0) * b.y;
}
float4 x3HitDerivative(float4 a0, float4 a1, float4 a2, float2 db)
{
	return (a1 - a0) * db.x + (a2 - a0) * db.y;
}
// is the hit triangle's front facing the ray? From the geometry, not the hit kind: D3D's front face is clockwise as
// seen along the ray in this left-handed world - the corners and the direction in one space; in the world a mirrored
// instance turns, as it does on screen
bool x3HitFrontFace(float3 p0, float3 p1, float3 p2, float3 dir)
{
	return dot(cross(p1 - p0, p2 - p0), dir) < 0;
}
