#include <metal_stdlib>
using namespace metal;

struct PixelScatterParams {
    float intensity;
    float time;
    uint width;
    uint height;
};

// Hash-based pseudo-random number generator
float hash21(float2 p) {
    p = fract(p * float2(233.34, 851.74));
    p += dot(p, p + 23.45);
    return fract(p.x * p.y);
}

float2 hash22(float2 p) {
    float3 a = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.xx + a.yz) * a.zy);
}

kernel void pixel_scatter_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant PixelScatterParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.width || gid.y >= params.height) return;

    float4 color = inTexture.read(gid);

    // Only scatter pixels that have content (non-zero alpha)
    if (color.a < 0.01) {
        outTexture.write(color, gid);
        return;
    }

    // Hash-based random displacement
    float2 seed = float2(gid) + float2(params.time * 7.31, params.time * 13.17);
    float2 rng = hash22(seed);

    // Displacement magnitude scales with intensity
    float maxDisplace = params.intensity * 20.0;
    float2 offset = (rng - 0.5) * 2.0 * maxDisplace;

    // Only scatter some pixels per frame (probability based on intensity)
    float scatterProb = params.intensity * 0.15;
    if (hash21(seed + 42.0) > scatterProb) {
        outTexture.write(color, gid);
        return;
    }

    // Read the scattered destination position
    int2 srcPos = int2(gid) + int2(offset);
    srcPos.x = clamp(srcPos.x, 0, int(params.width) - 1);
    srcPos.y = clamp(srcPos.y, 0, int(params.height) - 1);

    // Write source pixel to scattered position, leave a faded copy at original
    float4 srcColor = inTexture.read(uint2(srcPos));

    // Blend: at original position, fade slightly
    float4 fadedColor = color;
    fadedColor.a *= (1.0 - params.intensity * 0.05);

    outTexture.write(fadedColor, gid);
}
