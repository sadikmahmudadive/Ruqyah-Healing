'use client';

import { User, onAuthStateChanged, signOut } from 'firebase/auth';
import { createContext, useContext, useEffect, useState } from 'react';
import { auth } from '@/lib/firebase';

type State =
  | { status: 'loading' }
  | { status: 'signedOut' }
  | { status: 'notAdmin'; user: User }
  | { status: 'ready'; user: User; superAdmin: boolean };

const Ctx = createContext<{ state: State; logout: () => Promise<void> }>({
  state: { status: 'loading' },
  logout: async () => {},
});

export const useAuth = () => useContext(Ctx);

/**
 * Tracks the Firebase session and whether the account carries the `admin`
 * claim (and `superAdmin`, which unlocks managing other admins). The claim is read from a fresh token, so a newly granted admin only
 * has to reload, not sign out and in. The API checks it again on every call.
 */
export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [state, setState] = useState<State>({ status: 'loading' });

  useEffect(() => {
    return onAuthStateChanged(auth, async (user) => {
      if (!user) return setState({ status: 'signedOut' });
      try {
        const token = await user.getIdTokenResult(true);
        const admin = token.claims.admin === true;
        setState(
          admin
            ? { status: 'ready', user, superAdmin: token.claims.superAdmin === true }
            : { status: 'notAdmin', user },
        );
      } catch {
        setState({ status: 'signedOut' });
      }
    });
  }, []);

  return <Ctx.Provider value={{ state, logout: () => signOut(auth) }}>{children}</Ctx.Provider>;
}
