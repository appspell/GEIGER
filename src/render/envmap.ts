import * as THREE from 'three';

/** Image-based lighting from a procedural dusty-desert sky, so metal and glass get believable reflections. */
/** True when the GPU can render into half-float targets (needed by PMREM and bloom). */
export function halfFloatRenderable(renderer: THREE.WebGLRenderer): boolean {
  const gl = renderer.getContext();
  const ext = renderer.extensions;
  if (!ext.has('EXT_color_buffer_float') && !ext.has('EXT_color_buffer_half_float')) return false;
  const t = new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType });
  renderer.setRenderTarget(t);
  renderer.clear();
  const ok = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE && gl.getError() === gl.NO_ERROR;
  renderer.setRenderTarget(null);
  t.dispose();
  return ok;
}

/** Environment lighting, or null on GPUs that cannot build it (caller adds fill light instead). */
export function desertEnvironment(renderer: THREE.WebGLRenderer): THREE.Texture | null {
  if (!halfFloatRenderable(renderer)) return null;
  const scene = new THREE.Scene();
  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(10, 48, 24),
    new THREE.ShaderMaterial({
      side: THREE.BackSide,
      vertexShader: `varying vec3 vD; void main(){ vD = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }`,
      fragmentShader: `varying vec3 vD;
        void main(){
          float y = vD.y;
          vec3 ground = vec3(0.35, 0.22, 0.12);
          vec3 horizon = vec3(0.92, 0.88, 0.62);
          vec3 zenith = vec3(0.55, 0.66, 0.55);
          vec3 c = y < 0.0 ? mix(horizon * 0.8, ground, smoothstep(0.0, -0.4, y)) : mix(horizon, zenith, smoothstep(0.0, 0.6, y));
          vec3 sunDir = normalize(vec3(0.75, 0.45, 0.45));
          float s = max(dot(vD, sunDir), 0.0);
          c += vec3(1.0, 0.8, 0.55) * (pow(s, 400.0) * 40.0 + pow(s, 12.0) * 0.6);
          gl_FragColor = vec4(c, 1.0);
        }`,
    }),
  );
  scene.add(sky);
  const pm = new THREE.PMREMGenerator(renderer);
  const env = pm.fromScene(scene, 0.02).texture;
  pm.dispose();
  renderer.setScissorTest(false);
  renderer.setRenderTarget(null);
  return env;
}
