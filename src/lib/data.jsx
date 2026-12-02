import { createContext, useContext, useEffect, useMemo, useState } from 'react';
import { collection, onSnapshot, query, where } from 'firebase/firestore';
import { db } from '../firebase.js';
import { friendlyError } from './errors.js';

const DataContext = createContext(null);
export const useData = () => useContext(DataContext);

const createdMillis = (item) => item.createdAt?.toMillis?.() ?? Date.now();
const oldestFirst = (a, b) => createdMillis(a) - createdMillis(b);
const toRows = (snap) => snap.docs.map((d) => ({ id: d.id, ...d.data() })).sort(oldestFirst);

// A community is small, so live listeners on the three shared collections keep every screen simple and current.
export function DataProvider({ children }) {
  const [members, setMembers] = useState(null);
  const [issues, setIssues] = useState(null);
  const [tasks, setTasks] = useState(null);
  const [loadError, setLoadError] = useState('');

  useEffect(() => {
    const onError = (error) => {
      console.error(error);
      setLoadError(friendlyError(error));
    };
    const listeners = [
      onSnapshot(collection(db, 'members'), (s) => setMembers(toRows(s)), onError),
      onSnapshot(collection(db, 'issues'), (s) => setIssues(toRows(s).reverse()), onError),
      onSnapshot(collection(db, 'tasks'), (s) => setTasks(toRows(s)), onError),
    ];
    return () => listeners.forEach((stop) => stop());
  }, []);

  const value = useMemo(() => {
    const memberById = new Map((members || []).map((m) => [m.id, m]));
    return {
      loading: !members || !issues || !tasks,
      // Why the members, issues or tasks couldn't load, if they couldn't.
      loadError,
      members: members ? [...members].sort((a, b) => a.name.localeCompare(b.name)) : [],
      issues: issues || [],
      tasks: tasks || [],
      memberById,
      tasksFor: (issueId) => (tasks || []).filter((t) => t.issueId === issueId),
      nameOf: (id) => memberById.get(id)?.name || 'A former member',
      // Member Workload Indicator: tasks a member holds across all issues, not counting finished ones.
      activeTaskCount: (id) => (tasks || []).filter((t) => t.assigneeId === id && t.status !== 'done').length,
    };
  }, [members, issues, tasks, loadError]);

  return <DataContext.Provider value={value}>{children}</DataContext.Provider>;
}

// Comments load per task, so comments left behind by a deleted task never show up anywhere.
export function useComments(taskId) {
  const [comments, setComments] = useState(null);
  const [error, setError] = useState('');
  useEffect(() => {
    setComments(null);
    setError('');
    return onSnapshot(
      query(collection(db, 'comments'), where('taskId', '==', taskId)),
      (s) => setComments(toRows(s)),
      (e) => {
        console.error(e);
        setError(`The comments couldn't load. ${friendlyError(e)}`);
      },
    );
  }, [taskId]);
  return { comments, error };
}

export function useOnline() {
  const [online, setOnline] = useState(navigator.onLine);
  useEffect(() => {
    const update = () => setOnline(navigator.onLine);
    window.addEventListener('online', update);
    window.addEventListener('offline', update);
    return () => {
      window.removeEventListener('online', update);
      window.removeEventListener('offline', update);
    };
  }, []);
  return online;
}

// Issue comments load per issue, so comments left behind by a deleted issue never show up anywhere.
export function useIssueComments(issueId) {
  const [comments, setComments] = useState(null);
  const [error, setError] = useState('');
  useEffect(() => {
    setComments(null);
    setError('');
    return onSnapshot(
      query(collection(db, 'issueComments'), where('issueId', '==', issueId)),
      (s) => setComments(toRows(s)),
      (e) => {
        console.error(e);
        setError(`The discussion couldn't load. ${friendlyError(e)}`);
      },
    );
  }, [issueId]);
  return { comments, error };
}
