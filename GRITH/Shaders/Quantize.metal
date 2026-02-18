#include <metal_stdlib>
using namespace metal;

struct QuantizeParams {
    uint gridSize;
    uint textureWidth;
    uint textureHeight;
};

kernel void quantize_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant QuantizeParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.textureWidth || gid.y >= params.textureHeight) return;

    uint gridSize = params.gridSize;

    // Find the center of this pixel's grid cell
    uint cellX = (gid.x / gridSize) * gridSize + gridSize / 2;
    uint cellY = (gid.y / gridSize) * gridSize + gridSize / 2;

    // Clamp to texture bounds
    cellX = min(cellX, params.textureWidth - 1);
    cellY = min(cellY, params.textureHeight - 1);

    float4 color = inTexture.read(uint2(cellX, cellY));
    outTexture.write(color, gid);
}
