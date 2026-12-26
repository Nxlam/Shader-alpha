#define SHADOW_SOFTNESS 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define SHADOW_SAMPLES 8 // [4 8 12 16]
#define SSAO
#define RESOURCE_PBR
#define WAVING_PLANTS
#define BLOCKLIGHT 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define CLOUDS
#define CLOUD_STEPS 20 // [10 14 20 28 36]
#define CLOUD_COVERAGE 0.45 // [0.25 0.35 0.45 0.55 0.65]
#define CLOUD_HEIGHT 220.0 // [180.0 220.0 280.0 350.0]
#define CLOUD_THICK 110.0
#define VL
#define VL_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0]
#define VL_STEPS 12 // [6 8 12 16 24]
#define FOG_DENSITY 1.0 // [0.0 0.5 1.0 1.5 2.0 3.0]
#define WATER_WAVES 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define SSR
#define SSR_STEPS 32 // [16 24 32 48]
#define RAIN_PUDDLES
#define TAA
#define SHARPEN 0.4 // [0.0 0.2 0.4 0.6 0.8]
#define BLOOM 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define EXPOSURE 1.0 // [0.6 0.8 1.0 1.2 1.4 1.6]
#define SATURATION 1.05 // [0.8 0.9 1.0 1.05 1.1 1.2]
#define TONEMAP 1 // [0 1]

const int shadowMapResolution = 2048; // [1024 2048 3072 4096]
const float shadowDistance = 128.0; // [64.0 96.0 128.0 192.0 256.0]
const float sunPathRotation = -35.0; // [-45.0 -35.0 -25.0 0.0 25.0 35.0]
const float shadowDistanceRenderMul = 1.0;
const int noiseTextureResolution = 256;
const float ambientOcclusionLevel = 1.0;
const float eyeBrightnessHalflife = 8.0;
const float wetnessHalflife = 300.0;
const float drynessHalflife = 120.0;

// Iris only lists on/off options that appear in an #ifdef
#ifdef CLOUDS
#endif
#ifdef VL
#endif
#ifdef RAIN_PUDDLES
#endif
