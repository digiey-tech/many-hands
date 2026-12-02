import { useAuth } from '../lib/auth.jsx';
import { PageNav, usePageLabel } from '../lib/nav-history.jsx';
import { ACTION_SHORTCUTS } from '../lib/shortcuts.js';
import { menuLinks } from '../components/Layout.jsx';
import { TopBar } from '../components/Layout.jsx';

function Keys({ keys }) {
  return (
    <span className="shortcut-keys">
      {keys.map((k, i) => (
        <span key={k}>{i > 0 && <span className="muted-sm"> or </span>}<kbd>{k}</kbd></span>
      ))}
    </span>
  );
}

export default function Shortcuts() {
  const { isAdmin } = useAuth();
  usePageLabel('Keyboard shortcuts');
  const pages = menuLinks(isAdmin).map((link, i) => ({ keys: [String(i + 1)], label: `Go to ${link.label}` }));
  return (
    <>
      <TopBar>
        <span className="topbar-title">Keyboard shortcuts</span>
      </TopBar>
      <PageNav up={{ to: '/me', label: 'Me' }} />
      <section className="hero enter">
        <h1 className="display">Keyboard shortcuts.</h1>
        <p className="lede">Press a key to jump straight there. Shortcuts work whenever you're not typing in a box.</p>
      </section>
      <section className="band band-alt" aria-labelledby="h-actions">
        <div className="band-inner narrow stack-md">
          <h2 id="h-actions" className="headline-sm">Actions.</h2>
          <dl className="shortcut-list">
            {ACTION_SHORTCUTS.map((s) => (
              <div key={s.label}><dt><Keys keys={s.keys} /></dt><dd>{s.label}</dd></div>
            ))}
          </dl>
        </div>
      </section>
      <section className="band" aria-labelledby="h-pages">
        <div className="band-inner narrow stack-md">
          <h2 id="h-pages" className="headline-sm">Pages.</h2>
          <p className="muted">The numbers follow the order of the menu.</p>
          <dl className="shortcut-list">
            {pages.map((s) => (
              <div key={s.label}><dt><Keys keys={s.keys} /></dt><dd>{s.label}</dd></div>
            ))}
          </dl>
        </div>
      </section>
    </>
  );
}
