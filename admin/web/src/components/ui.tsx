'use client';

import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { titleCase } from '@/lib/forms';

// ------------------------------------------------------------------- toasts
const ToastCtx = createContext<(message: string, kind?: 'ok' | 'error') => void>(() => {});
export const useToast = () => useContext(ToastCtx);

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [items, setItems] = useState<{ id: number; message: string; kind: string }[]>([]);
  const next = useRef(0);
  const push = useCallback((message: string, kind: 'ok' | 'error' = 'ok') => {
    const id = ++next.current;
    setItems((x) => [...x, { id, message, kind }]);
    setTimeout(() => setItems((x) => x.filter((t) => t.id !== id)), 4000);
  }, []);
  return (
    <ToastCtx.Provider value={push}>
      {children}
      <div className="toast-stack" role="status" aria-live="polite">
        {items.map((t) => (
          <div key={t.id} className={`toast ${t.kind === 'error' ? 'error' : ''}`}>
            {t.message}
          </div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}

// ------------------------------------------------------------ confirm dialog
export function ConfirmDialog(props: {
  title: string;
  message: string;
  confirmLabel: string;
  danger?: boolean;
  busy?: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}) {
  const cancel = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    cancel.current?.focus();
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && props.onCancel();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [props]);
  return (
    <div className="modal-back" onClick={props.onCancel}>
      <div className="modal" role="alertdialog" aria-modal="true" aria-label={props.title} onClick={(e) => e.stopPropagation()}>
        <h2>{props.title}</h2>
        <p>{props.message}</p>
        <div className="actions">
          <button ref={cancel} className="btn ghost" onClick={props.onCancel} disabled={props.busy}>
            Cancel
          </button>
          <button className={`btn ${props.danger ? 'danger' : ''}`} onClick={props.onConfirm} disabled={props.busy}>
            {props.busy ? 'Working…' : props.confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}

// ------------------------------------------------------------------- bits
const TONES: Record<string, string> = {
  confirmed: '',
  scheduled: 'blue',
  completed: '',
  delivered: '',
  verified_gold: 'gold',
  verified_basic: '',
  shipped: 'blue',
  processing: 'blue',
  pending: 'gold',
  pending_payment: 'gold',
  cancelled: 'red',
  doctor: 'blue',
  therapist: 'blue',
  raki: 'blue',
  hakim: 'blue',
  physiotherapist: 'blue',
  psychiatrist: 'blue',
  patient: 'grey',
};

export function StatusBadge({ value }: { value: string }) {
  return <span className={`badge ${TONES[value] ?? 'grey'}`}>{titleCase(value)}</span>;
}

export function Spinner() {
  return <div className="spinner" role="progressbar" aria-label="Loading" />;
}

export function ErrorBanner({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <div className="banner error" role="alert">
      {message}{' '}
      {onRetry && (
        <button className="btn small ghost" onClick={onRetry} style={{ marginLeft: 8 }}>
          Retry
        </button>
      )}
    </div>
  );
}

/**
 * Loads data from the API; reload() fetches again.
 *
 * With `refreshMs` the data is also fetched again in the background on that
 * interval, and as soon as the tab is shown again. Background fetches are
 * quiet: no spinner, and a failed one keeps what is on screen instead of
 * replacing it with an error. Leave it off for anything being edited.
 */
export function useApiData<T>(load: () => Promise<T>, deps: unknown[], opts: { refreshMs?: number } = {}) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [tick, setTick] = useState(0);
  const latest = useRef(load);
  latest.current = load;
  // Only the newest request may write its answer.
  const seq = useRef(0);
  const refreshMs = opts.refreshMs;

  useEffect(() => {
    const mine = ++seq.current;
    setLoading(true);
    load()
      .then((d) => mine === seq.current && (setData(d), setError(null)))
      .catch((e: Error) => mine === seq.current && setError(e.message))
      .finally(() => mine === seq.current && setLoading(false));
    return () => {
      // A newer request (or unmount) makes this answer stale.
      seq.current++;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [...deps, tick]);

  useEffect(() => {
    if (!refreshMs) return;
    let busy = false;
    const quiet = () => {
      if (busy || document.hidden) return;
      busy = true;
      const mine = seq.current;
      latest
        .current()
        .then((d) => mine === seq.current && (setData(d), setError(null)))
        .catch(() => undefined)
        .finally(() => {
          busy = false;
        });
    };
    const timer = setInterval(quiet, refreshMs);
    document.addEventListener('visibilitychange', quiet);
    return () => {
      clearInterval(timer);
      document.removeEventListener('visibilitychange', quiet);
    };
  }, [refreshMs]);

  return { data, error, loading, reload: () => setTick((t) => t + 1) };
}
