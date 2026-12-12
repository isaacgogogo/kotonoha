#include <metal_stdlib>
using namespace metal;

/// 局部胸口微呼吸形变着色器：按角色胸肩归一化区域 region = (centerX, topY, bottomY, halfWidth)
/// 仅在胸口与肩线处做柔和上提与微舒张；头部、五官、脖颈与下方抱臂/手部区域完全静止零变形。
[[ stitchable ]] float2 chestBreath(
    float2 position,
    float2 size,
    float breath,
    float4 region
) {
    if (size.x <= 0.0 || size.y <= 0.0 || breath <= 0.0001) {
        return position;
    }

    float2 uv = position / size;
    float cx = region.x;
    float topY = region.y;
    float botY = region.z;
    float halfW = max(0.05, region.w);
    float spanY = max(0.05, botY - topY);

    float vyUp = smoothstep(topY, topY + spanY * 0.38, uv.y);
    float vyDown = 1.0 - smoothstep(botY - spanY * 0.22, botY, uv.y);
    float hx = abs(uv.x - cx) / halfW;
    if (hx >= 1.0 || vyUp <= 0.0001 || vyDown <= 0.0001) {
        return position;
    }
    float wx = 1.0 - hx * hx;
    wx = wx * wx;
    float w = vyUp * vyDown * wx;

    float2 center = float2(cx, topY + spanY * 0.50);
    float2 offset = float2(0.0, breath * w * size.y * 0.015);
    offset -= (position - center * size) * (breath * w * 0.025);

    float2 sampled = position + offset;
    sampled.y = clamp(sampled.y, 0.0, size.y - 0.5);
    return sampled;
}
