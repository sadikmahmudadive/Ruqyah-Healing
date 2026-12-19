'use client';

import { Moon, Sun } from 'lucide-react';
import { useEffect, useState } from 'react';

type Theme = 'light' | 'dark';

/**
 * Switches between the light and dark theme and remembers the choice. Until
 * someone chooses, the system setting decides (see the script in layout.tsx).
 */
export function ThemeToggle({ className }: { className?: string }) {
  const [theme, setTheme] = useState<Theme | null>(null);

  // The script in layout.tsx has already set the attribute; just read it.
  useEffect(() => {
    setTheme(document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light');
  }, []);

  function toggle() {
    const next: Theme = theme === 'dark' ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    try {
      localStorage.setItem('admin-theme', next);
    } catch {
      // Private mode: the choice just lasts until reload.
    }
    setTheme(next);
  }

  const dark = theme === 'dark';
  const label = dark ? 'Switch to light mode' : 'Switch to dark mode';
  return (
    <button type="button" className={className} onClick={toggle} aria-label={label} title={label}>
      {dark ? <Sun size={16} /> : <Moon size={16} />}
    </button>
  );
}
