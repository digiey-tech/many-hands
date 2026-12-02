import { useEffect, useId, useRef, useState } from 'react';
import { formatDue, isOverdue } from '../lib/dates.js';
import { PHONE_PATTERN, PHONE_PLACEHOLDER, formatPhone } from '../lib/phone.js';

export const TASK_STATUS = { todo: 'To do', doing: 'In progress', done: 'Finished' };
export const ISSUE_STATUS = { open: 'Not started', in_progress: 'In progress', resolved: 'Resolved' };

export const firstName = (name = '') => name.trim().split(/\s+/)[0];

// Member Workload Indicator: "(1 active task)" or "(3 active tasks)".
export const workloadLabel = (count) => `(${count} active ${count === 1 ? 'task' : 'tasks'})`;

export function formatWhen(timestamp) {
  const date = timestamp?.toDate?.();
  if (!date) return 'Just now';
  const time = date.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
  const days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(date).setHours(0, 0, 0, 0)) / 86400000);
  if (days === 0) return `Today, ${time}`;
  if (days === 1) return `Yesterday, ${time}`;
  return `${date.toLocaleDateString([], { month: 'short', day: 'numeric' })}, ${time}`;
}

const svgProps = {
  viewBox: '0 0 24 24',
  fill: 'none',
  stroke: 'currentColor',
  strokeLinecap: 'round',
  strokeLinejoin: 'round',
  'aria-hidden': true,
};

export const Icons = {
  search: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><path d="M10 3l1.6 4.4L16 9l-4.4 1.6L10 15l-1.6-4.4L4 9l4.4-1.6z" /><path d="M18 13l.9 2.1L21 16l-2.1.9L18 19l-.9-2.1L15 16l2.1-.9z" /></svg>),
  home: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><path d="M3 11l9-7 9 7" /><path d="M5 10v10h14V10" /></svg>),
  issues: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><rect x="4" y="4" width="16" height="16" rx="3" /><path d="M8 9h8" /><path d="M8 13h8" /><path d="M8 17h5" /></svg>),
  members: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><circle cx="9" cy="8" r="3.5" /><path d="M2.5 20c1-3.5 3.6-5.5 6.5-5.5s5.5 2 6.5 5.5" /><circle cx="17" cy="9" r="2.5" /><path d="M16.5 14.6c2.4.3 4.2 2 5 5.4" /></svg>),
  messages: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><path d="M20 11.5a7.5 7.5 0 0 1-7.5 7.5H6l-3 2v-6a7.5 7.5 0 1 1 17-3.5Z" /><path d="M8 11h8M8 14.5h5" /></svg>),
  chat: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><path d="M15 9.5a6 6 0 0 1-6 6H5l-2.5 2v-5.2A6 6 0 1 1 15 9.5Z" /><path d="M17.6 8.2A6 6 0 0 1 21.5 14v5l-2.5-1.8h-4a6 6 0 0 1-5-2.6" /></svg>),
  calendar: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><rect x="3.5" y="5" width="17" height="15.5" rx="3" /><path d="M3.5 10h17" /><path d="M8 3v4" /><path d="M16 3v4" /></svg>),
  chevronLeft: (p) => (<svg width="16" height="16" strokeWidth="2.2" {...svgProps} {...p}><path d="M15 6l-6 6 6 6" /></svg>),
  me: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><circle cx="12" cy="8" r="4" /><path d="M4 21c1.5-4 4.5-6 8-6s6.5 2 8 6" /></svg>),
  chevron: (p) => (<svg width="16" height="16" strokeWidth="2.2" {...svgProps} {...p}><path d="M9 6l6 6-6 6" /></svg>),
  lock: (p) => (<svg width="14" height="14" strokeWidth="2" {...svgProps} {...p}><rect x="5" y="11" width="14" height="10" rx="2" /><path d="M8 11V8a4 4 0 0 1 8 0v3" /></svg>),
  admin: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><path d="M12 3l7 3v5c0 4.5-3 8.2-7 10-4-1.8-7-5.5-7-10V6z" /><path d="M9 12l2 2 4-4" /></svg>),
  moon: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z" /></svg>),
  sun: (p) => (<svg width="24" height="24" strokeWidth="1.8" {...svgProps} {...p}><circle cx="12" cy="12" r="4" /><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4" /></svg>),
  offline: (p) => (<svg width="16" height="16" strokeWidth="2" {...svgProps} {...p}><path d="M3 3l18 18" /><path d="M8.5 16.5a5 5 0 0 1 7 0" /><path d="M5 12.5a10 10 0 0 1 5-2.7" /><path d="M19 12.5a10 10 0 0 0-3-2" /><circle cx="12" cy="20" r="0.5" /></svg>),
};

export function Logo({ size = 26 }) {
  return (
    <span className="logo" style={{ width: size, height: size, borderRadius: size / 3.2 }} aria-hidden="true">
      <svg width={size * 0.6} height={size * 0.6} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round">
        <path d="M7 11V6.5a1.5 1.5 0 0 1 3 0V10" />
        <path d="M10 10V5a1.5 1.5 0 0 1 3 0v5" />
        <path d="M13 10V6a1.5 1.5 0 0 1 3 0v7" />
        <path d="M7 11a1.5 1.5 0 0 0-3 0v2a8 8 0 0 0 8 8h1a5 5 0 0 0 5-5v-3" />
      </svg>
    </span>
  );
}

