
import { useRef, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { PageNav, useGoBack, usePageLabel } from '../lib/nav-history.jsx';
import { useAuth } from '../lib/auth.jsx';
import { useData } from '../lib/data.jsx';
import { useAction } from '../lib/errors.js';
import { createTask, updateTask } from '../lib/api.js';
import { hasUnsavedChanges } from '../lib/forms.js';
import {
  Avatar,
  ConfirmRow,
  ErrorNote,
  FormHead,
  LockNote,
  Modal,
  Segmented,
  TASK_STATUS,
  firstName,
  workloadLabel,
} from '../components/ui.jsx';
import VoiceField from '../components/VoiceField.jsx';
import { appendSpeech } from '../lib/speech.js';

export default function TaskForm() {
  const { issueId: routeIssueId, taskId } = useParams();
  const { user } = useAuth();
  const { tasks, issues, members, nameOf, activeTaskCount } = useData();
  const navigate = useNavigate();

  const task = tasks.find((t) => t.id === taskId);
  const isEdit = Boolean(taskId);

  const [title, setTitle] = useState(task?.title || '');
  const [description, setDescription] = useState(task?.description || '');
  const [status, setStatus] = useState(task?.status || 'todo');
  const [assigneeId, setAssigneeId] = useState(task?.assigneeId ?? '');
  const [dueDate, setDueDate] = useState(task?.dueDate || '');

  // Software Change 2:
  // Track whether the user clicked Clear date.
  const [dateCleared, setDateCleared] = useState(false);

  const { busy, error, run } = useAction();

  // Remember the original form values so we can detect unsaved changes.
  const current = {
    title,
    description,
    status,
    assigneeId,
    dueDate,
  };

  const initial = useRef(current).current;
  const [discarding, setDiscarding] = useState(false);
  const dirty = hasUnsavedChanges(initial, current);

  const close = useGoBack(isEdit ? `/issues/${routeIssueId}/tasks/${taskId}` : `/issues/${routeIssueId}`);
  usePageLabel(isEdit ? 'Edit task' : 'New task');

  // Warn users before discarding unsaved changes.
  const requestClose = () =>
    dirty ? setDiscarding(true) : close();

  // Only the task's creator or the owner of its issue can edit an existing task. Holding it isn't enough.
  const issueOwnerId = issues.find((i) => i.id === routeIssueId)?.ownerId;
  const manages = task && (task.createdBy === user.uid || issueOwnerId === user.uid);
  if (isEdit && !manages) {
    return (
      <Modal title="Edit task" onClose={close}>
        <FormHead title="Not yours to edit." />

        <div className="form">
          <LockNote>
            {task
              ? `Only ${firstName(nameOf(task.createdBy))}, who created this task, or the issue's owner, ${firstName(nameOf(issueOwnerId))}, can edit it.`
              : 'This task is gone.'}
          </LockNote>
        </div>
      </Modal>
    );
  }

  // Display the current user first in the assignment list.
  const people = [...members].sort(
    (a, b) => (b.id === user.uid) - (a.id === user.uid)
  );

  const unassigned = assigneeId === '';

  const holder = unassigned
    ? null
    : assigneeId === user.uid
      ? 'you'
      : firstName(nameOf(assigneeId));

  // Software Change 2:
  // Clear the date locally and explain that saving is required.
  const clearDueDate = () => {
    setDueDate('');
    setDateCleared(true);
  };

  // Software Change 2:
  // Selecting a new date removes the cleared-date confirmation.
  const changeDueDate = (e) => {
    setDueDate(e.target.value);
    setDateCleared(false);
  };

  const submit = (e) => {
    e.preventDefault();

    const values = {
      title: title.trim(),
      description: description.trim(),
      assigneeId: assigneeId || null,
      dueDate: dueDate || null,

      // An unassigned task cannot be underway.
      status: unassigned ? 'todo' : status,
    };

    run(async (waiting) => {
      if (isEdit) {
        await updateTask(taskId, values);

        // Return to the task details after saving.
        if (waiting()) close();
      } else {
        const id = await createTask(user.uid, {
          ...values,
          issueId: routeIssueId,
        });

        if (waiting()) navigate(`/issues/${routeIssueId}/tasks/${id}`, { replace: true });
      }
    });
  };

  return (
    <Modal
      title={isEdit ? 'Edit task' : 'New task'}
      onClose={requestClose}
    >
      <FormHead
        title={isEdit ? 'Edit task.' : 'New task.'}
        subtitle={
          isEdit
            ? (task.createdBy === user.uid ? 'You created this task, so you can change it.' : 'You own this issue, so you can change its tasks.')
            : 'Add something the group needs done.'
        }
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

      <form
        className="form"
        aria-label={isEdit ? 'Edit task' : 'New task'}
        onSubmit={submit}
      >
        <label className="lbl">
          Title

          <VoiceField onText={(words) => setTitle((v) => appendSpeech(v, words, 120))} label="Dictate the title">
            <input
              className="field"
              type="text"
              required
              maxLength={120}
              placeholder="e.g. Bring 2 folding tables"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
            />
          </VoiceField>
        </label>

        <label className="lbl">
          Description

          <VoiceField multiline onText={(words) => setDescription((v) => appendSpeech(v, words, 2000))} label="Dictate the description">
            <textarea
              className="field"
              rows={4}
              maxLength={2000}
              placeholder="What does this involve? Where?"
              value={description}
              onChange={(e) => setDescription(e.target.value)}
            />
          </VoiceField>
        </label>

        {/* Software Change 2: Due date confirmation */}
        <label className="lbl">
          Due date

          <input
            className="field"
            type="date"
            value={dueDate}
            onChange={changeDueDate}
          />

          <span className="hint">
            Optional.{' '}

            {dueDate && (
              <button
                type="button"
                className="textlink small"
                onClick={clearDueDate}
              >
                Clear date
              </button>
            )}
          </span>

          {dateCleared && (
            <span role="status" className="hint">
              Due date cleared. Save changes to apply.
            </span>
          )}
        </label>

        {!unassigned && (
          <Segmented
            label="Status"
            name="task-form-status"
            options={TASK_STATUS}
            value={status}
            onChange={setStatus}
          />
        )}

        <fieldset className="assign">
          <legend className="field-label">
            Assign to
          </legend>

          <div className="assign-list">
            <label className="assign-row">
              <input
                type="radio"
                name="assignee"
                checked={unassigned}
                onChange={() => setAssigneeId('')}
              />

              <span
                className="avatar avatar-none"
                aria-hidden="true"
              >
                ?
              </span>

              <span className="assign-name">
                Leave unassigned
                <small>Anyone can take it</small>
              </span>
            </label>

            {people.map((p) => (
              <label className="assign-row" key={p.id}>
                <input
                  type="radio"
                  name="assignee"
                  checked={assigneeId === p.id}
                  onChange={() => setAssigneeId(p.id)}
                />

                <Avatar
                  id={p.id}
                  name={p.name}
                  size={34}
                />

                <span className="assign-name">
                  {/* Member Workload Indicator */}
                  {p.name} {workloadLabel(activeTaskCount(p.id))}

                  {p.id === user.uid && (
                    <small>You</small>
                  )}
                </span>
              </label>
            ))}
          </div>
        </fieldset>

        <p className="note-box">
          {unassigned ? (
            'Whoever takes this task can update its status. Only you (its creator) and the issue owner can edit or delete it.'
          ) : (
            <>
              <strong>{holder === 'you' ? 'You' : holder}</strong> can update its status.
              Only {isEdit && task.createdBy !== user.uid ? "the task's creator" : 'you (its creator)'} and the issue owner can edit or delete it.
            </>
          )}
        </p>

        <ErrorNote>{error}</ErrorNote>

        <button
          type="submit"
          className="pill pill-lg"
          disabled={busy}
        >
          {busy
            ? 'Saving…'
            : isEdit
              ? 'Save changes'
              : 'Create task'}
        </button>
      </form>
    </Modal>
  );
}
