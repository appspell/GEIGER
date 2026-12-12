import * as THREE from 'three';

/** Shared beam material: robot headlamps show up as light shafts in fog. */
export const beamMaterial = new THREE.MeshBasicMaterial({
  color: new THREE.Color(1.0, 0.93, 0.75),
  transparent: true,
  opacity: 0,
  blending: THREE.AdditiveBlending,
  depthWrite: false,
  side: THREE.DoubleSide,
});

/**
 * Weather cycle: clear spells interrupted by fog banks that roll in, linger
 * and lift. Purely visual. Ground mist is two drifting noise layers.
 */
export class Weather {
  readonly mist: THREE.Group;
  fog = 0; // 0 clear .. 1 thick
  private target = 0;
  private timer = 50 + Math.random() * 60;
  private mats: THREE.ShaderMaterial[] = [];

  constructor(private scene: THREE.Scene, w: number, h: number, time: { value: number }) {
    this.mist = new THREE.Group();
    for (const [y, scale, speed] of [[0.55, 0.12, 0.02], [1.15, 0.07, 0.035]]) {
      const mat = new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        fog: false,
        uniforms: { uTime: time, uAmount: { value: 0 }, uScale: { value: scale }, uSpeed: { value: speed } },
        vertexShader: `varying vec3 vW; void main(){ vec4 w = modelMatrix * vec4(position,1.0); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }`,
        fragmentShader: `uniform float uTime, uAmount, uScale, uSpeed; varying vec3 vW;
          float h(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
          float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
            return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y); }
          void main(){
            vec2 p = vW.xz * uScale + vec2(uTime * uSpeed, uTime * uSpeed * 0.6);
            float m = n(p) * 0.6 + n(p * 2.3 + 5.0) * 0.4;
            float a = smoothstep(0.35, 0.85, m) * uAmount;
            gl_FragColor = vec4(vec3(0.82, 0.84, 0.82), a * 0.55);
          }`,
      });
      const plane = new THREE.Mesh(new THREE.PlaneGeometry(w + 40, h + 40).rotateX(-Math.PI / 2), mat);
      plane.position.set(w / 2, y, h / 2);
      plane.renderOrder = 5;
      this.mist.add(plane);
      this.mats.push(mat);
    }
  }

  update(dt: number, baseDensity: number) {
    this.timer -= dt;
    if (this.timer <= 0) {
      if (this.target > 0) {
        this.target = 0;
        this.timer = 80 + Math.random() * 120; // clear spell
      } else {
        this.target = 0.6 + Math.random() * 0.4;
        this.timer = 35 + Math.random() * 45; // fog bank
      }
    }
    this.fog += (this.target - this.fog) * Math.min(1, dt * 0.15);
    const f = this.scene.fog as THREE.FogExp2;
    f.density = baseDensity * (1 + this.fog * 3.2);
    for (const m of this.mats) m.uniforms.uAmount.value = this.fog * 0.9;
    this.mist.visible = this.fog > 0.02;
    beamMaterial.opacity = this.fog * 0.2;
  }
}
