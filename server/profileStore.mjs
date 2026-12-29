import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const DEFAULT_DATA_FILE = path.join(__dirname, 'data', 'charmkey_memory.json');

const TOPIC_KEYWORDS = [
  '猫', '狗', '咖啡', '手冲', '甜品', '奶茶', '火锅', '烧鸟', '清吧', '微醺',
  '电影', '看展', '画展', '胶片', '摄影', '滑雪', '脱口秀', '旅行', '海边',
  '音乐', '演唱会', '健身', '瑜伽', '加班', '穿搭', '美甲', '剪头'
];

export function createDefaultProfiles() {
  const now = new Date().toISOString();
  return [
    {
      id: 'crush-xiaolu',
      nickname: '小鹿',
      stage: 'flirting_warmup',
      personalityTags: ['慢热文艺', '嘴硬心软', '重细节'],
      interests: ['胶片摄影', '法式甜品', '微醺清吧', '猫'],
      notes: '上周聊过想去安福路那家法式甜品店，平时工作压力大，吃温柔偏爱这一套。',
      styleProfile: {
        preferredPersona: 'warm_empathy',
        preferredIntensity: 3,
        herVibe: '慢热文艺型 · 吃情绪共鸣、细节记忆和温柔偏爱，反感油腻套路',
        replyToneGuide: '语气温柔松弛、自然带一点宠溺和小幽默，多呼应她之前提过的生活细节',
        taboos: ['别讲大道理说教', '别用油腻土味情话', '别逼问行程'],
        memoryFacts: [
          '家里养了一只银渐层小猫',
          '上周提过想去法式甜品店',
          '最近连续加班容易深夜emo'
        ]
      },
      chatHistory: [
        { id: 'xl-1', speaker: 'her', text: '刚洗完澡准备躺平了，今天上班累死', timestamp: '23:12', source: 'screenshot', recordedAt: now },
        { id: 'xl-2', speaker: 'me', text: '辛苦打工人，今晚奖励自己点什么？', timestamp: '23:13', source: 'screenshot', recordedAt: now },
        { id: 'xl-3', speaker: 'her', text: '啥也没点，突然觉得一个人有点无聊，你睡了吗', timestamp: '23:14', source: 'screenshot', recordedAt: now }
      ],
      stats: {
        totalTurns: 3,
        herTurns: 2,
        myTurns: 1,
        lastTemperature: 87
      },
      updatedAt: now
    },
    {
      id: 'crush-susu',
      nickname: '苏苏',
      stage: 'playful_banter',
      personalityTags: ['外向爱笑', '毒舌傲娇', '爱接梗'],
      interests: ['脱口秀', '手冲咖啡', '滑雪'],
      notes: '节奏很快、特别喜欢势均力敌的互怼和机智拉扯，太正经反而没火花。',
      styleProfile: {
        preferredPersona: 'humorous_tease',
        preferredIntensity: 4,
        herVibe: '外向互怼型 · 吃幽默反杀、轻度调侃和势均力敌的推拉，怕无聊',
        replyToneGuide: '节奏轻快有梗，面对她的试探绝不自证清白，直接幽默反将一军',
        taboos: ['别太卑微讨好', '别回复太长像写作文', '别一本正经解释'],
        memoryFacts: [
          '周末喜欢去听脱口秀',
          '是个资深手冲咖啡控'
        ]
      },
      chatHistory: [
        { id: 'ss-1', speaker: 'me', text: '你今天发的那条朋友圈，害我差点在地铁里笑出声', timestamp: '20:41', source: 'screenshot', recordedAt: now },
        { id: 'ss-2', speaker: 'her', text: '哈哈真的假的，你这么会说话，是不是平时对每个女生都这样啊？', timestamp: '20:42', source: 'screenshot', recordedAt: now }
      ],
      stats: {
        totalTurns: 2,
        herTurns: 1,
        myTurns: 1,
        lastTemperature: 82
      },
      updatedAt: now
    },
    {
      id: 'crush-nana',
      nickname: '娜娜',
      stage: 'asking_out',
      personalityTags: ['审美在线', '略矜持', '爱拍照'],
      interests: ['看展', '黑胶酒吧', '私房菜'],
      notes: '对自己外形和品味很有自信，夸她要夸到氛围和细节，约见面要给足低压力台阶。',
      styleProfile: {
        preferredPersona: 'push_pull',
        preferredIntensity: 3,
        herVibe: '精致傲娇型 · 吃先抑后扬的高级夸法与低需求感高姿态邀约',
        replyToneGuide: '先抑后扬制造记忆点，邀约时保持从容松弛，绝不急切追问',
        taboos: ['别干巴巴只夸好看', '别追问什么时候有空', '别显得需求感过强'],
        memoryFacts: [
          '很喜欢逛美术馆和黑胶小酒馆',
          '对拍照构图和氛围感很在意'
        ]
      },
      chatHistory: [
        { id: 'nn-1', speaker: 'me', text: '这周六要不要去打卡上次你说的那家黑胶小酒馆？', timestamp: '19:20', source: 'screenshot', recordedAt: now },
        { id: 'nn-2', speaker: 'her', text: '这周末看情况吧，可能还有点事，不一定有空呢', timestamp: '19:26', source: 'screenshot', recordedAt: now }
      ],
      stats: {
        totalTurns: 2,
        herTurns: 1,
        myTurns: 1,
        lastTemperature: 66
      },
      updatedAt: now
    }
  ];
}

