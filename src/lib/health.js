import { bySoonestDue } from './dates.js';

// Issue health, computed client-side from an issue's tasks. Text is always shown, never color alone.
export function issueHealth(tasks) {
  const total = tasks.length;
  const unassigned = tasks.filter((t) => !t.assigneeId).length;
  const assigned = total - unassigned;
  let label;
  if (total === 0) label = 'No tasks';
  else if (assigned === 0) label = 'No tasks covered';
  else if (unassigned === 0) label = 'All tasks covered';
  else if (unassigned > total / 2) label = 'Few tasks covered';
  else label = 'Most tasks covered';
  return { label, total, assigned, unassigned };
}

// Unclaimed wins over status: a task nobody holds still needs someone.
export function groupTasks(tasks) {
  const groups = { unclaimed: [], todo: [], doing: [], done: [] };
  for (const task of tasks) {
    if (!task.assigneeId) groups.unclaimed.push(task);
    else groups[task.status]?.push(task);
  }
  for (const list of Object.values(groups)) list.sort(bySoonestDue);
  return groups;
}

export function healthSentence({ label, total, unassigned }) {
  if (label === 'No tasks') return 'No tasks yet. Add the first one.';
  if (label === 'All tasks covered') return 'Every task has someone.';
  const left = `${unassigned} still ${unassigned === 1 ? 'needs' : 'need'} a person.`;
  if (label === 'No tasks covered') return `Nobody has taken a task yet. ${left}`;
  if (label === 'Few tasks covered') return `Most tasks need someone. ${left}`;
  return `${unassigned * 2 === total ? 'Half the' : 'Most'} tasks have someone. ${left}`;
}
