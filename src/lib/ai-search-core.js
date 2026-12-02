// The parts of AI search that don't talk to the model, so they can be unit tested.
// The model sees short keys (M1, I1, T1) instead of Firestore ids: fewer tokens, and
// anything it makes up simply fails to resolve and is dropped.

const clip = (text = '', max) => {
  const clean = String(text).replace(/\s+/g, ' ').trim();
  return clean.length > max ? `${clean.slice(0, max - 1)}…` : clean;
};

export function buildCatalog({ members = [], issues = [], tasks = [], meId }) {
  const keys = new Map();
  const memberByKey = new Map();
  const issueByKey = new Map();
  const taskByKey = new Map();

  members.forEach((m, i) => {
    const key = `M${i + 1}`;
    keys.set(m.id, key);
    memberByKey.set(key, m);
  });
  issues.forEach((issue, i) => {
    const key = `I${i + 1}`;
    keys.set(issue.id, key);
    issueByKey.set(key, issue);
  });
  // Tasks left behind by a deleted issue can't be opened, so they aren't searchable.
  tasks.filter((t) => keys.has(t.issueId)).forEach((task, i) => taskByKey.set(`T${i + 1}`, task));

  const holding = (id) => tasks.filter((t) => t.assigneeId === id && t.status !== 'done').length;
  const memberLines = [...memberByKey].map(([key, m]) =>
    `${key} | ${m.name}${m.id === meId ? ' (the person searching)' : ''} | ${holding(m.id)} unfinished tasks`);
  const issueLines = [...issueByKey].map(([key, issue]) => {
    const own = tasks.filter((t) => t.issueId === issue.id);
    const unclaimed = own.filter((t) => !t.assigneeId).length;
    return [
      key,
      clip(issue.title, 120),
      issue.status,
      issue.dueDate ? `due ${issue.dueDate}` : 'no due date',
      `owner ${keys.get(issue.ownerId) || 'former member'}`,
      `${own.length} tasks, ${unclaimed} unclaimed`,
      clip(issue.description, 220),
    ].join(' | ');
  });
  const taskLines = [...taskByKey].map(([key, task]) => [
    key,
    keys.get(task.issueId),
    clip(task.title, 120),
    task.status,
    task.assigneeId ? keys.get(task.assigneeId) || 'former member' : 'unclaimed',
    task.dueDate ? `due ${task.dueDate}` : 'no due date',
    clip(task.description, 140),
  ].join(' | '));

  const text = [
    'MEMBERS (key | name | unfinished tasks held)',
    ...memberLines,
    '',
    'ISSUES (key | title | status open/in_progress/resolved | due | owner key | task counts | description)',
    ...issueLines,
    '',
    'TASKS (key | issue key | title | status todo/doing/done | assignee key or unclaimed | due | description)',
    ...taskLines,
  ].join('\n');

  return { text, meKey: keys.get(meId), memberByKey, issueByKey, taskByKey };
}

// Turns the model's JSON into real records, in the model's order, skipping unknown or repeated keys.
export function resolveResults(raw, catalog, limit = 12) {
  let parsed = raw;
  if (typeof raw === 'string') {
    try {
      parsed = JSON.parse(raw);
    } catch {
      parsed = {};
    }
  }
  const pick = (list, byKey) => [...new Set(Array.isArray(list) ? list.map((k) => String(k).trim().toUpperCase()) : [])]
    .map((key) => byKey.get(key))
    .filter(Boolean)
    .slice(0, limit);
  return {
    answer: typeof parsed?.answer === 'string' ? parsed.answer.trim() : '',
    issues: pick(parsed?.issueKeys, catalog.issueByKey),
    tasks: pick(parsed?.taskKeys, catalog.taskByKey),
    members: pick(parsed?.memberKeys, catalog.memberByKey),
  };
}

export function searchInstructions({ communityName, today, meName, meKey }) {
  return [
    `You are the search engine inside Many Hands, a volunteer coordination app used by ${communityName}.`,
    `Today is ${today}. The person searching is ${meName} (${meKey}). "Me", "my" and "I" mean them.`,
    'Answer the search using only the community data you are given. Never invent members, issues or tasks.',
    'Match by meaning, not only exact words: "food" matches a food shelf, meals or a potluck; "kids" matches schools, tutoring and toys.',
    'Understand filters in plain language: unclaimed or needs someone, overdue (due before today and not done), due this week, someone\'s tasks, resolved, and so on.',
    'Return the keys of the matching items, most relevant first, at most 12 of each kind. Leave a list empty when nothing of that kind fits.',
    'answer: one to three short, friendly sentences that directly answer the question, with counts or names when useful.',
    'In the answer, call issue statuses by the names people see: open is "Not started", in_progress is "In progress", resolved is "Resolved".',
    'In the answer, refer to items by their names and titles, never by their keys. If nothing matches, say so plainly and suggest a different search.',
  ].join('\n');
}