// Five color pairs, defined per theme in theme.css (--avatar-N-bg / --avatar-N-fg).
const AVATAR_TONES = 5;

export function Avatar({ id = '', name = '', size = 36 }) {
  const initials = name.trim().split(/\s+/).slice(0, 2).map((w) => w[0]?.toUpperCase()).join('') || '?';
  const hash = [...id].reduce((sum, ch) => sum + ch.charCodeAt(0), 0);
  return (
    <span
      className={`avatar avatar-tone-${hash % AVATAR_TONES}`}
      aria-hidden="true"
      style={{ width: size, height: size, fontSize: Math.round(size * 0.36) }}
    >
      {initials}
    </span>
  );
}

const HEALTH_TONE = { 'All tasks covered': 'covered', 'Most tasks covered': 'thin', 'Few tasks covered': 'risk', 'No tasks covered': 'risk', 'No tasks': 'orphan', Unclaimed: 'open' };

function HealthGlyph({ label }) {
  const common = { width: 16, height: 16, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', strokeWidth: 2, strokeLinecap: 'round', strokeLinejoin: 'round', 'aria-hidden': true };
  if (label === 'All tasks covered') return <svg {...common}><circle cx="12" cy="12" r="9" /><path d="M8 12.5l2.5 2.5L16 9.5" /></svg>;
  if (label === 'Most tasks covered') return <svg {...common}><circle cx="12" cy="12" r="9" /><path d="M12 3a9 9 0 0 1 0 18z" fill="currentColor" /></svg>;
  if (label === 'Few tasks covered') return <svg {...common}><path d="M12 4l9 16H3z" /><path d="M12 10v4" /><path d="M12 17v.01" /></svg>;
  if (label === 'No tasks covered') return <svg {...common}><circle cx="12" cy="12" r="9" /><path d="M9 9l6 6M15 9l-6 6" /></svg>;
  if (label === 'No tasks') return <svg {...common}><circle cx="12" cy="12" r="9" /><path d="M8 12h8" /></svg>;
  return <svg {...common} strokeDasharray="3.2 3"><circle cx="12" cy="12" r="9" /></svg>;
}

// Always carries the label as text, so the meaning never depends on color alone.
export function HealthBadge({ label }) {
  return (
    <span className={`badge badge-icon tone-${HEALTH_TONE[label]}`}>
      <HealthGlyph label={label} />
      {label}
    </span>
  );
}

const STATUS_TONE = { todo: 'todo', doing: 'open', done: 'covered', open: 'open', in_progress: 'thin', resolved: 'covered' };

export function StatusBadge({ status }) {
  return (
    <span className={`badge tone-${STATUS_TONE[status]}`}>{TASK_STATUS[status] || ISSUE_STATUS[status]}</span>
  );
}

// The text says "Overdue", so the warning never depends on color alone.
// Takes a task or an issue.
export function DueBadge({ item }) {
  if (!item.dueDate) return null;
  const when = formatDue(item.dueDate);
  return isOverdue(item)
    ? <span className="badge badge-due tone-risk">Overdue · {when}</span>
    : <span className="badge badge-due tone-todo">Due {when}</span>;
}

export function LockNote({ children }) {
  return (
    <span className="lock">
      <Icons.lock />
      {children}
    </span>
  );
}

export function ErrorNote({ children }) {
  if (!children) return null;
  return <div role="alert" className="error-note">{children}</div>;
}

const SLOW_LOAD_MS = 10000;

// After 10 seconds without data, says so and offers a way out instead of spinning forever.
export function Loading() {
  const [slow, setSlow] = useState(false);
  useEffect(() => {
    const timer = setTimeout(() => setSlow(true), SLOW_LOAD_MS);
    return () => clearTimeout(timer);
  }, []);
  if (!slow) return <div className="loading" role="status">Loading…</div>;
  return <LoadProblem message="This is taking more than 10 seconds to load. Check your internet connection, then try again." />;
}

// A loading failure, with Try again (reloads the page) as the fix.
export function LoadProblem({ message }) {
  return (
    <div className="loading load-problem" role="alert">
      <p>{message}</p>
      <button type="button" className="pill" onClick={() => window.location.reload()}>Try again</button>
    </div>
  );
}

// Password field with a Show/Hide button, so people can check what they typed before submitting.
export function PasswordInput({ label = 'Password', hint, autoComplete, ...inputProps }) {
  const id = useId();
  const hintId = useId();
  const [shown, setShown] = useState(false);
  return (
    <div className="lbl">
      <label htmlFor={id}>{label}</label>
      <div className="pw-wrap">
        <input
          id={id}
          className="field"
          type={shown ? 'text' : 'password'}
          autoComplete={autoComplete}
          autoCapitalize="none"
          autoCorrect="off"
          spellCheck={false}
          aria-describedby={hint ? hintId : undefined}
          {...inputProps}
        />
        <button
          type="button"
          className="pw-toggle"
          aria-controls={id}
          aria-pressed={shown}
          aria-label={shown ? 'Hide password' : 'Show password'}
          onClick={() => setShown(!shown)}
        >
          {shown ? 'Hide' : 'Show'}
        </button>
      </div>
      {hint && <span id={hintId} className="hint">{hint}</span>}
    </div>
  );
}

// Phone field that formats as you type and stops at 10 digits.
export function PhoneInput({ value, onChange, label = 'Phone' }) {
  return (
    <label className="lbl">{label}
      <input
        className="field"
        type="tel"
        inputMode="tel"
        autoComplete="tel"
        required
        maxLength={14}
        placeholder={PHONE_PLACEHOLDER}
        pattern={PHONE_PATTERN}
        title={`Enter a 10-digit phone number, like ${PHONE_PLACEHOLDER}`}
        value={value}
        onChange={(e) => onChange(formatPhone(e.target.value))}
      />
      <span className="hint">10-digit US number.</span>
    </label>
  );
}

// Real radio inputs, so arrow keys and focus work for free.
export function Segmented({ label, name, options, value, onChange, disabled }) {
  const id = useId();
  return (
    <div className="seg-wrap">
      <span id={id} className="field-label">{label}</span>
      <div role="radiogroup" aria-labelledby={id} className="seg" style={{ gridTemplateColumns: `repeat(${Object.keys(options).length}, minmax(0, 1fr))` }}>
        {Object.entries(options).map(([key, text]) => (
          <label key={key} className={`seg-item${value === key ? ' is-on' : ''}`}>
            <input type="radio" name={name} value={key} checked={value === key} disabled={disabled} onChange={() => onChange(key)} />
            <span>{text}</span>
          </label>
        ))}
      </div>
    </div>
  );
}

// Asks once more before anything is deleted or thrown away.
// autoFocusCancel moves focus to the safe choice when the question appears, so keyboard
// and screen reader users land on it and an accidental Enter doesn't destroy anything.
export function ConfirmRow({ question, onConfirm, onCancel, busy, confirmLabel = 'Delete', cancelLabel = 'Keep it', autoFocusCancel = false }) {
  const cancelRef = useRef(null);
  useEffect(() => {
    if (autoFocusCancel) cancelRef.current?.focus();
  }, [autoFocusCancel]);

  return (
    <div role="alertdialog" aria-label={question} className="confirm">
      <span className="confirm-q">{question}</span>
      <div className="confirm-actions">
        <button type="button" className="pill pill-danger pill-sm" onClick={onConfirm} disabled={busy}>{confirmLabel}</button>
        <button ref={cancelRef} type="button" className="pill pill-plain pill-sm" onClick={onCancel} disabled={busy}>{cancelLabel}</button>
      </div>
    </div>
  );
}

// Native <dialog>: focus trap, Esc, and backdrop come from the browser. CSS makes it a
// full-screen page under 900px, and a centered card or a side panel at 900px and up.
export function Modal({ title, variant = 'form', closeLabel = 'Cancel', onClose, children }) {
  const ref = useRef(null);
  const unmounting = useRef(false);
  const titleId = useId();

  useEffect(() => {
    const dialog = ref.current;
    unmounting.current = false;
    if (!dialog.open) dialog.showModal();
    return () => {
      unmounting.current = true;
      dialog.close();
    };
  }, []);

  return (
    <dialog
      ref={ref}
      className={`modal modal-${variant}`}
      aria-labelledby={titleId}
      onCancel={(e) => {
        e.preventDefault();
        if (e.target === ref.current) onClose();
      }}
      onClose={(e) => {
        // Chrome ignores preventDefault on a second Esc with no click or keypress in between,
        // and closes the dialog itself. Reopen it and let onClose decide, so a form's
        // "Discard changes?" check can't be skipped by pressing Esc twice.
        const dialog = ref.current;
        if (unmounting.current || e.target !== dialog || dialog.open) return;
        dialog.showModal();
        onClose();
      }}
      onClick={(e) => {
        if (e.target === ref.current) onClose();
      }}
    >
      <div className="modal-inner">
        <header className="modal-bar">
          {closeLabel ? <button type="button" className="modal-close" onClick={onClose}>{closeLabel}</button> : <span className="modal-spacer" aria-hidden="true" />}
          <span id={titleId} className="modal-title">{title}</span>
          <span className="modal-spacer" aria-hidden="true" />
        </header>
        {children}
      </div>
    </dialog>
  );
}

export function FormHead({ title, subtitle }) {
  return (
    <div className="form-head">
      <h1>{title}</h1>
      {subtitle && <p>{subtitle}</p>}
    </div>
  );
}

// An on/off switch for dark mode. role="switch" so screen readers announce it as on or off.
export function ThemeSwitch({ dark, onToggle }) {
  return (
    <button type="button" role="switch" aria-checked={dark} className="theme-toggle" onClick={onToggle}>
      <span>Dark mode</span>
      <span className="switch" aria-hidden="true" />
    </button>
  );
}
