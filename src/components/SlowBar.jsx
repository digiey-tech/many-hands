import { useSyncExternalStore } from 'react';
import { slowState, stopWaiting, subscribeSlow } from '../lib/slow.js';

let snapshot = slowState();
const getSnapshot = () => {
  const next = slowState();
  if (next.current !== snapshot.current || next.notice !== snapshot.notice) snapshot = next;
  return snapshot;
};

// Shown when a save is taking longer than usual, with a way to stop waiting for it.
export default function SlowBar() {
  const { current, notice } = useSyncExternalStore(subscribeSlow, getSnapshot);
  if (!current && !notice) return null;
  return (
    <div role="status" className="slow-bar">
      {current ? (
        <>
          <span>This is taking longer than usual.</span>
          <button type="button" className="pill pill-sm pill-plain" onClick={stopWaiting}>Stop waiting</button>
        </>
      ) : (
        <span>{notice}</span>
      )}
    </div>
  );
}
