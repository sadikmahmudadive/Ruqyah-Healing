'use client';

import { useRouter } from 'next/navigation';
import { useEffect } from 'react';
import { useAuth } from '@/components/AuthProvider';
import { Shell } from '@/components/Shell';
import { Spinner } from '@/components/ui';

/** Everything under here needs a signed in admin; anyone else goes to /login. */
export default function AppLayout({ children }: { children: React.ReactNode }) {
  const { state } = useAuth();
  const router = useRouter();

  useEffect(() => {
    if (state.status === 'signedOut' || state.status === 'notAdmin') router.replace('/login');
  }, [state, router]);

  if (state.status !== 'ready') return <Spinner />;
  return <Shell>{children}</Shell>;
}
