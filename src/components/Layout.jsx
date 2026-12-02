import { useEffect } from 'react';
import { NavLink, Outlet, useLocation } from 'react-router-dom';
import { useAuth } from '../lib/auth.jsx';
import { useData, useOnline } from '../lib/data.jsx';
import { useTheme } from '../lib/theme.jsx';
import { useKeyboardShortcuts } from '../lib/shortcuts.js';
import AssistantMount from '../assistant/index.jsx';
import { Avatar, Icons, LoadProblem, Loading, Logo } from './ui.jsx';

const LINKS = [
  { to: '/', label: 'Home', icon: Icons.home, end: true },
  { to: '/issues', label: 'Issues', icon: Icons.issues },
  { to: '/calendar', label: 'Calendar', icon: Icons.calendar },
  { to: '/members', label: 'Members', icon: Icons.members },
  { to: '/messages', label: 'Messages', icon: Icons.messages },
  { to: '/chat', label: 'Chat', icon: Icons.chat },
  { to: '/me', label: 'Me', icon: Icons.me },
];
const ADMIN_LINK = { to: '/admin', label: 'Admin', icon: Icons.admin };
const ADMIN_LINKS = [...LINKS, ADMIN_LINK];

// The menu, in order. Keyboard shortcuts 1-8 follow this order.
export const menuLinks = (isAdmin) => (isAdmin ? ADMIN_LINKS : LINKS);

// One <nav>: a bottom bar under 900px, a left sidebar from 900px up.
export default function Layout() {
  const { user, member, isAdmin } = useAuth();
  const { dark, toggle } = useTheme();
  const links = menuLinks(isAdmin);
  const { loading, loadError, tasks, issues, nameOf } = useData();

  // Only a task's creator or its issue's owner can edit it (the same rule as firestore.rules).
  const taskInfo = (taskId) => {
    const task = tasks.find((t) => t.id === taskId);
    const issue = task && issues.find((i) => i.id === task.issueId);
    return { task, ownerId: issue?.ownerId };
  };
  useKeyboardShortcuts({
    links,
    canEditTask: (taskId) => {
      const { task, ownerId } = taskInfo(taskId);
      return Boolean(task) && (task.createdBy === user.uid || ownerId === user.uid);
    },
    whoCanEditTask: (taskId) => {
      const { task, ownerId } = taskInfo(taskId);
      if (!task) return 'It may have been deleted.';
      if (task.createdBy === ownerId) return `Only ${nameOf(ownerId)}, who created it and owns the issue, can edit it.`;
      return `Only ${nameOf(task.createdBy)} (who created it) or ${nameOf(ownerId)} (the issue's owner) can edit it.`;
    },
  });
  const online = useOnline();
  const { pathname } = useLocation();

  // Scroll to the top on a new page, but not when a dialog opens over the current one.
  const page = pathname.replace(/\/(tasks\/.*|edit|new)$/, '');
  useEffect(() => {
    // 'instant', so the CSS smooth scrolling for in-page links doesn't animate a page change.
    window.scrollTo({ top: 0, behavior: 'instant' });
  }, [page]);

  return (
    <div className="shell">
      <aside className="sidebar">
        <NavLink to="/" className="brand">
          <Logo size={30} />
          Many Hands
        </NavLink>
        <nav aria-label="Main" className="nav-links" style={{ gridTemplateColumns: `repeat(${links.length}, minmax(0, 1fr))` }}>
          {links.map(({ to, label, icon: Icon, end }) => (
            <NavLink key={to} to={to} end={end} className="nav-link">
              <Icon />
              {label}
            </NavLink>
          ))}
        </nav>
        <button type="button" className="sidebar-theme" role="switch" aria-checked={dark} onClick={toggle}>
          {dark ? <Icons.sun /> : <Icons.moon />}
          {dark ? 'Light mode' : 'Dark mode'}
        </button>
        {member && (
          <NavLink to="/me" className="sidebar-me">
            <Avatar id={member.id} name={member.name} size={32} />
            <span>{member.name}</span>
          </NavLink>
        )}
      </aside>
      <main className="content">
        {!online && (
          <div role="status" className="offline-pill">
            <Icons.offline />
            You're offline. What you've already seen is saved on this device.
          </div>
        )}
        {loadError && loading ? <LoadProblem message={`The community's members, issues and tasks couldn't load. ${loadError}`} /> : loading ? <Loading /> : <Outlet />}
      </main>
      {!loading && <AssistantMount />}
    </div>
  );
}

// The small centered title bar at the top of each mobile screen.
export function TopBar({ children }) {
  return <header className="topbar">{children}</header>;
}
