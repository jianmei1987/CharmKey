const AUTH_TOKEN = 'charmkey-dev-token';
const API_BASE = new URL('.', window.location.href).href.replace(/\/$/, '');

const PERSONAS = [
  { id: 'humorous_tease', title: '幽默拉扯' },
  { id: 'warm_empathy', title: '温柔共情' },
  { id: 'push_pull', title: '欲擒故纵' },
  { id: 'sweet_flirt', title: '嘴甜反撩' },
  { id: 'smooth_invite', title: '顺势邀约' },
  { id: 'ice_breaker', title: '高分破冰' }
];

const STAGE_LABELS = {
  just_met: '✨ 初识破冰',
  playful_banter: '😏 轻松拉扯',
  flirting_warmup: '🔥 暧昧升温',
  asking_out: '🍷 顺势邀约',
  comforting: '🫶 哄人化解'
};

const state = {
  profiles: [],
  activeProfileId: null,
  persona: 'humorous_tease',
  intensity: 3,
  suggestions: [],
  insight: null,
  uploadedImageBase64: null
};

const els = {
  serverBadge: document.getElementById('serverBadge'),
  screenshotFlash: document.getElementById('screenshotFlash'),
  dynamicIsland: document.getElementById('dynamicIsland'),
  islandText: document.getElementById('islandText'),
  chatContactName: document.getElementById('chatContactName'),
  chatStagePill: document.getElementById('chatStagePill'),
  chatStream: document.getElementById('chatStream'),
  wechatInput: document.getElementById('wechatInput'),
  wechatSendBtn: document.getElementById('wechatSendBtn'),
  kbContact: document.getElementById('kbContact'),
  kbMood: document.getElementById('kbMood'),
  kbTemp: document.getElementById('kbTemp'),
  kbIntensityBtn: document.getElementById('kbIntensityBtn'),
  kbRefreshBtn: document.getElementById('kbRefreshBtn'),
  personaStrip: document.getElementById('personaStrip'),
  suggestionsList: document.getElementById('suggestionsList'),
  quickEmojiBar: document.getElementById('quickEmojiBar'),
  backspaceBtn: document.getElementById('backspaceBtn'),
  kbSendBtn: document.getElementById('kbSendBtn'),
  profileGrid: document.getElementById('profileGrid'),
  toggleNewProfileBtn: document.getElementById('toggleNewProfileBtn'),
  newProfileForm: document.getElementById('newProfileForm'),
  newNickname: document.getElementById('newNickname'),
  newStage: document.getElementById('newStage'),
  newPreferredPersona: document.getElementById('newPreferredPersona'),
  newInterests: document.getElementById('newInterests'),
  newHerVibe: document.getElementById('newHerVibe'),
  createProfileConfirmBtn: document.getElementById('createProfileConfirmBtn'),
  cancelNewProfileBtn: document.getElementById('cancelNewProfileBtn'),
  saveStyleBtn: document.getElementById('saveStyleBtn'),
  editStage: document.getElementById('editStage'),
  editPersona: document.getElementById('editPersona'),
  editIntensity: document.getElementById('editIntensity'),
  editHerVibe: document.getElementById('editHerVibe'),
  editToneGuide: document.getElementById('editToneGuide'),
  editTaboos: document.getElementById('editTaboos'),
  editInterests: document.getElementById('editInterests'),
  memoryChips: document.getElementById('memoryChips'),
  backTapBtn: document.getElementById('backTapBtn'),
  clearHistoryBtn: document.getElementById('clearHistoryBtn'),
  screenshotFileInput: document.getElementById('screenshotFileInput'),
  uploadPreviewWrap: document.getElementById('uploadPreviewWrap'),
  uploadPreviewImg: document.getElementById('uploadPreviewImg'),
  uploadStatusText: document.getElementById('uploadStatusText'),
  radarMood: document.getElementById('radarMood'),
  radarSummary: document.getElementById('radarSummary'),
  radarTemp: document.getElementById('radarTemp'),
  radarDo: document.getElementById('radarDo'),
  radarDont: document.getElementById('radarDont'),
  customHerInput: document.getElementById('customHerInput'),
  sendAsHerBtn: document.getElementById('sendAsHerBtn')
};

