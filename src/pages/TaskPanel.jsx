import { useState } from 'react';
import { Link, Outlet, useMatch, useNavigate, useParams } from 'react-router-dom';
import { PageNav, useGoBack, usePageLabel } from '../lib/nav-history.jsx';
import { useAuth } from '../lib/auth.jsx';
import { useComments, useData } from '../lib/data.jsx';
import { useAction } from '../lib/errors.js';
import { addComment, deleteComment, deleteTask, updateComment, updateTask } from '../lib/api.js';
import { TakeButton } from '../components/cards.jsx';
import { Avatar, ConfirmRow, DueBadge, ErrorNote, Icons, LockNote, Modal, Segmented, StatusBadge, TASK_STATUS, firstName, formatWhen, workloadLabel } from '../components/ui.jsx';
import VoiceField from '../components/VoiceField.jsx';
import { appendSpeech } from '../lib/speech.js';

function Comment({ comment }) {
  const { user } = useAuth();
  const { nameOf } = useData();
  const [editing, setEditing] = useState(false);
  const [confirming, setConfirming] = useState(false);
  const [text, setText] = useState(comment.text);
  const { busy, error, run } = useAction();
  const mine = comment.authorId === user.uid;
  const name = nameOf(comment.authorId);

  const save = (e) => {
    e.preventDefault();
    run(async () => {
      await updateComment(comment.id, text.trim());
      setEditing(false);
    });
  };

  return (
    <li className="comment">
      <div className="comment-head">
        <Avatar id={comment.authorId} name={name} size={32} />
        <span className="comment-who">
          <strong>{name}{mine && ' (you)'}</strong>
          <span>{formatWhen(comment.createdAt)}</span>
        </span>
        {mine && !editing && !confirming && (
          <span className="comment-actions">
            <button type="button" className="textlink small" onClick={() => { setText(comment.text); setEditing(true); }}>Edit</button>
            <button type="button" className="textlink small danger" onClick={() => setConfirming(true)}>Delete</button>
          </span>
        )}
      </div>
      {editing ? (
        <form className="comment-edit" aria-label="Edit comment" onSubmit={save}>
          <label className="sr-only" htmlFor={`edit-${comment.id}`}>Comment</label>
          <textarea id={`edit-${comment.id}`} className="field" rows={3} required maxLength={2000} value={text} onChange={(e) => setText(e.target.value)} />
          <div className="row-gap">
            <button type="submit" className="pill pill-sm" disabled={busy}>Save</button>
            <button type="button" className="textlink small" onClick={() => setEditing(false)}>Cancel</button>
          </div>
        </form>
      ) : (
        <p className="comment-text">{comment.text}</p>
      )}
      {confirming && (
        <ConfirmRow
          question="Delete this comment?"
          busy={busy}
          onConfirm={() => run(() => deleteComment(comment.id))}
          onCancel={() => setConfirming(false)}
        />
      )}
      <ErrorNote>{error}</ErrorNote>
    </li>
  );
}

function Comments({ taskId }) {
  const { user } = useAuth();
  const { comments, error: loadError } = useComments(taskId);
  const [draft, setDraft] = useState('');
  const { busy, error, run } = useAction();

  const post = (e) => {
    e.preventDefault();
    run(async () => {
      await addComment(user.uid, taskId, draft.trim());
      setDraft('');
    });
  };

  const count = comments?.length ?? 0;
  return (
    <section aria-labelledby="h-comments" className="comments">
      <div className="row-baseline">
        <h2 id="h-comments">Comments</h2>
        <span className="muted">{count} {count === 1 ? 'comment' : 'comments'}</span>
      </div>
      <ErrorNote>{loadError}</ErrorNote>
      {comments && count > 0 && (
        <ul className="comment-list">
          {comments.map((c) => <Comment key={c.id} comment={c} />)}
        </ul>
      )}
      <form className="comment-form" aria-label="Add a comment" onSubmit={post}>
        <label className="sr-only" htmlFor="new-comment">Add a comment</label>
        <VoiceField onText={(words) => setDraft((v) => appendSpeech(v, words, 2000))} label="Dictate a comment">
          <input id="new-comment" className="field" type="text" required maxLength={2000} placeholder="Add a comment" value={draft} onChange={(e) => setDraft(e.target.value)} />
        </VoiceField>
        <button type="submit" className="pill" disabled={busy || !draft.trim()}>Post</button>
      </form>
      <ErrorNote>{error}</ErrorNote>
      <span className="muted-sm">Everyone can comment. Only the author can edit or delete their comment.</span>
    </section>
  );
}

