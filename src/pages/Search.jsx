import { useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { COMMUNITY_NAME } from '../firebase.config.js';
import { useAuth } from '../lib/auth.jsx';
import { useData } from '../lib/data.jsx';
import { friendlyError } from '../lib/errors.js';
import { appendSpeech, speechSupported } from '../lib/speech.js';
import { TopBar } from '../components/Layout.jsx';
import { IssueCard, taskPath } from '../components/cards.jsx';
import { Avatar, DueBadge, ErrorNote, Icons, StatusBadge } from '../components/ui.jsx';
import VoiceField from '../components/VoiceField.jsx';

const MAX_QUESTION = 300;
const EXAMPLES = [
  'Tasks that still need someone this week',
  'What am I working on?',
  'Anything to do with food or meals?',
  'Which issues are overdue?',
  'Who is helping with the winter coat drive?',
  'Ways to help kids in the neighborhood',
];

export default function Search() {
  const { member } = useAuth();
  const { members, issues, tasks, nameOf } = useData();
  const [question, setQuestion] = useState('');
  const [result, setResult] = useState(null);
  const [asked, setAsked] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  // The search in flight, so Cancel can stop it.
  const running = useRef(null);
  const inputRef = useRef(null);
  const issueTitle = (id) => issues.find((i) => i.id === id)?.title;

  // Leaving the page stops a search that's still running.
  useEffect(() => () => running.current?.abort(), []);

  // Arriving by the "/" shortcut puts the cursor straight in the box.
  const focusRequest = useLocation().state?.focus;
  useEffect(() => {
    if (focusRequest) inputRef.current?.focus();
  }, [focusRequest]);

  const search = async (text) => {
    const q = text.trim();
    if (!q || busy) return;
    const controller = new AbortController();
    running.current = controller;
    setQuestion(q);
    setAsked(q);
    setResult(null);
    setError('');
    setBusy(true);
    try {
      // Loaded on first search, so the AI SDK never slows down the rest of the app.
      const { aiSearch } = await import('../lib/ai-search.js');
      const found = await aiSearch(q, { members, issues, tasks, me: member }, { signal: controller.signal });
      if (!controller.signal.aborted) setResult(found);
    } catch (e) {
      if (!controller.signal.aborted) setError(friendlyError(e));
    } finally {
      if (running.current === controller) {
        running.current = null;
        setBusy(false);
      }
    }
  };

  // Stops the search and keeps the question, so it can be fixed and asked again.
  const cancel = () => {
    running.current?.abort();
    running.current = null;
    setBusy(false);
    inputRef.current?.focus();
  };

  const submit = (e) => {
    e.preventDefault();
    search(question);
  };

  // A spoken question is searched straight away: no need to tap Search as well.
  const spoken = (words) => search(appendSpeech('', words, MAX_QUESTION));

  const found = result && (result.issues.length + result.tasks.length + result.members.length);

  return (
    <>
      <TopBar>AI search</TopBar>
      <section className="hero enter">
        <p className="eyebrow">{COMMUNITY_NAME}</p>
        <h1 className="display">Ask anything.</h1>
        <p className="lede">
          Search issues, tasks and people in plain words.{speechSupported ? ' Type, or tap the mic and speak.' : ''}
        </p>
      </section>

      <section className="band band-alt band-fill" aria-label="AI search">
        <div className="band-inner ai-search">
          <form role="search" className="ai-form" onSubmit={submit}>
            <label className="sr-only" htmlFor="ai-question">Ask a question about the community</label>
            <VoiceField onText={spoken} label="Ask by voice">
              <input
                id="ai-question"
                ref={inputRef}
                type="search"
                className="field"
                placeholder="e.g. Unclaimed tasks due this week"
                autoComplete="off"
                enterKeyHint="search"
                maxLength={MAX_QUESTION}
                value={question}
                onChange={(e) => setQuestion(e.target.value)}
              />
            </VoiceField>
            {busy ? (
              <button type="button" className="pill pill-plain" onClick={cancel}>Cancel</button>
            ) : (
              <button type="submit" className="pill" disabled={!question.trim()}>Search</button>
            )}
          </form>

          {!result && !busy && (
            <div className="ai-examples">
              <span className="muted-sm">Try asking</span>
              <div className="chip-row">
                {EXAMPLES.map((text) => (
                  <button key={text} type="button" className="chip" onClick={() => search(text)}>{text}</button>
                ))}
              </div>
            </div>
          )}

          <div aria-live="polite" className="ai-results">
            {busy && <p className="muted ai-thinking">Looking through {issues.length} issues and {tasks.length} tasks…</p>}
            <ErrorNote>{error}</ErrorNote>

            {result && !busy && (
              <>
                <div className="ai-answer">
                  <span className="ai-label"><SparkIcon /> AI answer for “{asked}”</span>
                  <p>{result.answer || (found ? 'Here is what matched.' : 'Nothing matched that search.')}</p>
                  <button type="button" className="textlink small" onClick={() => { setResult(null); setQuestion(''); inputRef.current?.focus(); }}>
                    New search
                  </button>
                </div>

                {result.tasks.length > 0 && (
                  <section aria-labelledby="ai-h-tasks" className="ai-group">
                    <h2 id="ai-h-tasks" className="ai-group-head">Tasks <span className="group-count">{result.tasks.length}</span></h2>
                    <ul className="ai-list">
                      {result.tasks.map((task) => (
                        <li key={task.id}>
                          <Link to={taskPath(task)} className="card ai-row">
                            <span className="muted-sm">{issueTitle(task.issueId)}</span>
                            <strong>{task.title}</strong>
                            <span className="ai-row-meta">
                              <StatusBadge status={task.status} />
                              <DueBadge item={task} />
                              <span className="muted-sm">{task.assigneeId ? nameOf(task.assigneeId) : 'No one yet'}</span>
                            </span>
                          </Link>
                        </li>
                      ))}
                    </ul>
                  </section>
                )}

                {result.issues.length > 0 && (
                  <section aria-labelledby="ai-h-issues" className="ai-group">
                    <h2 id="ai-h-issues" className="ai-group-head">Issues <span className="group-count">{result.issues.length}</span></h2>
                    <div className="grid grid-issues">
                      {result.issues.map((issue) => <IssueCard key={issue.id} issue={issue} />)}
                    </div>
                  </section>
                )}

                {result.members.length > 0 && (
                  <section aria-labelledby="ai-h-members" className="ai-group">
                    <h2 id="ai-h-members" className="ai-group-head">People <span className="group-count">{result.members.length}</span></h2>
                    <ul className="ai-list">
                      {result.members.map((m) => (
                        <li key={m.id}>
                          <Link to={m.id === member.id ? '/me' : `/members/${m.id}`} className="card ai-row ai-person">
                            <Avatar id={m.id} name={m.name} size={40} />
                            <strong>{m.name}{m.id === member.id ? ' (you)' : ''}</strong>
                            <Icons.chevron />
                          </Link>
                        </li>
                      ))}
                    </ul>
                  </section>
                )}
              </>
            )}
          </div>
          <p className="muted-sm ai-footnote">AI answers can be wrong. Open an item to check the details.</p>
        </div>
      </section>
    </>
  );
}

function SparkIcon() {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z" />
      <path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z" />
    </svg>
  );
}
