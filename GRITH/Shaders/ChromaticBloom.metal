#include <metal_stdlib>
using namespace metal;

struct ChromaticBloomParams {
    float intensity;
    float time;
    uint width;
    uint height;
    uint endpointCount;
};

struct BloomEndpoint {
    float2 position;
    float force;
};

kernel void chromatic_bloom_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant ChromaticBloomParams& params [[buffer(0)]],
    constant BloomEndpoint* endpoints [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.width || gid.y >= params.height) return;

    float4 color = inTexture.read(gid);

    if (color.a < 0.01 || params.endpointCount == 0) {
        outTexture.write(color, gid);
        return;
    }

    // Find nearest high-pressure point
    float minDist = 999999.0;
    float2 nearestDir = float2(0);
    float nearestForce = 0.0;
    for (uint i = 0; i < min(params.endpointCount, 64u); i++) {
        float2 ep = endpoints[i].position;
        float d = distance(float2(gid), ep);
        if (d < minDist) {
            minDist = d;
            nearestDir = normalize(float2(gid) - ep + 0.001);
            nearestForce = endpoints[i].force;
        }
    }

    float bloomRange = params.intensity * 150.0 * nearestForce;
    if (minDist > bloomRange) {
        outTexture.write(color, gid);
        return;
    }

    // RGB channel separation radiating from pressure point
    float separation = params.intensity * (1.0 - minDist / bloomRange) * 8.0;
    float2 offset = nearestDir * separation;

    int2 rPos = clamp(int2(float2(gid) + offset), int2(0), int2(params.width - 1, params.height - 1));
    int2 bPos = clamp(int2(float2(gid) - offset), int2(0), int2(params.width - 1, params.height - 1));

    float r = inTexture.read(uint2(rPos)).r;
    float g = color.g;
    float b = inTexture.read(uint2(bPos)).b;

    float bloomAmount = params.intensity * (1.0 - minDist / bloomRange) * 0.08;
    float4 result = mix(color, float4(r, g, b, color.a), bloomAmount);
    outTexture.write(result, gid);
}
