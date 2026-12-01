import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildCatalog, resolveResults, searchInstructions } from '../src/lib/ai-search-core.js';
import { appendSpeech } from '../src/lib/speech.js';

const members = [
  { id: 'u1', name: 'Maya Okafor' },
  { id: 'u2', name: 'Daniel Reyes' },
];
const issues = [
  { id: 'a', title: 'Winter coat drive', description: 'Coats for kids', status: 'open', dueDate: '2026-12-12', ownerId: 'u1' },
  { id: 'b', title: 'Food shelf restocking', description: '', status: 'in_progress', dueDate: null, ownerId: 'gone' },
];
const tasks = [
  { id: 't1', issueId: 'a', title: 'Sort coats', description: 'By size', status: 'todo', assigneeId: null, dueDate: '2026-12-05' },
  { id: 't2', issueId: 'b', title: 'Pick up donations', description: '', status: 'doing', assigneeId: 'u2', dueDate: null },
  { id: 't3', issueId: 'deleted', title: 'Orphan', description: '', status: 'todo', assigneeId: 'u1' },
];

test('catalog uses short keys and describes every searchable record', () => {
  const c = buildCatalog({ members, issues, tasks, meId: 'u2' });
  assert.equal(c.meKey, 'M2');
  assert.match(c.text, /M1 \| Maya Okafor \| 1 unfinished tasks/);
  assert.match(c.text, /M2 \| Daniel Reyes \(the person searching\)/);
  assert.match(c.text, /I1 \| Winter coat drive \| open \| due 2026-12-12 \| owner M1 \| 1 tasks, 1 unclaimed \| Coats for kids/);
  assert.match(c.text, /I2 \| Food shelf restocking \| in_progress \| no due date \| owner former member/);
  assert.match(c.text, /T1 \| I1 \| Sort coats \| todo \| unclaimed \| due 2026-12-05/);
  assert.match(c.text, /T2 \| I2 \| Pick up donations \| doing \| M2/);
  // A task on a deleted issue can't be opened, so it isn't offered.
  assert.doesNotMatch(c.text, /Orphan/);
  assert.ok(!c.text.includes('u1'), 'Firestore ids never reach the model');
});

test('results map back to records in order, dropping unknown and repeated keys', () => {
  const c = buildCatalog({ members, issues, tasks, meId: 'u1' });
  const r = resolveResults(JSON.stringify({
    answer: '  One task needs someone. ',
    issueKeys: ['I2', 'I9', 'i2', 'I1'],
    taskKeys: ['t1'],
    memberKeys: 'M1',
  }), c);
  assert.equal(r.answer, 'One task needs someone.');
  assert.deepEqual(r.issues.map((i) => i.id), ['b', 'a']);
  assert.deepEqual(r.tasks.map((t) => t.id), ['t1']);
  assert.deepEqual(r.members, []);
});

test('a broken model reply gives an empty result instead of crashing', () => {
  const c = buildCatalog({ members, issues, tasks, meId: 'u1' });
  assert.deepEqual(resolveResults('not json', c), { answer: '', issues: [], tasks: [], members: [] });
});

test('instructions name the date and the person searching', () => {
  const text = searchInstructions({ communityName: 'Test Group', today: 'Monday, 2026-11-30', meName: 'Maya', meKey: 'M1' });
  assert.match(text, /Today is Monday, 2026-11-30/);
  assert.match(text, /Maya \(M1\)/);
});

test('spoken words join typed text sensibly', () => {
  assert.equal(appendSpeech('', 'bring two tables'), 'Bring two tables');
  assert.equal(appendSpeech('Bring chairs', 'and two tables'), 'Bring chairs and two tables');
  assert.equal(appendSpeech('Done.  ', 'next we paint'), 'Done. Next we paint');
  assert.equal(appendSpeech('abc', '   '), 'abc');
  assert.equal(appendSpeech('12345', 'six seven', 10), '12345 six ');
});
