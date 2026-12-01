// Stress-test seeder: creates members, issues, and tasks in the Firebase project in src/firebase.config.js.
//
//   node scripts/seed.mjs            seed the real project
//   node scripts/seed.mjs --dry-run  only print the plan and the per-member stats
//
// Writes go through the normal client SDK as each seeded user, so firestore.rules still apply.
// Every seeded member can log in with their email and the password below.
// Requires Email/Password sign-in to be enabled in Firebase Authentication.

import { initializeApp } from 'firebase/app';
import {
  getAuth,
  createUserWithEmailAndPassword,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth';
import {
  getFirestore,
  collection,
  doc,
  getDocs,
  limit,
  query,
  serverTimestamp,
  setDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import { firebaseConfig } from '../src/firebase.config.js';
import { MEMBERS, ISSUES } from './seed-data.js';

const PASSWORD = 'ManyHands2026!';
const EMAIL_DOMAIN = 'manyhands-test.com';
const UNCLAIMED_RATE = 0.1;
const MIN_TASKS = 10;
const MIN_ISSUES = 5;
const dryRun = process.argv.includes('--dry-run');

// Seeded random numbers, so a dry run and a real run produce the same plan.
let seed = 20261130;
const rand = () => ((seed = (seed * 1664525 + 1013904223) % 2 ** 32) / 2 ** 32);
const pick = (list) => list[Math.floor(rand() * list.length)];

const emailFor = (name) => `${name.toLowerCase().replace(/[^a-z]+/g, '.')}@${EMAIL_DOMAIN}`;

function addDays(day, n) {
  const d = new Date(`${day}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}

// ---- Build the plan ----

const members = MEMBERS.map(([name, phone], i) => ({ key: i, name, phone, email: emailFor(name) }));

const issues = ISSUES.map(([title, status, description, dueDate, tasks], i) => ({
  title,
  status,
  description,
  dueDate,
  owner: members[i % members.length],
  tasks: tasks.map((line) => {
    const [taskTitle, taskDescription = ''] = line.split(' :: ');
    return { title: taskTitle.trim(), description: taskDescription.trim() };
  }),
}));

// Assign tasks: the member with the fewest tasks who isn't already on this issue gets the next one.
const load = new Map(members.map((m) => [m.key, 0]));
for (const issue of issues) {
  const onIssue = new Set();
  issue.tasks.forEach((task, t) => {
    // Resolved issues are fully covered; others leave some tasks unclaimed.
    const unclaimed = issue.status !== 'resolved' && rand() < UNCLAIMED_RATE;
    if (unclaimed) {
      task.assignee = null;
    } else {
      const free = members.filter((m) => !onIssue.has(m.key));
      const fewest = Math.min(...free.map((m) => load.get(m.key)));
      task.assignee = pick(free.filter((m) => load.get(m.key) === fewest));
      onIssue.add(task.assignee.key);
      load.set(task.assignee.key, fewest + 1);
    }

    // Status follows the issue: resolved is all done, in progress is a mix, open is mostly to do.
    if (!task.assignee) task.status = 'todo';
    else if (issue.status === 'resolved') task.status = 'done';
    else if (issue.status === 'in_progress') task.status = pick(['done', 'doing', 'doing', 'todo']);
    else task.status = rand() < 0.2 ? 'doing' : 'todo';

    // Tasks come due before their issue, earlier tasks first.
    const back = (issue.tasks.length - t) * (2 + Math.floor(rand() * 3));
    task.dueDate = rand() < 0.15 ? null : addDays(issue.dueDate, -back);
  });
}

// ---- Check the requirements ----

const allTasks = issues.flatMap((issue) => issue.tasks.map((task) => ({ ...task, issue })));
const stats = members.map((m) => {
  const mine = allTasks.filter((t) => t.assignee?.key === m.key);
  return { name: m.name, tasks: mine.length, issues: new Set(mine.map((t) => t.issue.title)).size };
});
console.log(`Members: ${members.length}  Issues: ${issues.length}  Tasks: ${allTasks.length}`
  + `  (unclaimed: ${allTasks.filter((t) => !t.assignee).length})`);
console.table(stats);

const problems = [
  members.length < 20 && 'fewer than 20 members',
  issues.length < 60 && 'fewer than 60 issues',
  allTasks.length < 200 && 'fewer than 200 tasks',
  ...stats.filter((s) => s.tasks < MIN_TASKS || s.issues < MIN_ISSUES)
    .map((s) => `${s.name} has ${s.tasks} tasks on ${s.issues} issues`),
].filter(Boolean);
if (problems.length) {
  console.error('Plan does not meet the requirements:\n - ' + problems.join('\n - '));
  process.exit(1);
}
if (dryRun) {
  console.log('Dry run: nothing written.');
  process.exit(0);
}

// ---- Write it ----

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);

async function signInAs(member) {
  if (auth.currentUser?.email === member.email) return auth.currentUser;
  await signOut(auth);
  try {
    return (await signInWithEmailAndPassword(auth, member.email, PASSWORD)).user;
  } catch (e) {
    if (!['auth/user-not-found', 'auth/invalid-credential', 'auth/invalid-login-credentials'].includes(e.code)) throw e;
    return (await createUserWithEmailAndPassword(auth, member.email, PASSWORD)).user;
  }
}

// 1. Members: every account writes its own profile, as the rules require.
for (const m of members) {
  const user = await signInAs(m);
  m.uid = user.uid;
  await setDoc(doc(db, 'members', m.uid), {
    name: m.name,
    email: user.email,
    phone: m.phone,
    createdAt: serverTimestamp(),
  });
  console.log(`member  ${m.name} <${m.email}>`);
}

// Refuse to seed issues twice.
const already = await getDocs(query(collection(db, 'issues'), where('title', '==', issues[0].title), limit(1)));
if (!already.empty) {
  console.log('Issues were already seeded (found the first seed issue). Members are up to date; stopping here.');
  process.exit(0);
}

// 2. Issues and their tasks, written by each issue's owner.
for (const owner of members) {
  const mine = issues.filter((issue) => issue.owner === owner);
  if (!mine.length) continue;
  await signInAs(owner);

  // Issues first: the task rule checks the issue already exists.
  const issueBatch = writeBatch(db);
  for (const issue of mine) {
    issue.ref = doc(collection(db, 'issues'));
    issueBatch.set(issue.ref, {
      title: issue.title,
      description: issue.description,
      status: issue.status,
      dueDate: issue.dueDate,
      ownerId: owner.uid,
      createdAt: serverTimestamp(),
    });
  }
  await issueBatch.commit();

  const taskBatch = writeBatch(db);
  for (const issue of mine) {
    for (const task of issue.tasks) {
      taskBatch.set(doc(collection(db, 'tasks')), {
        issueId: issue.ref.id,
        title: task.title,
        description: task.description,
        status: task.status,
        assigneeId: task.assignee ? task.assignee.uid : null,
        dueDate: task.dueDate,
        createdBy: owner.uid,
        createdAt: serverTimestamp(),
      });
    }
  }
  await taskBatch.commit();
  console.log(`issues  ${owner.name}: ${mine.length} issues, ${mine.reduce((n, i) => n + i.tasks.length, 0)} tasks`);
}

await signOut(auth);
console.log(`\nDone. Log in as any member, e.g. ${members[0].email} / ${PASSWORD}`);
process.exit(0);
