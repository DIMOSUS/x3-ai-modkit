// x3_sector_fog_layout.h - the sector fog volume: the one definition for its build (lighting/sector_fog.hlsli), its
// readers (x3.hlsli x3SampleSectorFog) and the renderer (src/gpu/post.cpp, frame.cpp) - plain macros both languages
// read
#pragma once

#define X3_FOG_DEPTH_CELLS 128
#define X3_FOG_RANGE_METRES 60000
