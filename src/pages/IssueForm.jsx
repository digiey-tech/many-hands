import { useRef, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { PageNav, useGoBack, usePageLabel } from '../lib/nav-history.jsx';
import { useAuth } from '../lib/auth.jsx';
import { useData } from '../lib/data.jsx';
import { useAction } from '../lib/errors.js';
import { createIssue, updateIssue } from '../lib/api.js';
import { hasUnsavedChanges } from '../lib/forms.js';
import { Avatar, ConfirmRow, ErrorNote, FormHead, ISSUE_STATUS, Modal, Segmented, firstName } from '../components/ui.jsx';
import VoiceField from '../components/VoiceField.jsx';
import { appendSpeech } from '../lib/speech.js';

export default function IssueForm() {
  const { issueId } = useParams();
  const { user, member } = useAuth();
  const { issues, nameOf } = useData();
  const navigate = useNavigate();
  const issue = issues.find((i) => i.id === issueId);
  const isEdit = Boolean(issueId);
  const isOwner = !isEdit || issue?.ownerId === user.uid;
  const [title, setTitle] = useState(issue?.title || '');
  const [description, setDescription] = useState(issue?.description || '');
  const [status, setStatus] = useState(issue?.status || 'open');
  const [dueDate, setDueDate] = useState(issue?.dueDate || '');
  const { busy, error, run } = useAction();

  // What the form opened with, kept so closing can tell whether anything was changed.
  const initial = useRef({ title, description, status, dueDate }).current;
  const [discarding, setDiscarding] = useState(false);
  const dirty = hasUnsavedChanges(initial, { title, description, status, dueDate });

  const close = useGoBack(isEdit ? `/issues/${issueId}` : '/issues');
  usePageLabel(isEdit ? 'Edit issue' : 'New issue');
  // Cancel, Esc and a backdrop click all come through here. A successful save calls close() directly.
  const requestClose = () => (dirty ? setDiscarding(true) : close());

  if (isEdit && !issue) {
    return (
      <Modal title="Edit issue" onClose={close}>
        <FormHead title="This issue is gone." />
      </Modal>
    );
  }

  const submit = (e) => {
    e.preventDefault();
    const values = { title: title.trim(), description: description.trim(), status, dueDate: dueDate || null };
    run(async (waiting) => {
      if (isEdit) {
        await updateIssue(issueId, values);
        if (waiting()) close();
      } else {
        const id = await createIssue(user.uid, values);
        if (waiting()) navigate(`/issues/${id}`, { replace: true });
      }
    });
  };

  return (
    <Modal title={isEdit ? 'Edit issue' : 'New issue'} onClose={requestClose}>
      <FormHead
        title={isEdit ? 'Edit issue.' : 'New issue.'}
        subtitle={!isEdit ? 'Start something the group can pitch in on.'
          : isOwner ? "You started this one, so it's yours to change."
          : `${firstName(nameOf(issue.ownerId))} started this one. Anyone can edit it.`}
      />
      {discarding && (
        <div className="form">
          <ConfirmRow
            question="Discard changes?"
            confirmLabel="Discard"
            cancelLabel="Keep editing"
            autoFocusCancel
            onConfirm={close}
            onCancel={() => setDiscarding(false)}
          />
        </div>
      )}
      <form className="form" aria-label={isEdit ? 'Edit issue' : 'New issue'} onSubmit={submit}>
        <label className="lbl">Title
          <VoiceField onText={(words) => setTitle((v) => appendSpeech(v, words, 120))} label="Dictate the title">
            <input className="field" type="text" required maxLength={120} placeholder="e.g. Spring Coat Drive" value={title} onChange={(e) => setTitle(e.target.value)} />
          </VoiceField>
        </label>
        <label className="lbl">Description
          <VoiceField multiline onText={(words) => setDescription((v) => appendSpeech(v, words, 2000))} label="Dictate the description">
            <textarea className="field" rows={4} maxLength={2000} placeholder="What's this about? Where?" value={description} onChange={(e) => setDescription(e.target.value)} />
          </VoiceField>
        </label>
        <label className="lbl">Due date
          <input className="field" type="date" value={dueDate} onChange={(e) => setDueDate(e.target.value)} />
          <span className="hint">
            Optional.{' '}
            {dueDate && <button type="button" className="textlink small" onClick={() => setDueDate('')}>Clear date</button>}
          </span>
        </label>
        <Segmented label="Status" name="issue-status" options={ISSUE_STATUS} value={status} onChange={setStatus} />
        <div className="note-row">
          <Avatar id={issue?.ownerId ?? user.uid} name={isOwner ? member.name : nameOf(issue.ownerId)} size={36} />
          <span><strong>Owner: {isOwner ? `${member.name} (you)` : nameOf(issue.ownerId)}.</strong> Everyone can read and edit this issue and add tasks to it. Only the owner can delete it.</span>
        </div>
        <ErrorNote>{error}</ErrorNote>
        <button type="submit" className="pill pill-lg" disabled={busy}>
          {busy ? 'Saving…' : isEdit ? 'Save changes' : 'Create issue'}
        </button>
      </form>
    </Modal>
  );
}