export default function TaskPanel() {
  const { issueId, taskId } = useParams();
  const { user } = useAuth();
  const { tasks, issues, members, nameOf, activeTaskCount } = useData();
  const navigate = useNavigate();
  const [confirming, setConfirming] = useState(false);
  const { busy, error, run } = useAction();

  // After deleting, go to the task's issue. Esc or clicking outside goes back to where you came from.
  const close = () => navigate(`/issues/${issueId}`, { replace: true });
  const goBack = useGoBack(`/issues/${issueId}`);
  const task = tasks.find((t) => t.id === taskId);
  const issue = issues.find((i) => i.id === issueId);
  // Only when the task itself is on top: the edit form over it names itself instead.
  const onTop = Boolean(useMatch('/issues/:issueId/tasks/:taskId'));
  usePageLabel(onTop ? task?.title : null);
  const up = { to: `/issues/${issueId}`, label: `Issue (${issue?.title || 'this issue'})` };

  if (!task) {
    return (
      <Modal title="Task" variant="panel" closeLabel={null} onClose={goBack}>
        <div className="panel-body gone">
          <PageNav up={up} />
          <h1>This task is gone.</h1>
          <p className="muted">It's no longer on the board.</p>
        </div>
      </Modal>
    );
  }

  const mine = task.assigneeId === user.uid;
  const issueOwner = issue?.ownerId === user.uid;
  // Only the task's creator or its issue's owner can edit or delete it. Holding it only lets you update its status.
  const manages = task.createdBy === user.uid || issueOwner;
  const assigneeName = task.assigneeId ? nameOf(task.assigneeId) : null;
  const creatorName = task.createdBy === user.uid ? 'you' : nameOf(task.createdBy);
  const ownerName = issueOwner ? 'you' : nameOf(issue?.ownerId);
  const whoCanEdit = task.createdBy === issue?.ownerId
    ? `Only ${creatorName}, who created this task and owns the issue, can edit or delete it.`
    : `Only the person who created this task (${creatorName}) or the issue's owner (${ownerName}) can edit or delete it.`;

  const setStatus = (status) => run(() => updateTask(task.id, { status }));
  const giveBack = () => run(() => updateTask(task.id, { assigneeId: null, status: 'todo' }));
  const reassign = (e) => {
    const assigneeId = e.target.value || null;
    run(() => updateTask(task.id, assigneeId ? { assigneeId } : { assigneeId, status: 'todo' }));
  };
  const remove = () => run(async (waiting) => {
    await deleteTask(task.id);
    if (waiting()) close();
  });

  return (
    <Modal title={task.title} variant="panel" closeLabel={null} onClose={goBack}>
      <div className="panel-body">
        {onTop && <PageNav up={up} className="page-nav-panel" />}
        <section aria-label="Task" className="stack">
          <div className="row-badges">
            <StatusBadge status={task.status} />
            <DueBadge item={task} />
          </div>
          <h1>{task.title}</h1>
          {task.assigneeId ? (
            <Link to={mine ? '/me' : `/members/${task.assigneeId}`} className="assignee-chip">
              <Avatar id={task.assigneeId} name={assigneeName} size={36} />
              Assigned to {mine ? 'you' : assigneeName}
            </Link>
          ) : (
            <div className="take-box">
              <span className="muted">No one yet. Take it and it's yours.</span>
              <TakeButton taskId={task.id} />
            </div>
          )}
          <div className="desc-card">
            <span className="field-label">Description</span>
            <p className="preline">{task.description || 'No description yet.'}</p>
            <span className="muted-sm">
              Part of <Link to={`/issues/${issueId}`}>{issue?.title || 'this issue'}</Link> · created by {nameOf(task.createdBy)}
            </span>
          </div>

          {mine && (
            <div className="owner-box">
              <Segmented label="Update status" name="task-status" options={TASK_STATUS} value={task.status} onChange={setStatus} disabled={busy} />
              <div className="row-gap">
                <button type="button" className="textlink" onClick={giveBack} disabled={busy}>Give it back</button>
              </div>
              {!manages && <LockNote>You hold this task, so you can update its status or give it back. {whoCanEdit}</LockNote>}
            </div>
          )}
          {manages && (
            <div className="owner-box">
              {!mine && (
                <label className="lbl">
                  Assigned to
                  <select className="field select" value={task.assigneeId ?? ''} onChange={reassign} disabled={busy}>
                    <option value="">Unassigned</option>
                    {/* Member Workload Indicator */}
                    {members.map((m) => <option key={m.id} value={m.id}>{m.id === user.uid ? `${m.name} (you)` : m.name} {workloadLabel(activeTaskCount(m.id))}</option>)}
                  </select>
                </label>
              )}
              {!confirming ? (
                <div className="row-gap">
                  <Link to="edit" className="textlink">Edit task<Icons.chevron /></Link>
                  <button type="button" className="textlink danger" onClick={() => setConfirming(true)}>Delete task</button>
                </div>
              ) : (
                <ConfirmRow question="Delete this task for everyone?" busy={busy} onConfirm={remove} onCancel={() => setConfirming(false)} />
              )}
            </div>
          )}
          <ErrorNote>{error}</ErrorNote>
          {!manages && !mine && (
            <div className="lock-box"><LockNote>{whoCanEdit}</LockNote></div>
          )}
        </section>
        <Comments taskId={task.id} />
      </div>
      <Outlet />
    </Modal>
  );
}