function normalizeTextForCompare(text = '') {
  return String(text).replace(/\s+/g, '').trim().toLowerCase();
}

/**
 * Aligns overlapping tail of existing chatHistory with prefix of incoming screenshot messages
 * so repeated Back-Tap screenshots append only brand-new turns without duplicating old bubbles.
 */
export function mergeChatMessages(existing = [], incoming = [], source = 'screenshot') {
  const cleanIncoming = (incoming || [])
    .map((m) => ({
      id: m.id || crypto.randomUUID(),
      speaker: m.speaker === 'me' ? 'me' : 'her',
      text: String(m.text || '').trim(),
      timestamp: m.timestamp || null,
      confidence: typeof m.confidence === 'number' ? m.confidence : 1.0,
      source: m.source || source,
      recordedAt: m.recordedAt || new Date().toISOString()
    }))
    .filter((m) => m.text.length > 0);

  if (cleanIncoming.length === 0) return existing;
  if (existing.length === 0) return cleanIncoming.slice(-200);

  const maxOverlap = Math.min(existing.length, cleanIncoming.length);
  let overlapLen = 0;

  for (let k = maxOverlap; k >= 1; k--) {
    let matches = true;
    for (let i = 0; i < k; i++) {
      const a = existing[existing.length - k + i];
      const b = cleanIncoming[i];
      if (a.speaker !== b.speaker || normalizeTextForCompare(a.text) !== normalizeTextForCompare(b.text)) {
        matches = false;
        break;
      }
    }
    if (matches) {
      overlapLen = k;
      break;
    }
  }

  let toAppend;
  if (overlapLen > 0) {
    toAppend = cleanIncoming.slice(overlapLen);
  } else {
    // Also guard against full subset already inside recent 15 turns
    const recentSignatures = new Set(
      existing.slice(-15).map((m) => `${m.speaker}|${normalizeTextForCompare(m.text)}`)
    );
    toAppend = cleanIncoming.filter(
      (m) => !recentSignatures.has(`${m.speaker}|${normalizeTextForCompare(m.text)}`)
    );
  }

  return [...existing, ...toAppend].slice(-200);
}

