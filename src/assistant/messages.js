import { friendlyError } from '../lib/errors.js';

const CHAT_MESSAGES = {
  'chat/unauthorized': "The assistant's server didn't accept your login. If logging out and back in doesn't fix it, the assistant isn't set up for this app's Firebase project yet: an organizer needs to deploy their own assistant server (see worker/) or switch the assistant off.",
  'chat/rate-limited': "You've reached the assistant's limit of requests for this hour. Wait until the next hour, then ask again.",
  'chat/timeout': "The assistant didn't answer within 30 seconds. Check your internet connection, then send your message again.",
  'chat/unavailable': "Couldn't reach the assistant's server. Check your internet connection and try again. If it keeps happening, tell an organizer.",
  'chat/upstream': 'The AI model stopped partway through its answer. Send your message again.',
};

// Chat-specific wording first, then the app's usual messages (offline, permission denied, and so on).
export const chatError = (error) => CHAT_MESSAGES[error?.code] || friendlyError(error);
