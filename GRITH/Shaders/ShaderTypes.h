#ifndef ShaderTypes_h
#define ShaderTypes_h

#include <simd/simd.h>

struct Vertex {
    simd_float2 position;
    simd_float4 color;
    float size;
};

struct Uniforms {
    simd_float2 viewportSize;
};

#endif
