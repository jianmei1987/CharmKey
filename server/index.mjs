import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  PERSONAS,
  parseScreenshotWithVisionLLM,
  generateHighEQRepliesWithLLM,
  generateWithLocalHighEQEngine,
  simulateHerReply
} from './charmEngine.mjs';
import { ProfileStore } from './profileStore.mjs';
import { SnapshotAndReleaseStore } from './snapshotStore.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const WEB_PREVIEW_DIR = path.resolve(__dirname, '../web-preview');

function loadDotEnv() {
  const envPath = path.join(__dirname, '.env');
  if (!fs.existsSync(envPath)) return;
  const lines = fs.readFileSync(envPath, 'utf8').split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eqIdx = trimmed.indexOf('=');
    if (eqIdx === -1) continue;
    const key = trimmed.slice(0, eqIdx).trim();
    const val = trimmed.slice(eqIdx + 1).trim().replace(/^['"]|['"]$/g, '');
    if (!(key in process.env)) {
      process.env[key] = val;
    }
  }
}

loadDotEnv();

const PORT = Number(process.env.PORT || 8787);
const ACCESS_TOKEN = process.env.SERVER_ACCESS_TOKEN || 'charmkey-dev-token';
const LLM_CONFIG = {
  baseUrl: (process.env.LLM_BASE_URL || 'https://api.openai.com/v1').replace(/\/$/, ''),
  apiKey: (process.env.LLM_API_KEY || '').trim(),
  chatModel: process.env.LLM_CHAT_MODEL || 'gpt-4o-mini',
  visionModel: process.env.LLM_VISION_MODEL || 'gpt-4o'
};

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.ipa': 'application/octet-stream',
  '.zip': 'application/zip',
  '.plist': 'application/xml; charset=utf-8'
};

function sendJSON(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization'
  });
  res.end(body);
}

function readJSONBody(req, maxBytes = 15 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error('Payload too large'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8');
      if (!raw.trim()) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new Error('Invalid JSON body'));
      }
    });
    req.on('error', reject);
  });
}

function checkAuth(req) {
  if (!ACCESS_TOKEN) return true;
  const header = req.headers.authorization || '';
  return header === `Bearer ${ACCESS_TOKEN}`;
}

