// Where you came from, so every page can offer "Back (that page)" and, when that wasn't its parent,
// "Up (the parent)". The same rules as the mobile app (mobile/lib/ui/nav.dart).
//
// Browsers don't let a page read its history, so this keeps its own list of the screens visited in this
// tab (by React Router's location key), plus the name each page gave itself with usePageLabel().
import { createContext, useCallback, useContext, useEffect, useLayoutEffect, useMemo, useState } from 'react';
import { Link, useLocation, useNavigate, useNavigationType } from 'react-router-dom';
import { Icons } from '../components/ui.jsx';

const NavHistory = createContext(null);

// A screen's id. The location key alone isn't enough: every address typed into the browser gets the key
// 'default', so the address is part of the id too.
const idOf = (location) => `${location.key}|${location.pathname}`;

export function NavHistoryProvider({ defaultLabel, children }) {
  const location = useLocation();
  const type = useNavigationType();
  const [stack, setStack] = useState([]);
  const [labels, setLabels] = useState({});

  useLayoutEffect(() => {
    const entry = { key: idOf(location), pathname: location.pathname };
    setStack((current) => {
      if (current.at(-1)?.key === entry.key) return current;
      if (type === 'PUSH') return [...current, entry];
      if (type === 'REPLACE') return [...current.slice(0, -1), entry];
      // Browser back/forward: find the entry we've returned to, or start over if it's unknown.
      const index = current.findIndex((e) => e.key === entry.key);
      return index >= 0 ? current.slice(0, index + 1) : [entry];
    });
  }, [location, type]);

  const setLabel = useCallback((key, label) => {
    setLabels((current) => (current[key] === label ? current : { ...current, [key]: label }));
  }, []);

  const value = useMemo(() => {
    const previous = stack.length > 1 && stack.at(-1)?.key === idOf(location) ? stack.at(-2) : null;
    return {
      previous: previous && { pathname: previous.pathname, label: labels[previous.key] || defaultLabel(previous.pathname) },
      setLabel,
      currentKey: idOf(location),
    };
  }, [stack, labels, location, setLabel, defaultLabel]);

  return <NavHistory.Provider value={value}>{children}</NavHistory.Provider>;
}

/** Names the current page, so the next page's Back button can say "Back (this name)". */
export function usePageLabel(label) {
  const { setLabel, currentKey } = useContext(NavHistory);
  useEffect(() => {
    if (label) setLabel(currentKey, label);
  }, [label, currentKey, setLabel]);
}

/** Back to the previous screen if there is one in this tab, otherwise to fallback (the parent). */
export function useGoBack(fallback) {
  const { previous } = useContext(NavHistory);
  const navigate = useNavigate();
  return useCallback(() => (previous ? navigate(-1) : navigate(fallback)), [previous, navigate, fallback]);
}

/**
 * The labelled Back and Up buttons. up = { to, label }: the page's parent. Back appears when there's a
 * previous screen in this tab; Up appears when that previous screen isn't the parent.
 */
export function PageNav({ up, className = '' }) {
  const { previous } = useContext(NavHistory);
  const navigate = useNavigate();
  const showUp = up && previous?.pathname !== up.to;
  if (!previous && !showUp) return null;
  return (
    <nav className={`page-nav ${className}`} aria-label="Go back or up">
      {previous && (
        <button type="button" className="page-nav-link" onClick={() => navigate(-1)} title={`Go back to ${previous.label}`}>
          <Icons.chevronLeft />
          <span>Back ({previous.label})</span>
        </button>
      )}
      {showUp && (
        <Link to={up.to} className="page-nav-link" title={`Go up to ${up.label}`}>
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="M12 19V5" />
            <path d="M6 11l6-6 6 6" />
          </svg>
          <span>{up.label}</span>
        </Link>
      )}
    </nav>
  );
}