function extractAutoMemories(profile, messages) {
  const interests = new Set(profile.interests || []);
  const facts = new Set(profile.styleProfile?.memoryFacts || []);

  for (const m of messages || []) {
    if (m.speaker !== 'her') continue;
    const text = m.text || '';
    for (const kw of TOPIC_KEYWORDS) {
      if (text.includes(kw)) {
        interests.add(kw);
      }
    }
    if (text.includes('猫') && ![...facts].some((f) => f.includes('猫'))) {
      facts.add('聊天中提到过猫咪，可作为高频破冰话题');
    }
    if ((text.includes('加班') || text.includes('方案')) && ![...facts].some((f) => f.includes('加班'))) {
      facts.add('近期工作加班较多，适合多给松弛感和情绪安抚');
    }
    if (text.includes('剪头') || text.includes('新发型')) {
      facts.add('刚换了新发型，在意你的审美细节反馈');
    }
    if (text.includes('甜品') && ![...facts].some((f) => f.includes('甜品'))) {
      facts.add('对甜品有好感，可顺势种草甜品探店');
    }
    if (text.includes('咖啡') && ![...facts].some((f) => f.includes('咖啡'))) {
      facts.add('喜欢咖啡，适合用约咖啡作为低压力见面理由');
    }
  }

  profile.interests = [...interests].slice(0, 12);
  if (!profile.styleProfile) profile.styleProfile = {};
  profile.styleProfile.memoryFacts = [...facts].slice(0, 12);
}

function recomputeStats(profile, lastTemperature) {
  const history = profile.chatHistory || [];
  const herTurns = history.filter((m) => m.speaker === 'her').length;
  const myTurns = history.filter((m) => m.speaker === 'me').length;
  profile.stats = {
    totalTurns: history.length,
    herTurns,
    myTurns,
    lastTemperature: typeof lastTemperature === 'number'
      ? lastTemperature
      : (profile.stats?.lastTemperature ?? 72)
  };
}

export class ProfileStore {
  constructor(filePath = DEFAULT_DATA_FILE) {
    this.filePath = filePath;
    this.profiles = [];
    this.load();
  }