function readRawBody(req, maxBytes = 120 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error('Upload too large'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

function serveStaticFile(reqPath, res) {
  let cleanPath = reqPath.split('?')[0];
  if (cleanPath === '/' || cleanPath === '') cleanPath = '/index.html';
  else if (cleanPath === '/download' || cleanPath === '/download/') cleanPath = '/download.html';
  const resolved = path.resolve(WEB_PREVIEW_DIR, '.' + cleanPath);
  if (!resolved.startsWith(WEB_PREVIEW_DIR)) {
    res.writeHead(403);
    res.end('Forbidden');
    return;
  }
  if (!fs.existsSync(resolved) || fs.statSync(resolved).isDirectory()) {
    res.writeHead(404);
    res.end('Not Found');
    return;
  }
  const ext = path.extname(resolved).toLowerCase();
  res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
  fs.createReadStream(resolved).pipe(res);
}

export function createCharmKeyServer({ dataFilePath, snapshotFilePath, releasesDir } = {}) {
  const profileStore = new ProfileStore(dataFilePath);
  const snapshotStore = new SnapshotAndReleaseStore({
    snapshotFile: snapshotFilePath,
    releasesDir
  });

  return http.createServer(async (req, res) => {
    const urlObj = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
    const pathname = urlObj.pathname;

    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization'
      });
      res.end();
      return;
    }

    if (pathname.startsWith('/releases/') && req.method === 'GET') {
      const requestedName = decodeURIComponent(pathname.slice('/releases/'.length));
      const filePath = snapshotStore.resolveReleaseFile(requestedName);
      if (!filePath) {
        res.writeHead(404);
        res.end('Release file not found');
        return;
      }
      const stat = fs.statSync(filePath);
      const ext = path.extname(filePath).toLowerCase();
      res.writeHead(200, {
        'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
        'Content-Length': stat.size,
        'Content-Disposition': `attachment; filename="${path.basename(filePath)}"`
      });
      fs.createReadStream(filePath).pipe(res);
      return;
    }

    if (pathname.startsWith('/api/')) {
      if (pathname === '/api/v1/health' && req.method === 'GET') {
        const rel = snapshotStore.listReleases();
        return sendJSON(res, 200, {
          status: 'ok',
          mode: LLM_CONFIG.apiKey ? 'live_llm' : 'local_demo_engine',
          chatModel: LLM_CONFIG.apiKey ? LLM_CONFIG.chatModel : 'charmkey-personalized-eq-v2',
          visionModel: LLM_CONFIG.apiKey ? LLM_CONFIG.visionModel : 'apple-vision-spatial-parser',
          profileCount: profileStore.listProfiles().length,
          hasIpaRelease: Boolean(rel.latestIpa),
          version: '2.1.0'
        });
      }

      if (pathname === '/api/v1/releases/latest' && req.method === 'GET') {
        return sendJSON(res, 200, snapshotStore.listReleases());
      }

      if (pathname === '/api/v1/styles' && req.method === 'GET') {
        return sendJSON(res, 200, { personas: PERSONAS });
      }

      if (!checkAuth(req)) {
        return sendJSON(res, 401, { error: 'Unauthorized: Bearer token mismatch' });
      }

      try {
        // --- Free-Apple-ID Cloud Keyboard Snapshot Bridge ---
        if (pathname === '/api/v1/snapshot/latest' && req.method === 'GET') {
          let snap = snapshotStore.loadSnapshot();
          if (!snap) {
            const first = profileStore.listProfiles()[0];
            if (first) {
              const generated = generateWithLocalHighEQEngine({
                messages: first.chatHistory || [],
                crushProfile: first,
                persona: first.styleProfile?.preferredPersona || 'humorous_tease',
                intensity: first.styleProfile?.preferredIntensity || 3
              });
              snap = snapshotStore.saveSnapshot({
                activeCrushID: first.id,
                contactName: first.nickname,
                stage: first.stage,
                selectedPersona: first.styleProfile?.preferredPersona || 'humorous_tease',
                intensity: first.styleProfile?.preferredIntensity || 3,
                messages: (first.chatHistory || []).slice(-12),
                insight: generated.insight,
                suggestions: generated.suggestions,
                captureMethod: 'cloud_initial'
              });
            }
          }
          return sendJSON(res, 200, { snapshot: snap });
        }

        if (pathname === '/api/v1/snapshot/latest' && req.method === 'POST') {
          const body = await readJSONBody(req);
          const saved = snapshotStore.saveSnapshot(body.snapshot || body);
          return sendJSON(res, 200, { snapshot: saved });
        }

        if (pathname === '/api/v1/releases/upload' && req.method === 'POST') {
          const filename = String(req.headers['x-release-filename'] || 'CharmKey-unsigned.ipa');
          const rawBuf = await readRawBody(req);
          if (!rawBuf || rawBuf.length === 0) {
            return sendJSON(res, 400, { error: 'Empty upload body' });
          }
          const updatedReleases = snapshotStore.saveReleaseBinary(filename, rawBuf);
          return sendJSON(res, 200, { uploaded: filename, releases: updatedReleases });
        }

        // --- Per-Person Profiles & Chat History Endpoints ---
        if (pathname === '/api/v1/profiles' && req.method === 'GET') {
          return sendJSON(res, 200, { profiles: profileStore.listProfiles() });
        }

        if (pathname === '/api/v1/profiles' && req.method === 'POST') {
          const body = await readJSONBody(req);
          const saved = profileStore.upsertProfile(body);
          return sendJSON(res, 200, { profile: saved });
        }

        const profileMatch = pathname.match(/^\/api\/v1\/profiles\/([^/]+)$/);
        if (profileMatch) {
          const profileId = decodeURIComponent(profileMatch[1]);
          if (req.method === 'GET') {
            const p = profileStore.getById(profileId);
            if (!p) return sendJSON(res, 404, { error: 'Profile not found' });
            return sendJSON(res, 200, { profile: { ...p, recentMessages: (p.chatHistory || []).slice(-12) } });
          }
          if (req.method === 'DELETE') {
            const ok = profileStore.deleteProfile(profileId);
            return sendJSON(res, ok ? 200 : 404, { deleted: ok });
          }
        }

        const messagesMatch = pathname.match(/^\/api\/v1\/profiles\/([^/]+)\/messages$/);
        if (messagesMatch) {
          const profileId = decodeURIComponent(messagesMatch[1]);
          if (req.method === 'POST') {
            const body = await readJSONBody(req);
            const incoming = Array.isArray(body.messages)
              ? body.messages
              : body.message
                ? [body.message]
                : [];
            const updated = profileStore.recordMessages(profileId, incoming, { source: body.source || 'manual' });
            if (!updated) return sendJSON(res, 404, { error: 'Profile not found' });
            return sendJSON(res, 200, { profile: updated });
          }
          if (req.method === 'DELETE') {
            const cleared = profileStore.clearMessages(profileId);
            if (!cleared) return sendJSON(res, 404, { error: 'Profile not found' });
            return sendJSON(res, 200, { profile: cleared });
          }
        }

        const body = await readJSONBody(req);

        if (pathname === '/api/v1/vision-parse' && req.method === 'POST') {
          const parsed = await parseScreenshotWithVisionLLM(body, LLM_CONFIG);
          return sendJSON(res, 200, parsed);
        }

        if (pathname === '/api/v1/generate-replies' && req.method === 'POST') {
          const incomingProfile = body.crushProfile || {};
          const stored = profileStore.resolveOrCreate({
            crushId: body.crushId || incomingProfile.id,
            nickname: incomingProfile.nickname,
            incomingProfile
          });

          // Merge any newly provided messages into her persistent server history
          const incomingMessages = Array.isArray(body.messages) ? body.messages : [];
          if (incomingMessages.length > 0) {
            profileStore.recordMessages(stored.id, incomingMessages, { source: 'context_api' });
          }

          const latestProfile = profileStore.getById(stored.id);
          const mergedProfile = {
            ...latestProfile,
            ...(incomingProfile.styleProfile ? { styleProfile: { ...latestProfile.styleProfile, ...incomingProfile.styleProfile } } : {})
          };

          const persona = body.persona || mergedProfile.styleProfile?.preferredPersona || 'humorous_tease';
          const intensity = body.intensity || mergedProfile.styleProfile?.preferredIntensity || 3;
          const contextMessages = latestProfile.chatHistory || incomingMessages;

          let generated;
          try {
            generated = await generateHighEQRepliesWithLLM(
              { messages: contextMessages, crushProfile: mergedProfile, persona, intensity },
              LLM_CONFIG
            );
          } catch (err) {
            console.warn('[CharmKey] LLM fallback activated:', err.message);
            generated = generateWithLocalHighEQEngine({
              messages: contextMessages,
              crushProfile: mergedProfile,
              persona,
              intensity
            });
          }

          const updatedProfile = profileStore.recordMessages(stored.id, [], {
            temperatureScore: generated.insight.temperatureScore
          });

          const responsePayload = {
            detectedContactName: updatedProfile.nickname,
            profileId: updatedProfile.id,
            profile: updatedProfile,
            messages: updatedProfile.chatHistory.slice(-20),
            insight: generated.insight,
            suggestions: generated.suggestions,
            capturedAt: new Date().toISOString(),
            sourceAppHint: 'ContextAPI',
            usedMockMode: generated.usedMockMode
          };

          snapshotStore.saveSnapshot({
            activeCrushID: updatedProfile.id,
            contactName: updatedProfile.nickname,
            stage: updatedProfile.stage,
            selectedPersona: persona,
            intensity,
            messages: updatedProfile.chatHistory.slice(-12),
            insight: generated.insight,
            suggestions: generated.suggestions,
            updatedAt: responsePayload.capturedAt,
            captureMethod: 'cloud_generate'
          });

          return sendJSON(res, 200, responsePayload);
        }

        if (pathname === '/api/v1/screenshot-to-replies' && req.method === 'POST') {
          const incomingProfile = body.crushProfile || {};

          let parsed;
          try {
            parsed = await parseScreenshotWithVisionLLM(body, LLM_CONFIG);
          } catch (err) {
            console.warn('[CharmKey] Vision LLM fallback activated:', err.message);
            parsed = {
              detectedContactName: body.detectedContactName || incomingProfile.nickname || null,
              messages: Array.isArray(body.ocrMessages) ? body.ocrMessages : [],
              sourceAppHint: 'FallbackOCR',
              usedVisionLLM: false
            };
          }

          const resolvedName = parsed.detectedContactName || body.detectedContactName || incomingProfile.nickname;
          const stored = profileStore.resolveOrCreate({
            crushId: body.crushId || incomingProfile.id,
            nickname: resolvedName,
            incomingProfile
          });

          const newMessages = Array.isArray(parsed.messages) ? parsed.messages : [];
          if (newMessages.length > 0) {
            profileStore.recordMessages(stored.id, newMessages, { source: 'screenshot' });
          }

          const latestProfile = profileStore.getById(stored.id);
          const contextMessages = (latestProfile.chatHistory && latestProfile.chatHistory.length > 0)
            ? latestProfile.chatHistory
            : [{ id: 'demo-1', speaker: 'her', text: '在干嘛呢，突然有点想找你聊天', confidence: 1.0 }];

          const persona = body.persona || latestProfile.styleProfile?.preferredPersona || 'humorous_tease';
          const intensity = body.intensity || latestProfile.styleProfile?.preferredIntensity || 3;

          let generated;
          try {
            generated = await generateHighEQRepliesWithLLM(
              { messages: contextMessages, crushProfile: latestProfile, persona, intensity },
              LLM_CONFIG
            );
          } catch (err) {
            console.warn('[CharmKey] Chat LLM fallback activated:', err.message);
            generated = generateWithLocalHighEQEngine({
              messages: contextMessages,
              crushProfile: latestProfile,
              persona,
              intensity
            });
          }

          const updatedProfile = profileStore.recordMessages(stored.id, [], {
            temperatureScore: generated.insight.temperatureScore
          });

          const responsePayload = {
            detectedContactName: updatedProfile.nickname,
            profileId: updatedProfile.id,
            profile: updatedProfile,
            messages: updatedProfile.chatHistory.slice(-20),
            insight: generated.insight,
            suggestions: generated.suggestions,
            capturedAt: new Date().toISOString(),
            sourceAppHint: parsed.sourceAppHint || 'WeChat',
            usedMockMode: generated.usedMockMode
          };

          snapshotStore.saveSnapshot({
            activeCrushID: updatedProfile.id,
            contactName: updatedProfile.nickname,
            stage: updatedProfile.stage,
            selectedPersona: persona,
            intensity,
            messages: updatedProfile.chatHistory.slice(-12),
            insight: generated.insight,
            suggestions: generated.suggestions,
            updatedAt: responsePayload.capturedAt,
            captureMethod: 'back_tap_screenshot'
          });

          return sendJSON(res, 200, responsePayload);
        }

        if (pathname === '/api/v1/simulate-her-reply' && req.method === 'POST') {
          const profile = (body.crushId && profileStore.getById(body.crushId))
            || (body.nickname && profileStore.findByNickname(body.nickname))
            || { nickname: body.nickname || '小鹿' };
          const reply = simulateHerReply(body.userMessage || '', profile);

          let updatedProfile = null;
          if (profile.id) {
            const toRecord = [];
            if (body.userMessage) {
              toRecord.push({ speaker: 'me', text: body.userMessage, source: 'sent_reply' });
            }
            toRecord.push({ speaker: 'her', text: reply, source: 'her_reply' });
            updatedProfile = profileStore.recordMessages(profile.id, toRecord, { source: 'chat' });
          }

          return sendJSON(res, 200, { reply, profile: updatedProfile });
        }

        return sendJSON(res, 404, { error: `Unknown endpoint: ${pathname}` });
      } catch (err) {
        return sendJSON(res, 400, { error: err.message });
      }
    }

    serveStaticFile(pathname, res);
  });
}

if (process.argv[1] && path.resolve(process.argv[1]) === __filename) {
  const server = createCharmKeyServer();
  server.listen(PORT, '0.0.0.0', () => {
    const mode = LLM_CONFIG.apiKey ? `LIVE LLM (${LLM_CONFIG.chatModel} + ${LLM_CONFIG.visionModel})` : 'LOCAL PERSONALIZED HIGH-EQ ENGINE';
    console.log(`\n✨ CharmKey Proxy & iOS Simulator v2.0 running at http://0.0.0.0:${PORT}`);
    console.log(`   Mode: ${mode}`);
    console.log(`   Auth Token: ${ACCESS_TOKEN}\n`);
  });
}
