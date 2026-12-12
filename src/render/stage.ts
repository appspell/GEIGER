import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { desertEnvironment, halfFloatRenderable } from './envmap';
import { SKY } from './sky';

/** Vignette + subtle chromatic fringe + film grain, applied after bloom. */
const GradeShader = {
  uniforms: { tDiffuse: { value: null }, uTime: { value: 0 }, uShake: { value: 0 } },
  vertexShader: `varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }`,
  fragmentShader: `uniform sampler2D tDiffuse; uniform float uTime; uniform float uShake; varying vec2 vUv;
    float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)) + uTime) * 43758.5453); }
    void main(){
      vec2 c = vUv - 0.5;
      // heat shimmer, strongest towards the top (far ground)
      vec2 uv = vUv + vec2(sin(vUv.y * 90.0 + uTime * 3.0), cos(vUv.x * 70.0 + uTime * 2.3)) * 0.0007 * smoothstep(0.3, 1.0, vUv.y);
      float ca = 0.0015 + uShake * 0.006;
      vec3 col;
      col.r = texture2D(tDiffuse, uv + c * ca).r;
      col.g = texture2D(tDiffuse, uv).g;
      col.b = texture2D(tDiffuse, uv - c * ca).b;
      // faded, sun-bleached print: lift blacks, pull saturation, warm highlights
      float l = dot(col, vec3(0.299, 0.587, 0.114));
      col = mix(vec3(l), col, 0.82);
      col = col * vec3(1.02, 1.0, 0.94) + vec3(0.015, 0.015, 0.018); // painterly overcast grade
      float vig = smoothstep(0.95, 0.3, length(c * vec2(1.1, 1.0)));
      col *= mix(0.45, 1.0, vig);
      col += (h(vUv * 800.0) - 0.5) * 0.045;
      gl_FragColor = vec4(col, 1.0);
    }`,
};

export class Stage {
  readonly renderer: THREE.WebGLRenderer;
  readonly scene = new THREE.Scene();
  readonly camera: THREE.PerspectiveCamera;
  readonly sun: THREE.DirectionalLight;
  readonly pixelRatio: number;
  composer: EffectComposer;
  bloom: UnrealBloomPass;
  private grade: ShaderPass;

  constructor(canvas: HTMLCanvasElement) {
    this.pixelRatio = Math.min(window.devicePixelRatio || 1, 2);
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    this.renderer.setPixelRatio(this.pixelRatio);
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.0;
    this.scene.background = new THREE.Color(SKY.fog);
    this.scene.fog = new THREE.FogExp2(SKY.fog, 0.011);
    this.camera = new THREE.PerspectiveCamera(42, 1, 0.5, 300);

    const env = desertEnvironment(this.renderer);
    this.scene.environment = env;
    this.scene.environmentIntensity = 0.55;
    // without image-based light, a stronger sky fill keeps metal from going black
    this.scene.add(new THREE.HemisphereLight(0xc8d2d8, 0x4a4630, env ? 0.6 : 1.2));
    this.sun = new THREE.DirectionalLight(0xfff0dc, 2.0);
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(2048, 2048);
    this.sun.shadow.radius = 3;
    const sc = this.sun.shadow.camera;
    sc.left = -26;
    sc.right = 26;
    sc.top = 26;
    sc.bottom = -26;
    sc.near = 1;
    sc.far = 80;
    this.sun.shadow.bias = -0.0006;
    this.sun.shadow.normalBias = 0.03;
    this.scene.add(this.sun, this.sun.target);
    const rim = new THREE.DirectionalLight(0x6a8cb0, 0.35);
    rim.position.set(-30, 20, -10);
    this.scene.add(rim);

    // Some GPUs/emulators cannot render into half-float targets: fall back to 8-bit and skip bloom there.
    const hdr = halfFloatRenderable(this.renderer);
    const rt = new THREE.WebGLRenderTarget(1, 1, { type: hdr ? THREE.HalfFloatType : THREE.UnsignedByteType });
    this.composer = new EffectComposer(this.renderer, rt);
    this.composer.addPass(new RenderPass(this.scene, this.camera));
    this.bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), 0.7, 0.5, 0.85);
    this.bloom.enabled = hdr;
    this.composer.addPass(this.bloom);
    this.composer.addPass(new OutputPass());
    this.grade = new ShaderPass(GradeShader);
    this.composer.addPass(this.grade);
    this.resize();
    window.addEventListener('resize', () => this.resize());
  }

  resize() {
    const w = window.innerWidth;
    const h = window.innerHeight;
    this.renderer.setSize(w, h, false);
    this.composer.setSize(w, h);
    this.composer.setPixelRatio(this.pixelRatio);
    this.bloom.resolution.set(w / 2, h / 2);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
  }

  /** Keep the shadow frustum centred on what the camera looks at. */
  followSun(x: number, z: number) {
    this.sun.position.set(x + 22, 16, z + 12); // low evening sun, long shadows
    this.sun.target.position.set(x, 0, z);
  }

  render(time: number, shake: number) {
    this.grade.uniforms.uTime.value = time % 100;
    this.grade.uniforms.uShake.value = shake;
    this.composer.render();
  }
}
