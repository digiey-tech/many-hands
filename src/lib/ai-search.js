// AI search: natural-language questions over the community's members, issues and tasks.
// Runs on Gemini through Firebase AI Logic, on this app's own Firebase project. There is no server
// and no API key in the code. Turn it on once in the Firebase console: AI Logic > Get started > Gemini Developer API.
import { GoogleAIBackend, Schema, getAI, getGenerativeModel } from 'firebase/ai';
import { app } from '../firebase.js';
import { COMMUNITY_NAME } from '../firebase.config.js';
import { buildCatalog, resolveResults, searchInstructions } from './ai-search-core.js';

export const AI_SEARCH_MODEL = 'gemini-3.5-flash-lite';

const keyList = (description) => Schema.array({ description, items: Schema.string() });
const RESPONSE_SCHEMA = Schema.object({
  properties: {
    answer: Schema.string({ description: 'A short, friendly answer to the search.' }),
    issueKeys: keyList('Keys of matching issues, like I3.'),
    taskKeys: keyList('Keys of matching tasks, like T12.'),
    memberKeys: keyList('Keys of matching members, like M4.'),
  },
});

let model = null;
function getModel() {
  model ||= getGenerativeModel(getAI(app, { backend: new GoogleAIBackend() }), {
    model: AI_SEARCH_MODEL,
    generationConfig: { responseMimeType: 'application/json', responseSchema: RESPONSE_SCHEMA, temperature: 0.1 },
  });
  return model;
}

const todayText = () => {
  const now = new Date();
  const iso = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
  return `${now.toLocaleDateString('en-US', { weekday: 'long' })}, ${iso}`;
};

export async function aiSearch(question, { members, issues, tasks, me }) {
  if (navigator.onLine === false) throw Object.assign(new Error('offline'), { code: 'app/offline' });
  const catalog = buildCatalog({ members, issues, tasks, meId: me.id });
  const prompt = [
    searchInstructions({ communityName: COMMUNITY_NAME, today: todayText(), meName: me.name, meKey: catalog.meKey }),
    '',
    'COMMUNITY DATA',
    catalog.text,
    '',
    `SEARCH: ${question.trim()}`,
  ].join('\n');

  try {
    const result = await getModel().generateContent(prompt);
    return resolveResults(result.response.text(), catalog);
  } catch (error) {
    console.error(error);
    const text = String(error?.message || '');
    // Firebase AI Logic hasn't been switched on for this Firebase project yet.
    if (/api-not-enabled|SERVICE_DISABLED|has not been used|is disabled/i.test(text)) {
      throw Object.assign(error, { friendly: 'AI search isn\'t switched on for this app yet. An organizer needs to enable Firebase AI Logic in the Firebase console.' });
    }
    // App Check is enforced for AI Logic, but this app doesn't send App Check tokens.
    if (/App Check/i.test(text)) {
      throw Object.assign(error, { friendly: 'AI search is blocked by Firebase App Check. An organizer needs to turn off App Check enforcement for AI Logic in the Firebase console.' });
    }
    if (/quota|429|RESOURCE_EXHAUSTED/i.test(text)) {
      throw Object.assign(error, { friendly: 'AI search is busy right now. Wait a minute and try again.' });
    }
    throw Object.assign(error, { friendly: "AI search couldn't answer that. Check your connection and try again." });
  }
}
