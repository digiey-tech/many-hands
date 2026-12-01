// Voice-to-text helpers. The recognition itself is the browser's built-in Web Speech API
// (Chrome, Edge, Safari and Android/iOS browsers). Where it isn't available the mic button doesn't show.

export const SpeechRecognition = typeof window === 'undefined'
  ? null
  : window.SpeechRecognition || window.webkitSpeechRecognition || null;

export const speechSupported = Boolean(SpeechRecognition);

export const SPEECH_ERRORS = {
  'not-allowed': 'Microphone access is blocked. Allow it in your browser settings to use voice input.',
  'service-not-allowed': 'Microphone access is blocked. Allow it in your browser settings to use voice input.',
  'audio-capture': 'No microphone was found.',
  network: 'Voice input needs an internet connection.',
  'no-speech': "Didn't hear anything. Tap the mic and try again.",
  'language-not-supported': "Voice input doesn't support your device's language yet.",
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
