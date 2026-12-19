'use client';

import { usePathname, useRouter } from 'next/navigation';
import { useEffect } from 'react';
import { useAuth } from '@/components/AuthProvider';
import { Shell } from '@/components/Shell';
import { Spinner } from '@/components/ui';
import { loadLastPage, saveLastPage } from '@/lib/lastPage';

// Once per page load (and again after signing out and in), opening the dashboard
// root takes you back to the page you were last on.
let restoreDone = false;

/** Everything under here needs a signed in admin; anyone else goes to /login. */
export default function AppLayout({ children }: { children: React.ReactNode }) {
  const { state } = useAuth();
  const router = useRouter();
  const path = usePathname();

  useEffect(() => {
    if (state.status === 'signedOut' || state.status === 'notAdmin') {
      restoreDone = false;
      router.replace('/login');
    }
  }, [state, router]);

  useEffect(() => {
    if (state.status !== 'ready') return;
    if (!restoreDone) {
      restoreDone = true;
      const last = path === '/' ? loadLastPage() : null;
      if (last && last !== '/') {
        router.replace(last);
        return;
      }
    }
    // The list pages save their own search and filters; this covers the rest.
    saveLastPage(path + window.location.search);
  }, [state.status, path, router]);

  if (state.status !== 'ready') return <Spinner />;
  return <Shell>{children}</Shell>;
}
