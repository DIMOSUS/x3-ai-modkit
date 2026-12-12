// x3_aces2_layout.h - the sizes of the ACES 2.0 volumes: the one definition for their bake (x3_aces2.hlsli,
// x3ui ACES2_*), their readers (x3.hlsli) and the renderer (src/gpu/ui_layout.hpp) - plain macros both languages read
#pragma once

#define X3_ACES2_EDGE 65		 // the volumes' edge (65^3 RGBA16F, x3SampleAcesLut)
#define X3_ACES2_NOMINAL 360	 // hue entries of a table (one a degree), each table two wrapped ends more
#define X3_ACES2_TABLE_FLOATS (5 * (X3_ACES2_NOMINAL + 2) + 2) // reach, hues, cusps (3), the search range (2)
#define X3_ACES2_HUE_THREADS 64	 // the thread group of ACES2_REACH and ACES2_HULL
#define X3_ACES2_VOXEL_THREADS 4 // ACES2_VOLUME: 4 x 4 x 4
// the output volume's shaper (x3AcesDisplay): coord = log2(1 + x * SCALE) / log2(1 + MAX * SCALE), scene values
// 0 .. MAX; the inverse volume's results are clamped to MAX too
#define X3_ACES2_SHAPER_SCALE 1024.0
#define X3_ACES2_HDR_MAX 128.0
