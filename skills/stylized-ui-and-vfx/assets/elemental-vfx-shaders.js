/**
 * Portable GLSL Elemental VFX Shaders for Three.js ShaderMaterial / WebGL2 quads.
 * Required uniforms: `uniform float uTime; uniform float uIntensity; uniform vec3 uColor;`
 * Required varying: `varying vec2 vUv;`
 */

export const STANDARD_VFX_VERTEX = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

/** High-energy jagged lightning arc with hot white core & corona falloff */
export const LIGHTNING_ARC_FRAGMENT = /* glsl */ `
  uniform float uTime;
  uniform float uIntensity;
  uniform vec3 uColor;
  varying vec2 vUv;

  float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
  }

  float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
  }

  float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
      v += a * noise(p);
      p *= 2.15;
      a *= 0.5;
    }
    return v;
  }

  void main() {
    vec2 uv = vUv;
    float envelope = sin(uv.x * 3.14159265);
    float jitter = (fbm(vec2(uv.x * 8.0, uTime * 18.0)) - 0.5) * 0.34 * envelope;
    float dist = abs(uv.y - 0.5 + jitter);
    float core = smoothstep(0.022, 0.002, dist);
    float glow = pow(max(0.0, 1.0 - dist * 4.5), 3.0);
    float flicker = 0.75 + 0.25 * sin(uTime * 55.0);
    vec3 col = uColor * glow * 1.6 + vec3(1.0) * core;
    float alpha = clamp((core + glow * 0.65) * uIntensity * flicker * envelope, 0.0, 1.0);
    gl_FragColor = vec4(col, alpha);
  }
`;

/** Voronoi crystalline frost growth & ice fracture */
export const FROST_CRYSTAL_FRAGMENT = /* glsl */ `
  uniform float uTime;
  uniform float uIntensity;
  uniform vec3 uColor;
  varying vec2 vUv;

  vec2 hash2(vec2 p) {
    return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
  }

  void main() {
    vec2 st = vUv * 7.0;
    vec2 i_st = floor(st);
    vec2 f_st = fract(st);
    float m_dist = 1.0;
    float second_dist = 1.0;
    for (int y = -1; y <= 1; y++) {
      for (int x = -1; x <= 1; x++) {
        vec2 neighbor = vec2(float(x), float(y));
        vec2 point = hash2(i_st + neighbor);
        point = 0.5 + 0.35 * sin(uTime * 0.4 + 6.2831 * point);
        float d = length(neighbor + point - f_st);
        if (d < m_dist) {
          second_dist = m_dist;
          m_dist = d;
        } else if (d < second_dist) {
          second_dist = d;
        }
      }
    }
    float crack = 1.0 - smoothstep(0.0, 0.07, second_dist - m_dist);
    float radial = length(vUv - 0.5) * 2.0;
    float freezeMask = smoothstep(uIntensity * 1.3, uIntensity * 0.6, radial);
    vec3 iceCol = mix(uColor, vec3(0.92, 0.98, 1.0), crack * 0.85);
    float alpha = clamp(freezeMask * (0.35 + crack * 0.65), 0.0, 1.0);
    gl_FragColor = vec4(iceCol, alpha);
  }
`;

/** Dual-wave refractive water caustics shader */
export const WATER_CAUSTICS_FRAGMENT = /* glsl */ `
  uniform float uTime;
  uniform float uIntensity;
  uniform vec3 uColor;
  varying vec2 vUv;

  float causticLayer(vec2 uv, float t) {
    vec2 p = mod(uv * 6.2831853, 6.2831853) - 250.0;
    vec2 i = p;
    float c = 1.0;
    float inten = 0.005;
    for (int n = 0; n < 4; n++) {
      float tn = t * (1.0 - (3.5 / float(n + 1)));
      i = p + vec2(cos(tn - i.x) + sin(tn + i.y), sin(tn - i.y) + cos(tn + i.x));
      c += 1.0 / length(vec2(p.x / (sin(i.x + tn) / inten), p.y / (cos(i.y + tn) / inten)));
    }
    c /= 4.0;
    c = 1.17 - pow(c, 1.4);
    return pow(abs(c), 8.0);
  }

  void main() {
    float c = causticLayer(vUv, uTime * 0.65);
    vec3 col = clamp(uColor + vec3(c) * uIntensity, 0.0, 1.0);
    gl_FragColor = vec4(col, 0.88);
  }
`;
