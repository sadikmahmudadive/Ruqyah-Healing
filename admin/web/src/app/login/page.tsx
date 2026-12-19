'use client';

import { FirebaseError } from 'firebase/app';
import { GoogleAuthProvider, signInWithEmailAndPassword, signInWithPopup } from 'firebase/auth';
import { useRouter } from 'next/navigation';
import { FormEvent, useEffect, useState } from 'react';
import { useAuth } from '@/components/AuthProvider';
import { ThemeToggle } from '@/components/ThemeToggle';
import { auth } from '@/lib/firebase';

const MESSAGES: Record<string, string> = {
  'auth/invalid-credential': 'Wrong email or password.',
  'auth/invalid-email': 'Enter a valid email address.',
  'auth/user-disabled': 'This account has been blocked.',
  'auth/too-many-requests': 'Too many attempts. Wait a moment and try again.',
  'auth/network-request-failed': 'No connection. Check your internet.',
  'auth/popup-blocked': 'The browser blocked the Google window. Allow pop-ups for this page and try again.',
  'auth/unauthorized-domain': 'This address is not authorised for sign-in. Add it under Firebase > Authentication > Settings > Authorised domains.',
  'auth/operation-not-allowed': 'Google sign-in is switched off. Enable it under Firebase > Authentication > Sign-in method.',
  'auth/account-exists-with-different-credential': 'This email already uses another sign-in method. Use your email and password.',
};

// Closing the Google window is a choice, not a failure.
const SILENT = new Set(['auth/popup-closed-by-user', 'auth/cancelled-popup-request']);

export default function LoginPage() {
  const router = useRouter();
  const { state, logout } = useAuth();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (state.status === 'ready') router.replace('/');
  }, [state, router]);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setError('');
    setBusy(true);
    try {
      await signInWithEmailAndPassword(auth, email.trim(), password);
    } catch (err) {
      const code = err instanceof FirebaseError ? err.code : '';
      setError(MESSAGES[code] ?? 'Could not sign in. Try again.');
    } finally {
      setBusy(false);
    }
  }

  async function google() {
    setError('');
    setBusy(true);
    try {
      await signInWithPopup(auth, new GoogleAuthProvider());
    } catch (err) {
      const code = err instanceof FirebaseError ? err.code : '';
      if (!SILENT.has(code)) setError(MESSAGES[code] ?? 'Could not sign in with Google. Try again.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="login">
      <ThemeToggle className="btn ghost icon theme-corner" />
      <div className="card login-card">
        <div className="brand">
          <div className="brand-mark">R</div>
          <div>
            <b>Ruqyah Healing</b>
            <span>Admin dashboard</span>
          </div>
        </div>

        {state.status === 'notAdmin' ? (
          <>
            <div className="banner error" role="alert">
              <b>{state.user.email}</b> is signed in but is not an admin. Ask an existing admin to grant access, then
              reload this page.
            </div>
            <div className="actions">
              <button className="btn ghost" onClick={() => location.reload()}>
                Reload
              </button>
              <button className="btn" onClick={logout}>
                Use another account
              </button>
            </div>
          </>
        ) : (
          <form onSubmit={submit}>
            {error && (
              <div className="banner error" role="alert" style={{ marginBottom: 0 }}>
                {error}
              </div>
            )}
            <div className="field">
              <label htmlFor="email">Email</label>
              <input id="email" type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} />
            </div>
            <div className="field">
              <label htmlFor="password">Password</label>
              <input id="password" type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
            </div>
            <button className="btn" disabled={busy}>
              {busy ? 'Signing in…' : 'Sign in'}
            </button>
            <p className="sub" style={{ textAlign: 'center', margin: '12px 0' }}>
              or
            </p>
            <button type="button" className="btn ghost" disabled={busy} onClick={google} style={{ width: '100%' }}>
              Continue with Google
            </button>
          </form>
        )}
      </div>
    </div>
  );
}
