#include <metal_stdlib>
using namespace metal;

struct QuadVertexOut {
    float4 position [[position]];
    float2 texCoord;
};

constant float2 quadPositions[6] = {
    float2(-1, -1), float2(1, -1), float2(-1, 1),
    float2(-1, 1),  float2(1, -1), float2(1, 1)
};

constant float2 quadTexCoords[6] = {
    float2(0, 1), float2(1, 1), float2(0, 0),
    float2(0, 0), float2(1, 1), float2(1, 0)
};

vertex QuadVertexOut composite_vertex(uint vid [[vertex_id]]) {
    QuadVertexOut out;
    out.position = float4(quadPositions[vid], 0.0, 1.0);
    out.texCoord = quadTexCoords[vid];
    return out;
}

fragment float4 composite_fragment(
    QuadVertexOut in [[stage_in]],
    texture2d<float> tex [[texture(0)]]
) {
    constexpr sampler s(filter::nearest, address::clamp_to_edge);
    return tex.sample(s, in.texCoord);
}

fragment float4 composite_fragment_opacity(
    QuadVertexOut in [[stage_in]],
    texture2d<float> tex [[texture(0)]],
    constant float& opacity [[buffer(0)]]
) {
    constexpr sampler s(filter::nearest, address::clamp_to_edge);
    float4 color = tex.sample(s, in.texCoord);
    color.a *= opacity;
    return color;
}
