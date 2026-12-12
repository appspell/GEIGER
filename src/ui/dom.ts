export function el<K extends keyof HTMLElementTagNameMap>(tag: K, cls = '', html = ''): HTMLElementTagNameMap[K] {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (html) e.innerHTML = html;
  return e;
}

/** Touch taps on the map spawn panels under the finger; ignore the synthetic click that follows. */
let guardUntil = 0;
export function guardClicks(ms = 450) {
  guardUntil = performance.now() + ms;
}

export function button(label: string, onClick: () => void, cls = ''): HTMLButtonElement {
  const b = el('button', cls, label);
  b.addEventListener('click', (e) => {
    e.stopPropagation();
    if (performance.now() < guardUntil) return;
    onClick();
  });
  return b;
}
