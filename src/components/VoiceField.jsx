import { useEffect, useRef, useState } from 'react';
import { SPEECH_ERRORS, SpeechRecognition, speechSupported } from '../lib/speech.js';

// Listens once until the speaker pauses, then hands over the words.
export function useDictation(onText) {
  const [listening, setListening] = useState(false);
  const [error, setError] = useState('');
  const recognition = useRef(null);
  const latest = useRef(onText);

  useEffect(() => {
    latest.current = onText;
  });
  // Stop listening if the field goes away mid-sentence.
  useEffect(() => () => recognition.current?.abort(), []);

  const start = () => {
    if (!speechSupported || recognition.current) return;
    const r = new SpeechRecognition();
    r.lang = navigator.language || 'en-US';
    r.continuous = false;
    r.interimResults = false;
    r.maxAlternatives = 1;
    r.onresult = (event) => {
      const text = Array.from(event.results)
        .filter((result) => result.isFinal)
        .map((result) => result[0].transcript)
        .join(' ');
      if (text.trim()) latest.current(text);
    };
    r.onerror = (event) => {
      if (event.error !== 'aborted') setError(SPEECH_ERRORS[event.error] || `Voice input stopped unexpectedly (${event.error}). Tap the mic to try again, or type instead.`);
    };
    r.onend = () => {
      recognition.current = null;
      setListening(false);
    };
    setError('');
    recognition.current = r;
    setListening(true);
    try {
      r.start();
    } catch {
      recognition.current = null;
      setListening(false);
    }
  };

  const stop = () => recognition.current?.stop();
  return { listening, error, toggle: () => (listening ? stop() : start()) };
}

const MicIcon = () => (
  <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <rect x="9" y="3" width="6" height="11" rx="3" />
    <path d="M5 11a7 7 0 0 0 14 0" />
    <path d="M12 18v3" />
  </svg>
);

// Wraps an input or textarea and adds a mic button inside it. onText gets the spoken words;
// the caller decides how they join what's already there (usually appendSpeech).
export default function VoiceField({ children, onText, multiline = false, label = 'Speak instead of typing' }) {
  const { listening, error, toggle } = useDictation(onText);
  if (!speechSupported) return children;
  return (
    <div className={`voice-field${multiline ? ' is-multiline' : ''}`}>
      <div className="voice-wrap">
        {children}
        <button
          type="button"
          className={`mic${listening ? ' is-listening' : ''}`}
          aria-pressed={listening}
          aria-label={listening ? 'Stop listening' : label}
          title={listening ? 'Stop listening' : label}
          onClick={toggle}
        >
          <MicIcon />
        </button>
      </div>
      <span className="sr-only" role="status">{listening ? 'Listening. Start speaking.' : ''}</span>
      {listening && <span className="voice-note" aria-hidden="true">Listening…</span>}
      {error && <span role="alert" className="voice-note voice-error">{error}</span>}
    </div>
  );
}
