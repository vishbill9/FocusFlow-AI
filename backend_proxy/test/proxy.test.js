import test from 'node:test';
import assert from 'node:assert/strict';
import {
  sanitizeSessionPayload,
  buildSummaryMessages,
  buildCoachMessages,
  SYSTEM_PROMPT,
} from '../promptBuilder.js';

test('sanitizes valid PRD structured payload without fabricating unavailable metrics', () => {
  const result = sanitizeSessionPayload({
    session_duration_minutes: 25,
    completed: true,
    breaks_taken: 1,
    signal_quality: 'good',
    available_measurements: {
      pulse: true,
      breathing: true,
      hrv: false,
    },
    avg_pulse: 72.44,
    avg_hrv_rmssd: 45, // should be dropped because hrv is unavailable
  });

  assert.equal(result.session_duration_minutes, 25);
  assert.equal(result.completed, true);
  assert.equal(result.breaks_taken, 1);
  assert.equal(result.signal_quality, 'good');
  assert.equal(result.avg_pulse, 72.4);
  assert.equal(result.avg_hrv_rmssd, undefined);
});

test('rejects forbidden image/video fields', () => {
  assert.throws(
    () => sanitizeSessionPayload({ image: 'base64data', completed: true }),
    /Forbidden media\/image field rejected/
  );
  assert.throws(
    () => sanitizeSessionPayload({ video: 'raw', completed: true }),
    /Forbidden media\/image field rejected/
  );
});

test('summary prompt includes non-medical safety instructions', () => {
  const messages = buildSummaryMessages({
    session_duration_minutes: 50,
    completed: true,
    breaks_taken: 2,
    signal_quality: 'fair',
    available_measurements: { pulse: true, breathing: false, hrv: false },
  });

  assert.equal(messages[0].role, 'system');
  assert.equal(messages[0].content, SYSTEM_PROMPT);
  assert.match(messages[0].content, /NOT a medical application/);
  assert.match(messages[1].content, /50/);
});

test('coach prompt rejects blank questions and trims long history', () => {
  assert.throws(() => buildCoachMessages('   '), /non-empty string/);
  const messages = buildCoachMessages('How was my session?', [
    { session_duration_minutes: 25, completed: true },
    { session_duration_minutes: 45, completed: true },
    { session_duration_minutes: 50, completed: false },
    { session_duration_minutes: 30, completed: true },
    { session_duration_minutes: 15, completed: true },
    { session_duration_minutes: 10, completed: true },
  ]);
  assert.equal(messages.length, 2);
  assert.doesNotMatch(messages[1].content, /"session_duration_minutes":10/);
});
