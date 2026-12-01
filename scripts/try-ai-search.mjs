// Runs one AI search from the command line against the real Firebase project, as a seeded member.
//   node scripts/try-ai-search.mjs "unclaimed tasks due this week"
// Uses the same catalog, instructions and model as the app (src/lib/ai-search-core.js).
import { initializeApp } from 'firebase/app';
import { getAuth, signInWithEmailAndPassword } from 'firebase/auth';
import { collection, getDocs, getFirestore } from 'firebase/firestore';
import { GoogleAIBackend, Schema, getAI, getGenerativeModel } from 'firebase/ai';
import { COMMUNITY_NAME, firebaseConfig } from '../src/firebase.config.js';
import { buildCatalog, resolveResults, searchInstructions } from '../src/lib/ai-search-core.js';

const question = process.argv.slice(2).join(' ') || 'Which tasks still need someone this week?';
const app = initializeApp(firebaseConfig);
const { user } = await signInWithEmailAndPassword(getAuth(app), 'maya.okafor@manyhands-test.com', 'ManyHands2026!');
const db = getFirestore(app);
const rows = async (name) => (await getDocs(collection(db, name))).docs.map((d) => ({ id: d.id, ...d.data() }));
const [members, issues, tasks] = await Promise.all([rows('members'), rows('issues'), rows('tasks')]);
const me = members.find((m) => m.id === user.uid);

const catalog = buildCatalog({ members, issues, tasks, meId: me.id });
const keys = (d) => Schema.array({ description: d, items: Schema.string() });
const model = getGenerativeModel(getAI(app, { backend: new GoogleAIBackend() }), {
  model: 'gemini-3.5-flash-lite',
  generationConfig: {
    responseMimeType: 'application/json',
    temperature: 0.1,
    responseSchema: Schema.object({ properties: { answer: Schema.string(), issueKeys: keys('issues'), taskKeys: keys('tasks'), memberKeys: keys('members') } }),
  },
});
const now = new Date();
const today = `${now.toLocaleDateString('en-US', { weekday: 'long' })}, ${now.toISOString().slice(0, 10)}`;
const prompt = [searchInstructions({ communityName: COMMUNITY_NAME, today, meName: me.name, meKey: catalog.meKey }), '', 'COMMUNITY DATA', catalog.text, '', `SEARCH: ${question}`].join('\n');

const started = Date.now();
const result = await model.generateContent(prompt);
const r = resolveResults(result.response.text(), catalog);
console.log(`Q: ${question}  (${Date.now() - started} ms, ~${Math.round(prompt.length / 4)} prompt tokens)`);
console.log(`A: ${r.answer}`);
r.tasks.forEach((t) => console.log(`  task   ${t.title} [${t.status}, ${t.assigneeId ? 'claimed' : 'unclaimed'}, due ${t.dueDate}]`));
r.issues.forEach((i) => console.log(`  issue  ${i.title} [${i.status}]`));
r.members.forEach((m) => console.log(`  member ${m.name}`));
process.exit(0);
