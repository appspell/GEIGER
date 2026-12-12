// Cosmetic factions: each base fields robots with its own look.
// Stats are identical; the difference is silhouette, paint and head.

export type FactionId = 'ironmark' | 'stiltborn' | 'kettle';

export interface Faction {
  id: FactionId;
  name: string;
  motto: string;
  paint: string; // main hull colour
  trim: string;
  legs: 'biped' | 'stilt' | 'digi';
  head: 'dome' | 'visor' | 'periscope';
}

export const FACTIONS: Record<FactionId, Faction> = {
  ironmark: { id: 'ironmark', name: 'Ironmark Union', motto: 'Heavy iron, steady stride.', paint: '#c9a227', trim: '#4a4438', legs: 'biped', head: 'dome' },
  stiltborn: { id: 'stiltborn', name: 'Stiltborn', motto: 'High above the mud.', paint: '#5b6450', trim: '#3a3d33', legs: 'stilt', head: 'visor' },
  kettle: { id: 'kettle', name: 'Kettle Clans', motto: 'Steam, copper and spite.', paint: '#9a5a36', trim: '#5a4a2a', legs: 'digi', head: 'periscope' },
};

export const FACTION_IDS = Object.keys(FACTIONS) as FactionId[];

/** Random faction for the player, a different one for the enemy. */
export function drawFactions(rnd: () => number): [FactionId, FactionId] {
  const a = FACTION_IDS[Math.floor(rnd() * FACTION_IDS.length)];
  const rest = FACTION_IDS.filter((f) => f !== a);
  return [a, rest[Math.floor(rnd() * rest.length)]];
}
