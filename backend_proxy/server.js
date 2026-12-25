import http from 'node:http';
import {
  buildCoachMessages,
  buildSummaryMessages,
} from './promptBuilder.js';

const PORT = Number(process.env.PORT || 8787);
const OPENROUTER_API_KEY = process.env.OPENROUTER_API_KEY || '';
const OPENROUTER_MODEL = process.env.OPENROUTER_MODEL || 'openai/gpt-4o-mini';
const APP_REFERER = process.env.APP_REFERER || 'https://focusflow-ai.local';
const APP_TITLE = process.env.APP_TITLE || 'FocusFlow AI';
const MAX_BODY_BYTES = 32 * 1024;

function sendJson(res, status, data) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  res.end(JSON.stringify(data));
}

function readJson(req) {
  return new Promise((resolve, reject) => {
    let bytes = 0;
    const chunks = [];
    req.on('data', (chunk) => {
      bytes += chunk.length;
      if (bytes > MAX_BODY_BYTES) {
        reject(new Error('Request body too large.'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        reject(new Error('Invalid JSON body.'));
      }
    });
    req.on('error', reject);
  });
}

async function callOpenRouter(messages) {
  if (!OPENROUTER_API_KEY) {
    const err = new Error('Server OPENROUTER_API_KEY is not configured.');
    err.statusCode = 503;
    throw err;
  }

  const response = await fetch('https://openrouter.ai/api/v1/chat/completions', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${OPENROUTER_API_KEY}`,
      'Content-Type': 'application/json',
      'HTTP-Referer': APP_REFERER,
      'X-Title': APP_TITLE,
    },
    body: JSON.stringify({
      model: OPENROUTER_MODEL,
      messages,
      temperature: 0.4,
      max_tokens: 450,
    }),
  });

  if (!response.ok) {
    const detail = await response.text().catch(() => '');
    const err = new Error(`OpenRouter request failed (${response.status}): ${detail.slice(0, 200)}`);
    err.statusCode = 502;
    throw err;
  }

  const json = await response.json();
  const content = json?.choices?.[0]?.message?.content;
  if (!content) {
    const err = new Error('Empty completion from OpenRouter.');
    err.statusCode = 502;
    throw err;
  }
  return content;
}

function parseSummaryJson(rawContent) {
  try {
    const cleaned = rawContent
      .replace(/^```json\s*/i, '')
      .replace(/```$/i, '')
      .trim();
    const parsed = JSON.parse(cleaned);
    return {
      summary: String(parsed.summary || '').trim(),
      patterns: Array.isArray(parsed.patterns)
        ? parsed.patterns.map(String).slice(0, 3)
        : [],
      recommendations: Array.isArray(parsed.recommendations)
        ? parsed.recommendations.map(String).slice(0, 3)
        : [],
    };
  } catch {
    return {
      summary: rawContent.trim(),
      patterns: [],
      recommendations: [],
    };
  }
}

export function createServer() {
  return http.createServer(async (req, res) => {
    const url = new URL(req.url || '/', `http://localhost:${PORT}`);

    if (req.method === 'GET' && url.pathname === '/health') {
      return sendJson(res, 200, {
        status: 'ok',
        configured: Boolean(OPENROUTER_API_KEY),
        model: OPENROUTER_MODEL,
      });
    }

    if (req.method === 'POST' && url.pathname === '/api/v1/session-summary') {
      try {
        const body = await readJson(req);
        const messages = buildSummaryMessages(body);
        const content = await callOpenRouter(messages);
        return sendJson(res, 200, parseSummaryJson(content));
      } catch (err) {
        return sendJson(res, err.statusCode || 400, { error: err.message });
      }
    }

    if (req.method === 'POST' && url.pathname === '/api/v1/coach-chat') {
      try {
        const body = await readJson(req);
        const messages = buildCoachMessages(body.question, body.recent_sessions);
        const reply = await callOpenRouter(messages);
        return sendJson(res, 200, { reply: reply.trim() });
      } catch (err) {
        return sendJson(res, err.statusCode || 400, { error: err.message });
      }
    }

    return sendJson(res, 404, { error: 'Not found' });
  });
}

if (import.meta.url === `file://${process.argv[1]}` || process.argv[1]?.endsWith('server.js')) {
  const server = createServer();
  server.listen(PORT, () => {
    console.log(`FocusFlow AI proxy listening on http://localhost:${PORT}`);
  });
}
