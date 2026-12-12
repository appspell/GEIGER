import * as THREE from 'three';
import type { Side } from '../core/types';

export const TEAM_HEX: Record<string, string> = {
  '0': '#35d6ff',
  '1': '#ff5a3c',
  '-1': '#8a97a8',
};

export const teamColor = (s: Side) => new THREE.Color(TEAM_HEX[String(s)]);

/** World units: 1 tile = 1 unit on x/z. */
export const worldPos = (tx: number, ty: number) => new THREE.Vector3(tx + 0.5, 0, ty + 0.5);
