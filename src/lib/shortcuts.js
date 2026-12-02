// Keyboard shortcuts. They only work when you aren't typing in a box, and never with Ctrl, Cmd or Alt held,
// so they can't clash with typing or with the browser's own shortcuts. The Shortcuts page lists them from here.
import { useEffect } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { showNotice } from './slow.js';

// For the Shortcuts page. Page numbers follow the menu, so they're listed from the menu itself.
export const ACTION_SHORTCUTS = [
  { keys: ['/'], label: 'Open AI search, ready to type' },
  { keys: ['N'], label: 'Start a new issue' },
  { keys: ['T'], label: "Add a task to the issue you're looking at" },
  { keys: ['E'], label: "Edit the issue or task you're looking at (if you're allowed to)" },
  { keys: ['?'], label: 'Show this list of shortcuts' },
  { keys: ['Esc'], label: 'Close a form or panel, or go back' },
];

const isTyping = (el) => Boolean(el?.closest?.('input, textarea, select, [contenteditable="true"]'));

// links: the menu's links in order (1 = first). canEditTask(taskId) says whether E may edit that task.
export function useKeyboardShortcuts({ links, canEditTask, whoCanEditTask }) {
  const navigate = useNavigate();
  const location = useLocation();
  const { pathname } = location;

  useEffect(() => {
    const onKey = (e) => {
      if (e.defaultPrevented || e.ctrlKey || e.metaKey || e.altKey || isTyping(e.target)) return;
      const dialogOpen = Boolean(document.querySelector('dialog[open]'));
      const match = pathname.match(/^\/issues\/([^/]+)(?:\/tasks\/([^/]+))?/);
      const issueId = match && match[1] !== 'new' ? match[1] : null;
      const taskId = match?.[2] && match[2] !== 'new' ? match[2] : null;
      const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;

      const act = () => {
        if (/^[1-9]$/.test(key)) {
          const link = links[Number(key) - 1];
          if (!link) return false;
          navigate(link.to);
          return true;
        }
        switch (key) {
          case '/':
            navigate('/search', { state: { focus: Date.now() } });
            return true;
          case 'n':
            navigate('/issues/new');
            return true;
          case 't':
            if (issueId) navigate(`/issues/${issueId}/tasks/new`);
            else showNotice('T adds a task to an issue, so open an issue first (press 2 for Issues), then press T.');
            return true;
          case 'e':
            if (taskId) {
              if (canEditTask(taskId)) navigate(`/issues/${issueId}/tasks/${taskId}/edit`);
              else showNotice(`You can't edit this task. ${whoCanEditTask(taskId)}`);
            } else if (issueId) {
              navigate(`/issues/${issueId}/edit`);
            } else {
              showNotice('E edits the issue or task on screen, so open one first, then press E.');
            }
            return true;
          case '?':
            navigate('/shortcuts');
            return true;
          case 'Escape':
            // Open forms and panels close themselves on Esc. On other inner pages, Esc goes back, but never
            // from a menu page or from the first page opened (that would leave the website).
            if (dialogOpen || links.some((l) => l.to === pathname) || location.key === 'default') return false;
            navigate(-1);
            return true;
          default:
            return false;
        }
      };
      if (act()) e.preventDefault();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [navigate, location, pathname, links, canEditTask, whoCanEditTask]);
}
