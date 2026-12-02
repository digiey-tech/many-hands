// Voice-to-text helpers. The recognition itself is the browser's built-in Web Speech API
// (Chrome, Edge, Safari and Android/iOS browsers). Where it isn't available the mic button doesn't show.

export const SpeechRecognition = typeof window === 'undefined'
  ? null
  : window.SpeechRecognition || window.webkitSpeechRecognition || null;

export const speechSupported = Boolean(SpeechRecognition);

export const SPEECH_ERRORS = {
  'not-allowed': 'The browser is blocking the microphone. Allow microphone access for this site in your browser settings, then tap the mic again.',
  'service-not-allowed': 'The browser is blocking speech recognition. Allow microphone access for this site in your browser settings, then tap the mic again.',
  'audio-capture': 'No microphone was found. Connect or turn on a microphone, then tap the mic again.',
  network: 'Voice input needs the internet, and this device is offline. Reconnect, then tap the mic again.',
  'no-speech': "Didn't hear any speech. Tap the mic and speak right away, close to the microphone.",
  'language-not-supported': "Voice input doesn't support your browser's language. Type instead, or switch the browser language to English.",
};

// Adds what was spoken to the end of what's already typed, with a space between,
// a capital letter at the start of a sentence, and never past the field's limit.
export function appendSpeech(current = '', spoken = '', max = Infinity) {
  const words = spoken.trim().replace(/\s+/g, ' ');
  if (!words) return current;
  const base = current.replace(/\s+$/, '');
  const newSentence = !base || /[.!?]$/.test(base);
  const piece = newSentence ? words[0].toUpperCase() + words.slice(1) : words;
  return `${base}${base ? ' ' : ''}${piece}`.slice(0, max);
}
