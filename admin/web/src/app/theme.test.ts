import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

const css = readFileSync(join(__dirname, 'globals.css'), 'utf8');

/** The custom properties in one block, e.g. `:root {` or the dark one. */
function tokens(selector: string): Record<string, string> {
  const start = css.indexOf(selector);
  if (start < 0) throw new Error(`no ${selector} block`);
  const body = css.slice(css.indexOf('{', start) + 1, css.indexOf('}', start));
  const out: Record<string, string> = {};
  for (const m of body.matchAll(/--([\w-]+):\s*([^;]+);/g)) out[m[1]] = m[2].trim();
  return out;
}

function luminance(hex: string): number {
  const h = hex.replace('#', '');
  const [r, g, b] = [0, 2, 4].map((i) => {
    const c = parseInt(h.slice(i, i + 2), 16) / 255;
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a: string, b: string): number {
  const [x, y] = [luminance(a) + 0.05, luminance(b) + 0.05];
  return x > y ? x / y : y / x;
}

const light = tokens(':root {');
const dark = { ...light, ...tokens(":root[data-theme='dark'] {") };

describe('admin colours follow the app palette', () => {
  it('light mode uses the app card, text and brand colours', () => {
    expect(light.card.toLowerCase()).toBe('#f6fcec');
    expect(light.text.toLowerCase()).toBe('#1f2a1e');
    expect(light.green.toLowerCase()).toBe('#1f4d2e');
    expect(light.line.toLowerCase()).toBe('#d8e7c4');
  });

  it('dark mode uses the app card, text and light green ink', () => {
    expect(dark.card.toLowerCase()).toBe('#1e241f');
    expect(dark.text.toLowerCase()).toBe('#eaf0e6');
    expect(dark.accent.toLowerCase()).toBe('#9bcf8e');
  });

  it('the selected nav item uses the pale tint with green text', () => {
    expect(css).toMatch(/\.nav a\[aria-current='page'\]\s*\{[^}]*var\(--selected-bg\)/);
    expect(light['selected-bg'].toLowerCase()).toBe('#f6fcec');
    expect(light['selected-ink'].toLowerCase()).toBe('#1f4d2e');
  });

  it('pages use the app font', () => {
    expect(css).toMatch(/font-family:\s*var\(--font-jakarta\)/);
  });
});

describe('text stays readable (WCAG AA, 4.5:1)', () => {
  for (const [name, t] of [
    ['light', light],
    ['dark', dark],
  ] as const) {
    it(`${name}: body, muted and accent text on cards and the page`, () => {
      for (const ink of ['text', 'muted', 'accent']) {
        for (const bg of ['card', 'bg', 'bg-top', 'surface']) {
          expect(contrast(t[ink], t[bg]), `${ink} on ${bg}`).toBeGreaterThanOrEqual(4.5);
        }
      }
    });

    it(`${name}: button text, sidebar text and the selected nav item`, () => {
      expect(contrast('#ffffff', t.green), 'white on button').toBeGreaterThanOrEqual(4.5);
      expect(contrast(t['sidebar-ink'], t['sidebar-end']), 'sidebar text').toBeGreaterThanOrEqual(4.5);
      expect(contrast(t['sidebar-ink'], t.sidebar), 'sidebar text, top').toBeGreaterThanOrEqual(4.5);
      expect(contrast(t['selected-ink'], t['selected-bg']), 'selected nav').toBeGreaterThanOrEqual(4.5);
    });
  }
});
