import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createCharmKeyServer } from './index.mjs';
import { mergeChatMessages } from './profileStore.mjs';

const tempFile = path.join(os.tmpdir(), `charmkey-test-${Date.now()}.json`);
const tempSnap = path.join(os.tmpdir(), `charmkey-snap-${Date.now()}.json`);
const tempRelDir = path.join(os.tmpdir(), `charmkey-rel-${Date.now()}`);
const server = createCharmKeyServer({
  dataFilePath: tempFile,
  snapshotFilePath: tempSnap,
  releasesDir: tempRelDir
});

await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const { port } = server.address();
const base = `http://127.0.0.1:${port}`;
const authHeader = {
  'Content-Type': 'application/json',
  Authorization: 'Bearer charmkey-dev-token'
};

try {
  // 1. Overlapping screenshot deduplication unit test
  const merged = mergeChatMessages(
    [
      { speaker: 'her', text: '今天累死了' },
      { speaker: 'me', text: '摸摸头，吃晚饭了吗' }
    ],
    [
      { speaker: 'me', text: '摸摸头，吃晚饭了吗' },
      { speaker: 'her', text: '还没呢，想吃甜品' }
    ]
  );
  assert.equal(merged.length, 3);
  assert.equal(merged[2].text, '还没呢，想吃甜品');
  console.log('  [PASS] Overlapping screenshot history merges without duplicate bubbles');

  // 2. Health check
  const healthRes = await fetch(`${base}/api/v1/health`);
  assert.equal(healthRes.status, 200);
  const health = await healthRes.json();
  assert.equal(health.status, 'ok');
  assert.ok(health.profileCount >= 3);
  console.log('  [PASS] GET /api/v1/health (v2 with profile count)');

  // 3. Auth enforcement
  const unauthRes = await fetch(`${base}/api/v1/profiles`);
  assert.equal(unauthRes.status, 401);
  console.log('  [PASS] Bearer token authentication enforced (401)');

  // 4. Create custom girl profile with distinct style & memory
  const createRes = await fetch(`${base}/api/v1/profiles`, {
    method: 'POST',
    headers: authHeader,
    body: JSON.stringify({
      nickname: '安琪',
      stage: 'playful_banter',
      personalityTags: ['外向毒舌', '爱接梗'],
      interests: ['脱口秀', '手冲咖啡'],
      styleProfile: {
        preferredPersona: 'humorous_tease',
        preferredIntensity: 4,
        herVibe: '外向互怼型 · 吃势均力敌的幽默反杀',
        replyToneGuide: '短句机智反杀，别太客气',
        taboos: ['别写小作文'],
        memoryFacts: ['周末常去听脱口秀']
      }
    })
  });
  assert.equal(createRes.status, 200);
  const created = (await createRes.json()).profile;
  assert.equal(created.nickname, '安琪');
  console.log('  [PASS] POST /api/v1/profiles (custom style profile persisted)');

  // 5. Screenshot-to-replies automatically matches 安琪, appends messages & extracts memory
  const s2rRes = await fetch(`${base}/api/v1/screenshot-to-replies`, {
    method: 'POST',
    headers: authHeader,
    body: JSON.stringify({
      detectedContactName: '安琪',
      ocrMessages: [
        { speaker: 'her', text: '你这么会说话，是不是平时对每个女生都这样啊？' }
      ]
    })
  });
  assert.equal(s2rRes.status, 200);
  const s2r = await s2rRes.json();
  assert.equal(s2r.profileId, created.id);
  assert.equal(s2r.profile.chatHistory.length, 1);
  assert.equal(s2r.suggestions[0].persona, 'humorous_tease'); // auto-selected from her styleProfile!
  console.log('  [PASS] POST /api/v1/screenshot-to-replies (auto-matched profile + persisted history + tailored persona)');

  // 6. Second screenshot with overlapping turn + new turn appends cleanly
  const s2rRes2 = await fetch(`${base}/api/v1/screenshot-to-replies`, {
    method: 'POST',
    headers: authHeader,
    body: JSON.stringify({
      detectedContactName: '安琪',
      ocrMessages: [
        { speaker: 'her', text: '你这么会说话，是不是平时对每个女生都这样啊？' },
        { speaker: 'me', text: '别人哪有你这么能接梗' },
        { speaker: 'her', text: '刚领养了一只小猫，今天上班累死了' }
      ]
    })
  });
  assert.equal(s2rRes2.status, 200);
  const s2r2 = await s2rRes2.json();
  assert.equal(s2r2.profile.chatHistory.length, 3);
  assert.ok(s2r2.profile.interests.includes('猫'));
  assert.ok(s2r2.profile.styleProfile.memoryFacts.some((f) => f.includes('猫')));
  console.log('  [PASS] Multi-screenshot incremental history merge & auto-memory extraction');

  // 7. Verify different girls get distinct style-tailored replies for the same input
  const xiaoluRes = await fetch(`${base}/api/v1/generate-replies`, {
    method: 'POST',
    headers: authHeader,
    body: JSON.stringify({
      crushId: 'crush-xiaolu',
      messages: [{ speaker: 'her', text: '你这么会说话，是不是平时对每个女生都这样啊？' }]
    })
  });
  const xiaoluData = await xiaoluRes.json();
  assert.equal(xiaoluData.suggestions[0].persona, 'warm_empathy'); // 小鹿 prefers warm_empathy
  assert.notEqual(xiaoluData.suggestions[0].text, s2r.suggestions[0].text);
  console.log('  [PASS] Personalized reply differentiation verified across different girls');

  // 8. Cloud snapshot bridge (Free Apple ID sync without App Groups)
  const snapRes = await fetch(`${base}/api/v1/snapshot/latest`, { headers: authHeader });
  assert.equal(snapRes.status, 200);
  const snapData = await snapRes.json();
  assert.equal(snapData.snapshot.contactName, '小鹿');
  assert.ok(snapData.snapshot.suggestions.length >= 3);
  console.log('  [PASS] GET /api/v1/snapshot/latest (Free-Apple-ID cloud bridge)');

  // 9. Release upload & download endpoint
  const upRes = await fetch(`${base}/api/v1/releases/upload`, {
    method: 'POST',
    headers: {
      Authorization: 'Bearer charmkey-dev-token',
      'X-Release-Filename': 'CharmKey-test.ipa'
    },
    body: Buffer.from('PK\x03\x04dummy-ipa-payload')
  });
  assert.equal(upRes.status, 200);
  const relRes = await fetch(`${base}/api/v1/releases/latest`);
  assert.equal(relRes.status, 200);
  const relJson = await relRes.json();
  assert.equal(relJson.latestIpa.filename, 'CharmKey-test.ipa');
  const dlRes = await fetch(`${base}/releases/CharmKey-test.ipa`);
  assert.equal(dlRes.status, 200);
  console.log('  [PASS] POST /api/v1/releases/upload & GET /releases/:file');

  console.log('\nAll 9 CharmKey v2.1 Per-Person Memory, Cloud Snapshot & Release tests passed!');
} finally {
  server.close();
  fs.rmSync(tempFile, { force: true });
  fs.rmSync(tempSnap, { force: true });
  fs.rmSync(tempRelDir, { recursive: true, force: true });
}
