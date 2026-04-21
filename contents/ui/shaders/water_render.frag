#version 440

// ---------------------------------------------------------------------------
// Water render — fragment shader
//
// Reads the water surface height field and composites a realistic water
// effect over the background image (or a dark blue fallback if no image
// is loaded).
//
// Steps per fragment:
//   1. Sample the wave height field and compute the surface gradient (∇h).
//   2. Derive an approximate surface normal from ∇h.
//   3. Offset the background UV by the gradient (refraction/distortion).
//   4. Sample the background at the distorted UV.
//   5. Compute a Phong specular highlight for a fixed overhead light.
//   6. Composite and output the final colour.
//
// Uniform block layout — must be identical to water_render.vert:
//   offset   0 : mat4  qt_Matrix
//   offset  64 : float qt_Opacity
//   offset  68 : float distortionStrength  — UV offset scale  (0.0 – 0.05)
//   offset  72 : float specularIntensity   — specular strength (0.0 – 1.0)
//   offset  76 : float texelSize           — 1.0 / simulationResolution
// ---------------------------------------------------------------------------

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    float distortionStrength;
    float specularIntensity;
    float texelSize;
};

// Wave height field: R = current height, G = previous height
layout(binding = 1) uniform sampler2D waterState;

// Background: either the user image or a dark-blue rectangle captured by
// a ShaderEffectSource in QML, so this sampler is always valid.
layout(binding = 2) uniform sampler2D bgSource;

void main() {
    vec2 uv = texCoord;

    // ------------------------------------------------------------------
    // 1.  Compute the surface gradient via central differences.
    //     We sample from the simulation-resolution texture, so the step
    //     size is 1/simRes = texelSize.
    // ------------------------------------------------------------------
    float hL = texture(waterState, uv + vec2(-texelSize,  0.0      )).r;
    float hR = texture(waterState, uv + vec2( texelSize,  0.0      )).r;
    float hU = texture(waterState, uv + vec2( 0.0,       -texelSize)).r;
    float hD = texture(waterState, uv + vec2( 0.0,        texelSize)).r;
    float h  = texture(waterState, uv).r;   // centre height for colour effects

    vec2 gradient = vec2(hR - hL, hD - hU);

    // Clamp gradient magnitude before deriving the surface normal.
    // Without this, the sharp zero-crossing of the ring impulse creates
    // extreme tilt angles that fire specular on a large region (white flash).
    float gradLen = length(gradient);
    if (gradLen > 0.25) gradient = gradient * (0.25 / gradLen);

    // ------------------------------------------------------------------
    // 2.  Surface normal (water surface tilted by the gradient).
    //     The z-component of 1.0 gives a flat surface at rest.
    // ------------------------------------------------------------------
    vec3 normal = normalize(vec3(-gradient.x, -gradient.y, 1.0));

    // ------------------------------------------------------------------
    // 3.  Refraction: offset the background UV proportionally to ∇h.
    // ------------------------------------------------------------------
    vec2 distortedUV = clamp(uv + gradient * distortionStrength, 0.0, 1.0);

    // ------------------------------------------------------------------
    // 4.  Sample background at distorted UV.
    // ------------------------------------------------------------------
    vec3 colour = texture(bgSource, distortedUV).rgb;

    // ------------------------------------------------------------------
    // 5a. Wave crest brightening + trough darkening.
    //     Lower threshold (0.03) keeps waves visible at small amplitudes;
    //     reduced multiplier (0.07) avoids the bright white flash on impact.
    // ------------------------------------------------------------------
    colour += vec3(0.85, 0.92, 1.0) * smoothstep(0.03, 0.2, h) * 0.07;
    colour *= 1.0 - smoothstep(-0.4, 0.0, -h) * 0.2;

    // ------------------------------------------------------------------
    // 5b. Phong specular — fixed overhead light from upper-right.
    //     High shininess (96) gives crisp sun-glint points, not a smear.
    // ------------------------------------------------------------------
    vec3 lightDir   = normalize(vec3(0.4, 1.0, 1.2));
    vec3 viewDir    = vec3(0.0, 0.0, 1.0);
    vec3 reflDir    = reflect(-lightDir, normal);
    float spec      = pow(max(dot(reflDir, viewDir), 0.0), 96.0);
    vec3  specColor = vec3(0.75, 0.88, 1.0) * spec * specularIntensity;

    // ------------------------------------------------------------------
    // 6.  Output.  Premultiply alpha as required by Qt Quick.
    // ------------------------------------------------------------------
    vec3 finalColor = colour + specColor;
    fragColor = vec4(finalColor * qt_Opacity, qt_Opacity);
}