  load() {
    try {
      if (fs.existsSync(this.filePath)) {
        const raw = fs.readFileSync(this.filePath, 'utf8');
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed.profiles) && parsed.profiles.length > 0) {
          this.profiles = parsed.profiles;
          return;
        }
      }
    } catch (err) {
      console.warn('[ProfileStore] Failed to load existing data, seeding defaults:', err.message);
    }
    this.profiles = createDefaultProfiles();
    this.save();
  }

  save() {
    const dir = path.dirname(this.filePath);
    fs.mkdirSync(dir, { recursive: true });
    const tmp = `${this.filePath}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify({ version: 2, updatedAt: new Date().toISOString(), profiles: this.profiles }, null, 2), 'utf8');
    fs.renameSync(tmp, this.filePath);
  }

  listProfiles() {
    return this.profiles.map((p) => ({
      ...p,
      recentMessages: (p.chatHistory || []).slice(-12)
    }));
  }

  getById(id) {
    return this.profiles.find((p) => p.id === id) || null;
  }

  findByNickname(nickname) {
    const clean = String(nickname || '').trim();
    if (!clean) return null;
    return (
      this.profiles.find((p) => p.nickname === clean) ||
      this.profiles.find((p) => clean.includes(p.nickname) || p.nickname.includes(clean)) ||
      null
    );
  }

  resolveOrCreate({ crushId, nickname, incomingProfile = {} }) {
    let existing = (crushId && this.getById(crushId)) || (nickname && this.findByNickname(nickname));
    if (existing) {
      return existing;
    }

    const now = new Date().toISOString();
    const created = {
      id: crushId || `crush-${crypto.randomUUID().slice(0, 8)}`,
      nickname: nickname || incomingProfile.nickname || '新认识的她',
      stage: incomingProfile.stage || 'just_met',
      personalityTags: Array.isArray(incomingProfile.personalityTags) ? incomingProfile.personalityTags : ['待探索'],
      interests: Array.isArray(incomingProfile.interests) ? incomingProfile.interests : [],
      notes: incomingProfile.notes || '',
      styleProfile: {
        preferredPersona: incomingProfile.styleProfile?.preferredPersona || 'humorous_tease',
        preferredIntensity: incomingProfile.styleProfile?.preferredIntensity || 3,
        herVibe: incomingProfile.styleProfile?.herVibe || '自然松弛型 · 边聊边摸清她的节奏与笑点',
        replyToneGuide: incomingProfile.styleProfile?.replyToneGuide || '轻松幽默、保持好奇心，不过度讨好',
        taboos: Array.isArray(incomingProfile.styleProfile?.taboos) ? incomingProfile.styleProfile.taboos : ['避免查户口', '忌油腻'],
        memoryFacts: Array.isArray(incomingProfile.styleProfile?.memoryFacts) ? incomingProfile.styleProfile.memoryFacts : []
      },
      chatHistory: [],
      stats: { totalTurns: 0, herTurns: 0, myTurns: 0, lastTemperature: 70 },
      updatedAt: now
    };
    this.profiles.unshift(created);
    this.save();
    return created;
  }

  upsertProfile(input) {
    const now = new Date().toISOString();
    let existing = (input.id && this.getById(input.id)) || (input.nickname && this.findByNickname(input.nickname));

    if (existing) {
      if (input.nickname) existing.nickname = String(input.nickname).trim();
      if (input.stage) existing.stage = input.stage;
      if (Array.isArray(input.personalityTags)) existing.personalityTags = input.personalityTags;
      if (Array.isArray(input.interests)) existing.interests = input.interests;
      if (typeof input.notes === 'string') existing.notes = input.notes;
      if (input.styleProfile && typeof input.styleProfile === 'object') {
        existing.styleProfile = {
          ...(existing.styleProfile || {}),
          ...input.styleProfile
        };
      }
      if (Array.isArray(input.chatHistory)) {
        existing.chatHistory = mergeChatMessages(existing.chatHistory, input.chatHistory, 'sync');
        extractAutoMemories(existing, input.chatHistory);
      }
      recomputeStats(existing);
      existing.updatedAt = now;
      this.save();
      return { ...existing, recentMessages: existing.chatHistory.slice(-12) };
    }

    const created = {
      id: input.id || `crush-${crypto.randomUUID().slice(0, 8)}`,
      nickname: String(input.nickname || '新认识的她').trim(),
      stage: input.stage || 'just_met',
      personalityTags: Array.isArray(input.personalityTags) ? input.personalityTags : [],
      interests: Array.isArray(input.interests) ? input.interests : [],
      notes: input.notes || '',
      styleProfile: {
        preferredPersona: input.styleProfile?.preferredPersona || 'humorous_tease',
        preferredIntensity: Number(input.styleProfile?.preferredIntensity) || 3,
        herVibe: input.styleProfile?.herVibe || '轻松自然型',
        replyToneGuide: input.styleProfile?.replyToneGuide || '幽默自然、提供情绪价值',
        taboos: Array.isArray(input.styleProfile?.taboos) ? input.styleProfile.taboos : ['避免查户口'],
        memoryFacts: Array.isArray(input.styleProfile?.memoryFacts) ? input.styleProfile.memoryFacts : []
      },
      chatHistory: mergeChatMessages([], input.chatHistory || input.recentMessages || [], 'init'),
      stats: { totalTurns: 0, herTurns: 0, myTurns: 0, lastTemperature: 72 },
      updatedAt: now
    };
    extractAutoMemories(created, created.chatHistory);
    recomputeStats(created);
    this.profiles.unshift(created);
    this.save();
    return { ...created, recentMessages: created.chatHistory.slice(-12) };
  }

  recordMessages(profileId, incomingMessages, { source = 'chat', temperatureScore } = {}) {
    const profile = this.getById(profileId);
    if (!profile) return null;
    profile.chatHistory = mergeChatMessages(profile.chatHistory || [], incomingMessages, source);
    extractAutoMemories(profile, incomingMessages);
    recomputeStats(profile, temperatureScore);
    profile.updatedAt = new Date().toISOString();
    this.save();
    return { ...profile, recentMessages: profile.chatHistory.slice(-12) };
  }

  clearMessages(profileId) {
    const profile = this.getById(profileId);
    if (!profile) return null;
    profile.chatHistory = [];
    recomputeStats(profile, 70);
    profile.updatedAt = new Date().toISOString();
    this.save();
    return { ...profile, recentMessages: [] };
  }

  deleteProfile(profileId) {
    const before = this.profiles.length;
    this.profiles = this.profiles.filter((p) => p.id !== profileId);
    if (this.profiles.length !== before) {
      this.save();
      return true;
    }
    return false;
  }
}
