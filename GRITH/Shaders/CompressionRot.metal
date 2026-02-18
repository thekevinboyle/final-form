#include <metal_stdlib>
using namespace metal;

struct CompressionRotParams {
    float intensity;
    float time;
    uint width;
    uint height;
};

float compHash(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

kernel void compression_rot_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant CompressionRotParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.width || gid.y >= params.height) return;

    float4 color = inTexture.read(gid);

    if (color.a < 0.01) {
        outTexture.write(color, gid);
        return;
    }

    // Only corrupt some pixels per frame
    float corruptProb = params.intensity * 0.08;
    float2 seed = float2(gid) + float2(params.time * 5.0);
    if (compHash(seed) > corruptProb) {
        outTexture.write(color, gid);
        return;
    }

    // Block-based degradation (JPEG-style 8x8 blocks)
    uint blockSize = max(uint(4), uint(16.0 * params.intensity));
    uint2 blockPos = (gid / blockSize) * blockSize + blockSize / 2;
    blockPos = min(blockPos, uint2(params.width - 1, params.height - 1));
    float4 blockColor = inTexture.read(blockPos);

    // Color banding — reduce precision
    float bands = max(4.0, 256.0 * (1.0 - params.intensity * 0.8));
    blockColor.rgb = floor(blockColor.rgb * bands) / bands;

    // Mosquito noise around edges
    float noise = (compHash(float2(gid) + params.time) - 0.5) * params.intensity * 0.15;
    blockColor.rgb += noise;
    blockColor.rgb = clamp(blockColor.rgb, 0.0, 1.0);

    outTexture.write(blockColor, gid);
}
