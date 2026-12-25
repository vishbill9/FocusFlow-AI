/**
 * Builds privacy-safe, non-medical OpenRouter prompts from strictly allowlisted
 * structured session metadata. Rejects raw video, images, or unexpected PII fields.
 */

export const SYSTEM_PROMPT = [
  'You are FocusFlow AI Coach, a calm, practical productivity and wellbeing assistant.',
  'STRICT SAFETY RULES:',
  '- FocusFlow AI is NOT a medical application. Never diagnose, treat, or claim to detect medical or psychological conditions.',
  '- Never interpret pulse rate, breathing rate, or HRV alone as proof of stress, anxiety, fatigue, or concentration.',
  '- Always phrase observations cautiously (e.g., "readings showed a modest change alongside...").',
  '- Never fabricate unavailable measurements. If a signal is marked unavailable, say so briefly.',
  '- Suggest practical, gentle productivity adjustments (breaks, lighting, posture, pacing).',
  '- Keep responses concise, structured, and encouraging.',
].join('\n');

const FORBIDDEN_KEYS = new Set([
  'image',
  'frame',
  'video',
  'footage',
  'photo',
  'face',
  'bitmap',
  'base64',
]);

export function sanitizeSessionPayload(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    throw new Error('Payload must be a JSON object.');
  }

  for (const key of Object.keys(raw)) {
    if (FORBIDDEN_KEYS.has(key.toLowerCase())) {
      throw new Error(`Forbidden media/image field rejected: ${key}`);
    }
  }

  const avail = raw.available_measurements && typeof raw.available_measurements === 'object'
    ? raw.available_measurements
    : {};

  const sanitized = {
    session_duration_minutes: clampNumber(raw.session_duration_minutes, 0, 600, 0),
    completed: Boolean(raw.completed),
    breaks_taken: clampNumber(raw.breaks_taken, 0, 100, 0),
    signal_quality: sanitizeQuality(raw.signal_quality),
    available_measurements: {
      pulse: Boolean(avail.pulse),
      breathing: Boolean(avail.breathing),
      hrv: Boolean(avail.hrv),
    },
  };

  if (sanitized.available_measurements.pulse && isFiniteNumber(raw.avg_pulse)) {
    sanitized.avg_pulse = clampNumber(raw.avg_pulse, 25, 220, null);
  }
  if (sanitized.available_measurements.breathing && isFiniteNumber(raw.avg_breathing_rate)) {
    sanitized.avg_breathing_rate = clampNumber(raw.avg_breathing_rate, 4, 60, null);
  }
  if (sanitized.available_measurements.hrv && isFiniteNumber(raw.avg_hrv_rmssd)) {
    sanitized.avg_hrv_rmssd = clampNumber(raw.avg_hrv_rmssd, 1, 300, null);
  }

  return sanitized;
}

export function buildSummaryMessages(payload) {
  const safe = sanitizeSessionPayload(payload);
  return [
    { role: 'system', content: SYSTEM_PROMPT },
    {
      role: 'user',
      content: [
        'Generate a concise post-session summary as JSON with keys:',
        'summary (string, 2-3 sentences),',
        'patterns (array of up to 3 cautious observable notes),',
        'recommendations (array of up to 3 practical productivity tips).',
        'Structured session data:',
        JSON.stringify(safe),
      ].join('\n'),
    },
  ];
}

export function buildCoachMessages(question, recentSessions = []) {
  if (typeof question !== 'string' || question.trim().length === 0) {
    throw new Error('Question must be a non-empty string.');
  }
  const safeSessions = Array.isArray(recentSessions)
    ? recentSessions.slice(0, 5).map(sanitizeSessionPayload)
    : [];

  return [
    { role: 'system', content: SYSTEM_PROMPT },
    {
      role: 'user',
      content: [
        safeSessions.length > 0
          ? `Recent structured sessions (no raw video): ${JSON.stringify(safeSessions)}`
          : 'No recent session biometric data was shared.',
        `User question: ${question.trim().slice(0, 800)}`,
      ].join('\n\n'),
    },
  ];
}

function isFiniteNumber(value) {
  return typeof value === 'number' && Number.isFinite(value);
}

function clampNumber(value, min, max, fallback) {
  if (!isFiniteNumber(value)) return fallback;
  return Math.min(max, Math.max(min, Math.round(value * 10) / 10));
}

function sanitizeQuality(value) {
  const allowed = new Set(['good', 'fair', 'poor', 'none']);
  if (typeof value !== 'string') return 'none';
  const normalized = value.toLowerCase();
  return allowed.has(normalized) ? normalized : 'none';
}
