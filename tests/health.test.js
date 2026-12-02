import test from 'node:test';
import assert from 'node:assert/strict';
import { issueHealth, groupTasks } from '../src/lib/health.js';

const tasks = (assigned, unassigned) => [
  ...Array(assigned).fill({ assigneeId: 'a', status: 'todo' }),
  ...Array(unassigned).fill({ assigneeId: null, status: 'todo' }),
];

test('No tasks when an issue has no tasks', () => {
  assert.equal(issueHealth([]).label, 'No tasks');
});
test('No tasks covered when there are tasks but nobody has one', () => {
  assert.equal(issueHealth(tasks(0, 2)).label, 'No tasks covered');
});
test('All tasks covered when every task has an assignee', () => {
  assert.equal(issueHealth(tasks(3, 0)).label, 'All tasks covered');
});
test('Most tasks covered when some are unassigned', () => {
  assert.equal(issueHealth(tasks(3, 1)).label, 'Most tasks covered');
  assert.equal(issueHealth(tasks(2, 2)).label, 'Most tasks covered');
});
test('Few tasks covered when most are unassigned', () => {
  assert.equal(issueHealth(tasks(1, 2)).label, 'Few tasks covered');
  assert.equal(issueHealth(tasks(1, 3)).label, 'Few tasks covered');
});
test('groups unclaimed first, then by status', () => {
  const g = groupTasks([
    { assigneeId: null, status: 'doing' },
    { assigneeId: 'a', status: 'todo' },
    { assigneeId: 'a', status: 'doing' },
    { assigneeId: 'a', status: 'done' },
  ]);
  assert.deepEqual([g.unclaimed.length, g.todo.length, g.doing.length, g.done.length], [1, 1, 1, 1]);
});
