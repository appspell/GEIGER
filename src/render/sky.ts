import * as THREE from 'three';

/** Phones get lighter vegetation and fewer particles; same code everywhere. */
export const LOW_END = typeof navigator !== 'undefined' && navigator.maxTouchPoints > 0 && Math.min(screen.width, screen.height) < 900;

export const SKY = {
  zenith: new THREE.Color(0x6f7d86),
  horizon: new THREE.Color(0xc9ccc4),
  fog: 0xaeb2aa,
};

/**
 * Overcast sky dome: grey-blue gradient with drifting fbm clouds and a
 * soft sun glow breaking through. Follows the camera so it never clips.
 */
export function buildSky(time: { value: number }): THREE.Mesh {
  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms: { uTime: time, uZenith: { value: SKY.zenith }, uHorizon: { value: SKY.horizon } },
    vertexShader: `varying vec3 vD; void main(){ vD = normalize(position); vec4 p = projectionMatrix * modelViewMatrix * vec4(position,1.0); gl_Position = p.xyww; }`,
    fragmentShader: `
      uniform float uTime; uniform vec3 uZenith; uniform vec3 uHorizon; varying vec3 vD;
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
      float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
        return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y); }
      float fbm(vec2 p){ float s=0.0, a=0.5; for(int i=0;i<5;i++){ s+=a*n(p); p*=2.03; a*=0.5; } return s; }
      void main(){
        float y = max(vD.y, 0.0);
        vec3 col = mix(uHorizon, uZenith, pow(y, 0.6));
        // clouds projected on a flat ceiling
        vec2 uv = vD.xz / (vD.y + 0.15) * 0.9 + vec2(uTime * 0.008, uTime * 0.003);
        float c = smoothstep(0.38, 0.85, fbm(uv));
        float dark = fbm(uv * 1.7 + 4.0);
        vec3 cloud = mix(vec3(0.86, 0.87, 0.85), vec3(0.42, 0.45, 0.47), dark);
        col = mix(col, cloud, c * smoothstep(0.0, 0.25, y));
        // sun glow through thin cloud
        vec3 sunDir = normalize(vec3(0.7, 0.35, 0.45));
        float s = max(dot(vD, sunDir), 0.0);
        col += vec3(1.0, 0.92, 0.75) * (pow(s, 24.0) * 0.5 + pow(s, 4.0) * 0.12) * (1.0 - c * 0.6);
        // haze towards the horizon
        col = mix(col, uHorizon, smoothstep(0.25, 0.0, y));
        gl_FragColor = vec4(col, 1.0);
      }`,
  });
  const m = new THREE.Mesh(new THREE.SphereGeometry(200, 32, 16), mat);
  m.frustumCulled = false;
  m.renderOrder = -1;
  return m;
}