function apiHeaders() {
  return {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${AUTH_TOKEN}`
  };
}

function activeProfile() {
  return state.profiles.find((p) => p.id === state.activeProfileId) || state.profiles[0] || null;
}

function replaceProfileInState(updated) {
  if (!updated) return;
  const idx = state.profiles.findIndex((p) => p.id === updated.id);
  if (idx >= 0) {
    state.profiles[idx] = updated;
  } else {
    state.profiles.unshift(updated);
  }
}

function showIslandToast(text, durationMs = 2600) {
  els.islandText.textContent = text;
  els.dynamicIsland.classList.add('expanded');
  clearTimeout(showIslandToast._timer);
  showIslandToast._timer = setTimeout(() => {
    els.dynamicIsland.classList.remove('expanded');
    els.islandText.textContent = 'CharmKey 就绪';
  }, durationMs);
}

function triggerScreenshotFlash() {
  els.screenshotFlash.classList.add('active');
  setTimeout(() => els.screenshotFlash.classList.remove('active'), 140);
}

function renderProfiles() {
  els.profileGrid.innerHTML = '';
  for (const p of state.profiles) {
    const btn = document.createElement('button');
    btn.className = `profile-card-btn ${p.id === state.activeProfileId ? 'active' : ''}`;
    const count = (p.chatHistory || []).length;
    const vibe = p.styleProfile?.herVibe || '轻松自然型';
    btn.innerHTML = `
      <div class="profile-card-top">
        <strong>${p.nickname}</strong>
        <span class="profile-count-pill">${count}条记忆</span>
      </div>
      <div class="profile-card-vibe"></div>
    `;
    btn.querySelector('.profile-card-vibe').textContent = vibe;
    btn.onclick = () => selectProfile(p.id, true);
    els.profileGrid.appendChild(btn);
  }
}

function renderStyleEditor() {
  const p = activeProfile();
  if (!p) return;
  const sp = p.styleProfile || {};
  els.editStage.value = p.stage || 'playful_banter';
  els.editPersona.value = sp.preferredPersona || 'humorous_tease';
  els.editIntensity.value = String(sp.preferredIntensity || 3);
  els.editHerVibe.value = sp.herVibe || '';
  els.editToneGuide.value = sp.replyToneGuide || '';
  els.editTaboos.value = (sp.taboos || []).join('，');
  els.editInterests.value = (p.interests || []).join('，');

  els.memoryChips.innerHTML = '';
  const facts = sp.memoryFacts || [];
  if (facts.length === 0) {
    els.memoryChips.innerHTML = '<span class="memory-chip">暂无记忆，发送消息或截屏后自动提取</span>';
  } else {
    for (const f of facts) {
      const span = document.createElement('span');
      span.className = 'memory-chip';
      span.textContent = f;
      els.memoryChips.appendChild(span);
    }
  }
}

function renderChat() {
  const p = activeProfile();
  if (!p) return;
  const history = p.chatHistory || [];
  els.chatContactName.textContent = p.nickname;
  els.chatStagePill.textContent = `${STAGE_LABELS[p.stage] || '✨ 互动中'} · ${history.length}条云端记忆`;
  els.chatStream.innerHTML = '';

  if (history.length === 0) {
    const empty = document.createElement('div');
    empty.style.cssText = 'text-align:center;color:#9ca3af;font-size:12px;margin-top:24px;';
    empty.textContent = `还没有与「${p.nickname}」的聊天记录，可以在右侧模拟她发一句，或直接上传截屏～`;
    els.chatStream.appendChild(empty);
    return;
  }

  for (const msg of history) {
    const row = document.createElement('div');
    row.className = `msg-row ${msg.speaker}`;

    const avatar = document.createElement('div');
    avatar.className = `avatar ${msg.speaker}`;
    avatar.textContent = msg.speaker === 'her' ? '👧🏻' : '😎';

    const bubble = document.createElement('div');
    bubble.className = 'bubble';
    bubble.textContent = msg.text;

    row.append(avatar, bubble);
    els.chatStream.appendChild(row);
  }
  els.chatStream.scrollTop = els.chatStream.scrollHeight;
}

function renderPersonas() {
  els.personaStrip.innerHTML = '';
  for (const p of PERSONAS) {
    const btn = document.createElement('button');
    btn.className = `persona-chip ${p.id === state.persona ? 'active' : ''}`;
    btn.textContent = p.title;
    btn.onclick = () => {
      state.persona = p.id;
      renderPersonas();
      requestReplies(false);
    };
    els.personaStrip.appendChild(btn);
  }
  els.kbIntensityBtn.textContent = `拉扯 Lv.${state.intensity}`;
}

function renderInsightAndSuggestions() {
  const p = activeProfile();
  if (state.insight && p) {
    els.kbContact.textContent = `✨ ${p.nickname}`;
    els.kbMood.textContent = state.insight.herMood;
    els.kbTemp.textContent = `${state.insight.temperatureScore}°`;
    els.radarMood.textContent = state.insight.herMood;
    els.radarSummary.textContent = state.insight.intentSummary;
    els.radarTemp.textContent = `${state.insight.temperatureScore}°`;
    els.radarDo.textContent = state.insight.doAdvice;
    els.radarDont.textContent = state.insight.dontAdvice;
  }

  els.suggestionsList.innerHTML = '';
  for (const s of state.suggestions) {
    const card = document.createElement('button');
    card.className = 'suggestion-card';
    card.innerHTML = `
      <div class="suggestion-meta">
        <span class="style-tag">${s.styleTag} · ${s.charmScore}分</span>
        <span class="tap-cta">点击上屏 →</span>
      </div>
      <div class="suggestion-text"></div>
      <div class="suggestion-rationale"></div>
    `;
    card.querySelector('.suggestion-text').textContent = s.text;
    card.querySelector('.suggestion-rationale').textContent = `💡 ${s.rationale}`;
    card.onclick = () => {
      els.wechatInput.value = s.text;
      els.wechatInput.focus();
      showIslandToast('已上屏，点发送并自动记入历史 ✨', 1800);
    };
    els.suggestionsList.appendChild(card);
  }
}

function selectProfile(profileId, triggerGenerate = false) {
  state.activeProfileId = profileId;
  const p = activeProfile();
  if (!p) return;
  state.persona = p.styleProfile?.preferredPersona || 'humorous_tease';
  state.intensity = p.styleProfile?.preferredIntensity || 3;
  state.uploadedImageBase64 = null;
  els.uploadPreviewWrap.classList.add('hidden');
  renderProfiles();
  renderStyleEditor();
  renderPersonas();
  renderChat();
  if (triggerGenerate) {
    requestReplies(false);
  }
}

async function checkServerHealth() {
  try {
    const res = await fetch(`${API_BASE}/api/v1/health`);
    const data = await res.json();
    const label = data.mode === 'live_llm'
      ? `🟢 真实大模型已连接 (${data.chatModel}) · ${data.profileCount}份专属档案`
      : `🟢 云端代理在线 · 千人千面记忆引擎 (${data.profileCount}份档案)`;
    els.serverBadge.textContent = label;
  } catch {
    els.serverBadge.textContent = '🔴 后端代理未连接';
  }
}

async function loadProfilesFromServer() {
  const res = await fetch(`${API_BASE}/api/v1/profiles`, { headers: apiHeaders() });
  const data = await res.json();
  state.profiles = data.profiles || [];
  if (!state.activeProfileId && state.profiles.length > 0) {
    selectProfile(state.profiles[0].id, true);
  } else {
    renderProfiles();
    renderStyleEditor();
    renderChat();
  }
}

async function runBackTapCapture(customImageBase64 = null) {
  triggerScreenshotFlash();
  showIslandToast('📸 轻点背面截屏 → 识图并关联专属记忆...', 3000);
  await requestReplies(true, customImageBase64);
}

async function requestReplies(isScreenshotPipeline = false, imageBase64 = null) {
  const p = activeProfile();
  if (!p) return;
  try {
    const endpoint = isScreenshotPipeline
      ? `${API_BASE}/api/v1/screenshot-to-replies`
      : `${API_BASE}/api/v1/generate-replies`;

    const payload = isScreenshotPipeline
      ? {
          crushId: p.id,
          imageBase64: imageBase64 || state.uploadedImageBase64,
          ocrMessages: p.chatHistory || [],
          detectedContactName: p.nickname,
          crushProfile: p,
          persona: state.persona,
          intensity: state.intensity
        }
      : {
          crushId: p.id,
          messages: p.chatHistory || [],
          crushProfile: p,
          persona: state.persona,
          intensity: state.intensity
        };

    const res = await fetch(endpoint, {
      method: 'POST',
      headers: apiHeaders(),
      body: JSON.stringify(payload)
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const data = await res.json();

    if (data.profile) {
      replaceProfileInState(data.profile);
      state.activeProfileId = data.profile.id;
      renderProfiles();
      renderStyleEditor();
      renderChat();
    }

    state.insight = data.insight;
    state.suggestions = data.suggestions || [];
    renderInsightAndSuggestions();

    if (isScreenshotPipeline) {
      showIslandToast(`✨ 已关联「${p.nickname}」专属风格与记忆`, 2600);
    }
  } catch (err) {
    showIslandToast(`请求失败: ${err.message}`, 2800);
  }
}

async function saveActiveStyle() {
  const p = activeProfile();
  if (!p) return;
  const splitList = (str) => str.split(/[,，]/).map((s) => s.trim()).filter(Boolean);
  const updatedPayload = {
    id: p.id,
    nickname: p.nickname,
    stage: els.editStage.value,
    interests: splitList(els.editInterests.value),
    styleProfile: {
      ...(p.styleProfile || {}),
      preferredPersona: els.editPersona.value,
      preferredIntensity: Number(els.editIntensity.value),
      herVibe: els.editHerVibe.value.trim(),
      replyToneGuide: els.editToneGuide.value.trim(),
      taboos: splitList(els.editTaboos.value)
    }
  };

  const res = await fetch(`${API_BASE}/api/v1/profiles`, {
    method: 'POST',
    headers: apiHeaders(),
    body: JSON.stringify(updatedPayload)
  });
  const data = await res.json();
  if (data.profile) {
    replaceProfileInState(data.profile);
    state.persona = data.profile.styleProfile.preferredPersona;
    state.intensity = data.profile.styleProfile.preferredIntensity;
    renderProfiles();
    renderStyleEditor();
    renderPersonas();
    renderChat();
    showIslandToast(`💾 已保存「${data.profile.nickname}」专属风格并重新生成`, 2400);
    await requestReplies(false);
  }
}

async function sendCurrentWeChatInput() {
  const p = activeProfile();
  const text = els.wechatInput.value.trim();
  if (!text || !p) return;
  els.wechatInput.value = '';

  p.chatHistory = [...(p.chatHistory || []), { speaker: 'me', text }];
  renderChat();

  setTimeout(async () => {
    try {
      const res = await fetch(`${API_BASE}/api/v1/simulate-her-reply`, {
        method: 'POST',
        headers: apiHeaders(),
        body: JSON.stringify({ crushId: p.id, nickname: p.nickname, userMessage: text })
      });
      const data = await res.json();
      if (data.profile) {
        replaceProfileInState(data.profile);
        renderProfiles();
        renderStyleEditor();
        renderChat();
      }
      if (data.reply) {
        showIslandToast(`💌 ${p.nickname} 回复已自动存档，可点识图继续`, 2600);
      }
    } catch {
      // ignore
    }
  }, 600);
}

// Wire events
els.backTapBtn.onclick = () => runBackTapCapture();
els.kbRefreshBtn.onclick = () => requestReplies(false);
els.kbIntensityBtn.onclick = () => {
  state.intensity = state.intensity >= 5 ? 1 : state.intensity + 1;
  renderPersonas();
  requestReplies(false);
};
els.wechatSendBtn.onclick = sendCurrentWeChatInput;
els.kbSendBtn.onclick = sendCurrentWeChatInput;
els.wechatInput.addEventListener('keydown', (e) => {
  if (e.key === 'Enter') sendCurrentWeChatInput();
});
els.backspaceBtn.onclick = () => {
  els.wechatInput.value = els.wechatInput.value.slice(0, -1);
};
els.quickEmojiBar.querySelectorAll('button').forEach((btn) => {
  btn.onclick = () => {
    els.wechatInput.value += btn.dataset.emoji;
    els.wechatInput.focus();
  };
});

els.saveStyleBtn.onclick = saveActiveStyle;

els.toggleNewProfileBtn.onclick = () => {
  els.newProfileForm.classList.toggle('hidden');
};
els.cancelNewProfileBtn.onclick = () => {
  els.newProfileForm.classList.add('hidden');
};
els.createProfileConfirmBtn.onclick = async () => {
  const nickname = els.newNickname.value.trim();
  if (!nickname) return;
  const interests = els.newInterests.value.split(/[,，]/).map((s) => s.trim()).filter(Boolean);
  const res = await fetch(`${API_BASE}/api/v1/profiles`, {
    method: 'POST',
    headers: apiHeaders(),
    body: JSON.stringify({
      nickname,
      stage: els.newStage.value,
      interests,
      styleProfile: {
        preferredPersona: els.newPreferredPersona.value,
        preferredIntensity: 3,
        herVibe: els.newHerVibe.value.trim() || '自然松弛型 · 轻松互动',
        replyToneGuide: '自然有梗、结合她的兴趣聊出画面感',
        taboos: ['避免查户口', '忌油腻']
      }
    })
  });
  const data = await res.json();
  if (data.profile) {
    els.newNickname.value = '';
    els.newInterests.value = '';
    els.newHerVibe.value = '';
    els.newProfileForm.classList.add('hidden');
    replaceProfileInState(data.profile);
    selectProfile(data.profile.id, true);
    checkServerHealth();
    showIslandToast(`✨ 已新建「${data.profile.nickname}」专属档案`, 2200);
  }
};

els.clearHistoryBtn.onclick = async () => {
  const p = activeProfile();
  if (!p) return;
  const res = await fetch(`${API_BASE}/api/v1/profiles/${encodeURIComponent(p.id)}/messages`, {
    method: 'DELETE',
    headers: apiHeaders()
  });
  const data = await res.json();
  if (data.profile) {
    replaceProfileInState(data.profile);
    renderProfiles();
    renderChat();
    showIslandToast(`已清空「${p.nickname}」的聊天记录`, 2000);
  }
};

els.sendAsHerBtn.onclick = async () => {
  const p = activeProfile();
  const txt = els.customHerInput.value.trim();
  if (!txt || !p) return;
  els.customHerInput.value = '';

  const res = await fetch(`${API_BASE}/api/v1/profiles/${encodeURIComponent(p.id)}/messages`, {
    method: 'POST',
    headers: apiHeaders(),
    body: JSON.stringify({ message: { speaker: 'her', text: txt }, source: 'manual' })
  });
  const data = await res.json();
  if (data.profile) {
    replaceProfileInState(data.profile);
    renderProfiles();
    renderStyleEditor();
    renderChat();
  }
  await runBackTapCapture();
};

els.screenshotFileInput.addEventListener('change', (e) => {
  const file = e.target.files?.[0];
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    const dataUrl = String(reader.result || '');
    state.uploadedImageBase64 = dataUrl;
    els.uploadPreviewImg.src = dataUrl;
    els.uploadStatusText.textContent = `已加载截屏「${file.name}」，已发送至后端识图并归档`;
    els.uploadPreviewWrap.classList.remove('hidden');
    runBackTapCapture(dataUrl);
  };
  reader.readAsDataURL(file);
});

// Boot
checkServerHealth();
loadProfilesFromServer();
