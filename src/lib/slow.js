// "Stop waiting" for slow saves. Any action run through useAction (src/lib/errors.js) that takes longer
// than SLOW_AFTER_MS shows a bar with a Stop waiting button (src/components/SlowBar.jsx).
// Stopping only stops waiting: a change already sent may still be saved when it reaches the server.
export const SLOW_AFTER_MS = 3000;

let current = null; // { token, stop } for the slow action on screen, or null
let notice = ''; // shown briefly after someone stops waiting
const listeners = new Set();
const emit = () => listeners.forEach((fn) => fn());

export function subscribeSlow(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

export const slowState = () => ({ current, notice });

export function showSlow(token, stop) {
  current = { token, stop };
  emit();
}

export function hideSlow(token) {
  if (current?.token !== token) return;
  current = null;
  emit();
}

let noticeTimer;
// A short message at the top of the screen, gone after a few seconds.
export function showNotice(text) {
  notice = text;
  clearTimeout(noticeTimer);
  noticeTimer = setTimeout(() => {
    notice = '';
    emit();
  }, 6000);
  emit();
}

export function stopWaiting() {
  if (!current) return;
  current.stop();
  current = null;
  notice = 'Stopped waiting. If the change reaches the server, it will still be saved.';
  clearTimeout(noticeTimer);
  noticeTimer = setTimeout(() => {
    notice = '';
    emit();
  }, 6000);
  emit();
}
