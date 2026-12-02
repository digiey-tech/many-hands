import { useCallback, useRef, useState } from 'react';
import { SLOW_AFTER_MS, hideSlow, showSlow } from './slow.js';

// Every message says what went wrong and what to do about it.
const CHECK_CONNECTION = "Couldn't reach the server. Check your internet connection, then try again.";
const WRONG_LOGIN = 'The email or password is wrong. Check both for typos, or use "Forgot your password?" to reset it.';
const LOG_IN_AGAIN = 'Your login has expired. Log out, then log back in.';

const MESSAGES = {
  // Logging in and signing up
  'auth/email-already-in-use': 'That email already has an account. Log in instead, or sign up with a different email.',
  'auth/invalid-email': 'That email address isn\'t valid. Check it for typos, like a missing "@" or an extra space.',
  'auth/missing-email': 'The email is empty. Enter your email, then try again.',
  'auth/missing-password': 'The password is empty. Enter your password, then try again.',
  'auth/weak-password': 'That password is too weak. Use at least 8 characters.',
  'auth/wrong-password': WRONG_LOGIN,
  'auth/invalid-credential': WRONG_LOGIN,
  'auth/invalid-login-credentials': WRONG_LOGIN,
  'auth/user-not-found': WRONG_LOGIN,
  'auth/user-disabled': 'This account has been switched off in Firebase. Ask an organizer to turn it back on.',
  'auth/too-many-requests': 'Too many attempts from this device, so Firebase paused them. Wait a few minutes, then try again.',
  'auth/network-request-failed': CHECK_CONNECTION,
  'auth/user-token-expired': LOG_IN_AGAIN,
  'auth/requires-recent-login': 'This change needs a recent login. Enter your password (or log out and back in), then try again.',
  'auth/operation-not-allowed': 'Email and password login is turned off for this app. An organizer needs to turn it on in the Firebase console (Authentication › Sign-in method).',
  // Reading and saving data
  'permission-denied': 'You\'re not allowed to make this change. Who can edit it may have changed (for example, someone else took the task). Reload the page to see the latest, and ask the owner if it needs changing.',
  unauthenticated: LOG_IN_AGAIN,
  unavailable: CHECK_CONNECTION,
  'deadline-exceeded': 'The server took too long to answer. Check your internet connection, then try again.',
  'not-found': 'This was deleted by someone else. Go back to see what\'s still there.',
  aborted: 'Someone else changed this at the same moment. Try again.',
  'already-exists': 'This already exists. Reload the page to see it.',
  'resource-exhausted': 'The app has hit its Firebase usage limit for now. Wait a few minutes and try again. If it keeps happening, tell an organizer.',
  'failed-precondition': 'The server couldn\'t do this right now. Reload the page, then try again.',
  'invalid-argument': 'Something you entered isn\'t allowed (for example, an empty title or a text that\'s too long). Check each field, then try again.',
  cancelled: 'This was cancelled before it finished. Try again.',
  // The app's own checks
  'app/offline': 'You\'re offline, so this can\'t be saved. Reconnect to the internet, then try again.',
  'app/already-taken': 'Someone else took this task a moment before you. Pick another task that still needs someone.',
  'app/invalid-conversation': 'This conversation couldn\'t be opened. Go back to Members and tap Message on the person\'s profile again.',
  'app/invalid-chat-message': 'Messages must be 1 to 2,000 characters. Add some text or shorten it, then send again.',
  'app/chat-not-allowed': 'You\'re not part of this conversation, so you can\'t send messages in it. Open Messages to see your own conversations.',
};

// Firebase codes arrive as 'permission-denied' or 'firestore/permission-denied'.
const codeOf = (error) => String(error?.code || '').replace(/^firestore\//, '');

export function friendlyError(error) {
  const code = codeOf(error);
  if (MESSAGES[code]) return MESSAGES[code];
  if (error?.friendly) return error.friendly;
  return `Something unexpected went wrong${code ? ` (error code: ${code})` : ''}. Try again. If it keeps happening, reload the page and tell an organizer${code ? ' that code' : ' what you were doing'}.`;
}

// Runs an async action and tracks its busy and error state for the button that started it.
// If it takes a while, a "Stop waiting" bar appears (src/components/SlowBar.jsx); stopping frees the button
// and ignores the outcome, though a change already sent may still be saved.
export function useAction() {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const latest = useRef(0);
  const run = useCallback(async (action) => {
    const id = ++latest.current;
    const token = {};
    const waiting = () => latest.current === id;
    setBusy(true);
    setError('');
    const timer = setTimeout(() => {
      if (waiting()) {
        showSlow(token, () => {
          latest.current += 1;
          setBusy(false);
        });
      }
    }, SLOW_AFTER_MS);
    try {
      // The action gets waiting(): after someone stops waiting it's false, so the action shouldn't move them elsewhere.
      const result = await action(waiting);
      return waiting() ? result : undefined;
    } catch (e) {
      console.error(e);
      if (waiting()) setError(friendlyError(e));
      return undefined;
    } finally {
      clearTimeout(timer);
      hideSlow(token);
      if (waiting()) setBusy(false);
    }
  }, []);
  return { busy, error, setError, run };
}
