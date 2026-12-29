import crypto from 'node:crypto';

export const PERSONAS = [
  { id: 'humorous_tease', title: '幽默拉扯', shortTitle: '幽默', desc: '机智轻松、化解尴尬，制造上头的情绪起伏' },
  { id: 'warm_empathy', title: '温柔共情', shortTitle: '温柔', desc: '接住情绪、真诚走心，拉满安全感与偏爱感' },
  { id: 'push_pull', title: '欲擒故纵', shortTitle: '推拉', desc: '高价值松弛感、先抑后扬，让对方产生好奇与投入' },
  { id: 'sweet_flirt', title: '嘴甜反撩', shortTitle: '反撩', desc: '自然释放暧昧信号，甜而不腻、心跳加速' },
  { id: 'smooth_invite', title: '顺势邀约', shortTitle: '邀约', desc: '低压力模糊邀约或二选一，丝滑推进线下见面' },
  { id: 'ice_breaker', title: '高分破冰', shortTitle: '破冰', desc: '告别查户口，一句话勾起她的分享欲' }
];

const STAGE_HINTS = {
  just_met: '初识破冰阶段：松弛自然、展示好奇心与幽默感，严禁过度油腻或查户口',
  playful_banter: '轻松拉扯阶段：适度调侃与推拉，让聊天有来有回、产生期待感',
  flirting_warmup: '暧昧升温阶段：大胆释放专属偏爱与暧昧张力，保持留白与高级感',
  asking_out: '顺势邀约阶段：给出具体画面感和二选一低压力邀约，不显急切',
  comforting: '哄人化解阶段：先无条件接住情绪站她这边，再幽默降温或给具体补偿'
};

function safeExtractJSON(rawText) {
  if (!rawText) return null;
  const trimmed = rawText.trim();
  try {
    return JSON.parse(trimmed);
  } catch {
    const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
    if (fenced) {
      try {
        return JSON.parse(fenced[1].trim());
      } catch {
        // continue
      }
    }
    const start = trimmed.indexOf('{');
    const end = trimmed.lastIndexOf('}');
    if (start !== -1 && end > start) {
      try {
        return JSON.parse(trimmed.slice(start, end + 1));
      } catch {
        return null;
      }
    }
    return null;
  }
}

export async function parseScreenshotWithVisionLLM({ imageBase64, ocrMessages, detectedContactName }, llmConfig) {
  if (!llmConfig.apiKey || !imageBase64) {
    return {
      detectedContactName: detectedContactName || null,
      messages: Array.isArray(ocrMessages) ? ocrMessages : [],
      sourceAppHint: imageBase64 ? 'ScreenshotVisionDemo' : 'OnDeviceOCR',
      usedVisionLLM: false
    };
  }

  const imageUrl = imageBase64.startsWith('data:')
    ? imageBase64
    : `data:image/jpeg;base64,${imageBase64}`;

  const systemPrompt = `你是专业的中文手机聊天截屏解析器（支持微信、探探、Soul、小红书、iMessage）。
请精准识别截屏中的聊天记录，严格输出 JSON，不要包含任何多余说明：
{
  "detectedContactName": "顶部导航栏显示的对方昵称或备注，若看不清则为 null",
  "sourceAppHint": "WeChat | Tantan | Soul | iMessage | Other",
  "messages": [
    { "speaker": "her" | "me", "text": "完整气泡文字，若是表情包或图片用 [表情包: 描述] 表示", "timestamp": "可选时间字符串或 null" }
  ]
}
判定规则：左侧白/灰气泡是 "her"（女生），右侧绿/蓝气泡是 "me"（我）。按从上到下时间顺序排列，忽略顶部状态栏和底部输入框。`;

  const response = await fetch(`${llmConfig.baseUrl}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${llmConfig.apiKey}`
    },
    body: JSON.stringify({
      model: llmConfig.visionModel,
      temperature: 0.1,
      response_format: { type: 'json_object' },
      messages: [
        { role: 'system', content: systemPrompt },
        {
          role: 'user',
          content: [
            { type: 'text', text: '请解析这张聊天截屏中的完整对话记录：' },
            { type: 'image_url', image_url: { url: imageUrl } }
          ]
        }
      ]
    })
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Vision LLM upstream error (${response.status}): ${errText.slice(0, 200)}`);
  }

  const data = await response.json();
  const content = data?.choices?.[0]?.message?.content;
  const parsed = safeExtractJSON(content);
  if (!parsed || !Array.isArray(parsed.messages)) {
    throw new Error('Vision LLM returned non-JSON structure');
  }

  return {
    detectedContactName: parsed.detectedContactName || detectedContactName || null,
    sourceAppHint: parsed.sourceAppHint || 'WeChat',
    messages: parsed.messages.map((m) => ({
      id: crypto.randomUUID(),
      speaker: m.speaker === 'me' ? 'me' : 'her',
      text: String(m.text || '').trim(),
      timestamp: m.timestamp || null,
      confidence: 0.98
    })).filter((m) => m.text.length > 0),
    usedVisionLLM: true
  };
}

export async function generateHighEQRepliesWithLLM({ messages, crushProfile, persona, intensity }, llmConfig) {
  if (!llmConfig.apiKey) {
    return generateWithLocalHighEQEngine({ messages, crushProfile, persona, intensity });
  }

  const nickname = crushProfile?.nickname || '她';
  const stageKey = crushProfile?.stage || 'playful_banter';
  const stageDesc = STAGE_HINTS[stageKey] || STAGE_HINTS.playful_banter;
  const style = crushProfile?.styleProfile || {};
  const effectivePersonaId = persona || style.preferredPersona || 'humorous_tease';
  const targetPersona = PERSONAS.find((p) => p.id === effectivePersonaId) || PERSONAS[0];
  const level = Math.max(1, Math.min(5, Number(intensity || style.preferredIntensity) || 3));

  const fullHistory = (messages || []).slice(-30);
  const transcript = fullHistory
    .map((m) => `${m.speaker === 'me' ? '我' : nickname}：${m.text}`)
    .join('\n');

  const systemPrompt = `你是顶级中文高情商恋爱聊天军师，核心能力是「千人千面」——严格根据这位女生的专属风格档案和你们的历史聊天记忆，量身定制绝对不像群发模板的高情商回复。

硬性要求：
1. 必须贴合她的【专属风格画风】与【回复语气准则】，严守她的【雷区清单】。
2. 尽可能自然融入你们过往聊过的【长期记忆点】或她的【兴趣爱好】（但要自然不生硬），让她感觉「你真的记得我说过的话」。
3. 绝对拒绝油腻土味情话、拒绝卑微跪舔自证、拒绝查户口连环发问、拒绝说教。
4. 口语自然像真实高魅力男生发微信，每条回复控制在 12~42 个汉字之间，有呼吸感与画面感。
5. 4 条回复中，第 1 条必须严格契合指定风格「${targetPersona.title}」，其余 3 条提供互补风格。
6. 暧昧推拉强度为 Lv.${level}/5（1=克制绅士，3=轻松推拉，5=高张力暧昧反撩）。

严格返回 JSON：
{
  "insight": {
    "herMood": "4~12字精准概括她此刻情绪",
    "intentSummary": "35~70字拆解她的潜台词，并指出结合她个人风格的最佳打法",
    "temperatureScore": 0到100整数,
    "doAdvice": "一句结合她个人风格的建议",
    "dontAdvice": "一句针对她雷区的避坑提示"
  },
  "suggestions": [
    {
      "text": "可直接发送的回复内容",
      "persona": "humorous_tease | warm_empathy | push_pull | sweet_flirt | smooth_invite | ice_breaker",
      "styleTag": "4~6字风格徽章",
      "rationale": "18~38字解释为什么这句话特别戳中「她」这种风格的女生",
      "charmScore": 86到99整数,
      "intensity": 1到5整数
    }
  ]
}`;

  const userPrompt = `【专属女生档案 · 千人千面】
昵称：${nickname}
关系阶段：${stageDesc}
性格标签：${(crushProfile?.personalityTags || []).join('、') || '未知'}
兴趣爱好：${(crushProfile?.interests || []).join('、') || '未知'}
她的聊天画风：${style.herVibe || '自然松弛'}
针对她的回复准则：${style.replyToneGuide || '自然幽默有情绪价值'}
她的绝对雷区：${(style.taboos || []).join('；') || '油腻、说教、查户口'}
历史长期记忆点：${(style.memoryFacts || []).join('；') || '暂无'}
补充备注：${crushProfile?.notes || '无'}

【完整历史聊天上下文（最近 ${fullHistory.length} 条）】
${transcript || `${nickname}：在干嘛呢`}

请为「${nickname}」量身生成潜台词洞察与 4 条回复建议（首选风格：${targetPersona.title}，拉扯强度：Lv.${level}）。`;

  const response = await fetch(`${llmConfig.baseUrl}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${llmConfig.apiKey}`
    },
    body: JSON.stringify({
      model: llmConfig.chatModel,
      temperature: 0.85,
      response_format: { type: 'json_object' },
      messages: [
        { role: 'system', content: systemPrompt },
        { role: 'user', content: userPrompt }
      ]
    })
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Chat LLM upstream error (${response.status}): ${errText.slice(0, 200)}`);
  }

  const data = await response.json();
  const parsed = safeExtractJSON(data?.choices?.[0]?.message?.content);
  if (!parsed || !parsed.insight || !Array.isArray(parsed.suggestions)) {
    throw new Error('Chat LLM returned malformed JSON');
  }

  return {
    insight: {
      herMood: String(parsed.insight.herMood || '互动开放'),
      intentSummary: String(parsed.insight.intentSummary || ''),
      temperatureScore: Math.max(0, Math.min(100, Number(parsed.insight.temperatureScore) || 75)),
      doAdvice: String(parsed.insight.doAdvice || '保持轻松自然'),
      dontAdvice: String(parsed.insight.dontAdvice || '避免查户口')
    },
    suggestions: parsed.suggestions.slice(0, 4).map((s) => ({
      id: crypto.randomUUID(),
      text: String(s.text || '').trim(),
      persona: PERSONAS.some((p) => p.id === s.persona) ? s.persona : targetPersona.id,
      styleTag: String(s.styleTag || targetPersona.title),
      rationale: String(s.rationale || '结合她的专属风格自然拉近距离'),
      charmScore: Math.max(80, Math.min(99, Number(s.charmScore) || 92)),
      intensity: Math.max(1, Math.min(5, Number(s.intensity) || level))
    })),
    usedMockMode: false
  };
}

function detectScenario(lastHerText = '') {
  const t = lastHerText.toLowerCase();
  if (/每个女生|很会|海王|套路|嘴这么甜|中央空调/.test(t)) return 'waste_test';
  if (/睡了吗|睡不着|无聊|失眠|干嘛呢|在吗/.test(t)) return 'late_night';
  if (/自拍|好看吗|照片|剪头|新发型|新衣服|妆|穿搭/.test(t)) return 'selfie';
  if (/累|加班|烦|委屈|不想上班|好难|压力|方案/.test(t)) return 'tired';
  if (/看情况|再说|不一定|改天|考虑|有点忙/.test(t)) return 'hesitation';
  if (/吃什么|饿|奶茶|咖啡|甜品|火锅|喝酒|清吧|小酒馆/.test(t)) return 'food_drink';
  if (/刚加|你好|认识一下|hello|hi|哈喽/.test(t)) return 'ice_break';
  return 'general';
}

function detectStyleArchetype(crushProfile = {}) {
  const blob = [
    crushProfile.styleProfile?.herVibe || '',
    crushProfile.styleProfile?.replyToneGuide || '',
    ...(crushProfile.personalityTags || [])
  ].join(' ');
  if (/互怼|毒舌|脱口秀|开玩笑|外向/.test(blob)) return 'banter';
  if (/慢热|文艺|细腻|温柔|细节/.test(blob)) return 'gentle';
  if (/傲娇|精致|审美|矜持|颜控/.test(blob)) return 'high_value';
  return 'balanced';
}

export function generateWithLocalHighEQEngine({ messages = [], crushProfile = {}, persona, intensity }) {
  const nickname = crushProfile?.nickname || '她';
  const style = crushProfile?.styleProfile || {};
  const effectivePersona = persona || style.preferredPersona || 'humorous_tease';
  const interest = (crushProfile?.interests && crushProfile.interests[0]) || '探店';
  const secondInterest = (crushProfile?.interests && crushProfile.interests[1]) || interest;
  const memoryHook = (style.memoryFacts && style.memoryFacts[0]) || '';
  const tabooTip = (style.taboos && style.taboos[0]) || '避免查户口式提问';
  const archetype = detectStyleArchetype(crushProfile);
  const level = Math.max(1, Math.min(5, Number(intensity || style.preferredIntensity) || 3));
  const lastHer = [...messages].reverse().find((m) => m.speaker === 'her')?.text || messages[messages.length - 1]?.text || '';
  const scenario = detectScenario(lastHer);
  const historyCount = messages.length;

  const archetypeLabel = {
    gentle: '慢热文艺·细节共鸣打法',
    banter: '势均力敌·幽默互怼打法',
    high_value: '精致傲娇·先抑后扬打法',
    balanced: '松弛拉扯·自然升温打法'
  }[archetype];

  const memoryTag = memoryHook ? `（已关联记忆：${memoryHook}）` : '';
  const spiceTail = level >= 4 ? ' 😏' : '';

  // Personalized flavor tweaks per archetype
  const memoryInvitePhrase = memoryHook.includes('甜品')
    ? '那家你念叨过的法式甜品店'
    : memoryHook.includes('脱口秀')
      ? '那场你爱的脱口秀'
      : memoryHook.includes('黑胶') || memoryHook.includes('美术馆')
        ? '你喜欢的黑胶酒馆或新展'
        : `你喜欢的${interest}`;

  const bank = {
    waste_test: {
      insight: {
        herMood: `嘴硬试探 · ${archetypeLabel}`,
        intentSummary: `结合你们已记录的 ${historyCount} 条对话，${nickname}已经被你逗开心了，正用「废物测试」试探底气。对她这种风格绝不自证清白！${memoryTag}`,
        temperatureScore: 83,
        doAdvice: style.replyToneGuide || '用幽默顺势接球，再释放一点唯独对她的偏爱',
        dontAdvice: `${tabooTip}；千万别认真解释「我只对你这样」`
      },
      suggestions: [
        {
          persona: 'humorous_tease',
          styleTag: archetype === 'banter' ? '互怼反杀' : '幽默破测试',
          text: archetype === 'banter'
            ? `那肯定不是啊，别人哪有你这么能接梗，跟你聊天我CPU都得开超频模式${spiceTail}`
            : `本来想一视同仁的，结果你这边表现太超标了，逼得我只能悄悄开小灶${spiceTail}`,
          rationale: `精准贴合${nickname}的「${archetypeLabel}」，不辩解反而顺手夸她独一无二。`,
          charmScore: 96,
          intensity: level
        },
        {
          persona: 'push_pull',
          styleTag: '高价值推拉',
          text: '看人下菜碟嘛，平时我可是省电高冷模式，只有遇到有趣的人才会自动解锁话痨',
          rationale: '展示自己有门槛不随便，把原因归功于她很有趣，高级感拉满。',
          charmScore: 94,
          intensity: level
        },
        {
          persona: 'warm_empathy',
          styleTag: '真诚偏爱',
          text: `真没有，主要是跟${nickname}聊天特别松弛，完全不用端着想下一句该接啥`,
          rationale: '对慢热型或戒备期女生最管用，用真实舒适感直接瓦解防线。',
          charmScore: 92,
          intensity: Math.max(1, level - 1)
        },
        {
          persona: 'smooth_invite',
          styleTag: '记忆点邀约',
          text: `耳听为虚，这周末去打卡${memoryInvitePhrase}，你亲自线下考察一下我平时多闷骚？`,
          rationale: `顺手带出她档案里的「${memoryInvitePhrase}」，顺滑转入线下约见。`,
          charmScore: 93,
          intensity: Math.min(5, level + 1)
        }
      ]
    },
    late_night: {
      insight: {
        herMood: `深夜卸防 · ${archetypeLabel}`,
        intentSummary: `基于与${nickname}累计 ${historyCount} 条记录，她深夜主动找你喊无聊，是对你信任度极高的信号，适合顺着她的画风拉近距离。${memoryTag}`,
        temperatureScore: 88,
        doAdvice: style.replyToneGuide || '营造深夜专属陪伴感，可自然抛出语音或小期待',
        dontAdvice: `${tabooTip}；别回「还没呢，咋了」把深夜氛围浇凉`
      },
      suggestions: [
        {
          persona: 'warm_empathy',
          styleTag: archetype === 'gentle' ? '专属温柔' : '情绪兜底',
          text: memoryHook.includes('猫')
            ? `刚准备闭眼，结果收到某人的深夜信号～家里小猫都睡了吧，今晚我当你的免费树洞`
            : `刚好我也还没睡，给你五分钟吐槽今天最烦的事，今晚免费当${nickname}的专属树洞`,
          rationale: memoryHook.includes('猫')
            ? '自然cue到她养猫的历史记忆，既温柔又让她惊呼「你居然记得」！'
            : '有陪伴感又有边界感，精准命中慢热文艺型女生想要的安全感。',
          charmScore: 96,
          intensity: Math.max(2, level - 1)
        },
        {
          persona: 'sweet_flirt',
          styleTag: '深夜暧昧',
          text: `本来都要睡着了，一看见你发消息，瞬间清醒得像喝了双份${secondInterest.includes('咖啡') ? '冰美式' : '浓缩'}${spiceTail}`,
          rationale: '点出她对你的特殊影响力，不油腻但深夜心跳氛围瞬间拉满。',
          charmScore: 95,
          intensity: Math.min(5, level + 1)
        },
        {
          persona: 'humorous_tease',
          styleTag: '二选一升级',
          text: '抓到一只深夜emo小猫，需要文字讲段子解闷，还是直接上语音哄睡VIP服务？',
          rationale: '俏皮定位+轻松二选一，把文字聊天顺理成章升级成连麦。',
          charmScore: 94,
          intensity: level
        },
        {
          persona: 'smooth_invite',
          styleTag: '埋周末期待',
          text: `无聊就对了，说明欠一顿好心情——周末带你去${memoryInvitePhrase}回回血？`,
          rationale: `直接结合她提过的「${memoryInvitePhrase}」，用小期待治愈深夜无聊。`,
          charmScore: 93,
          intensity: level
        }
      ]
    },
    selfie: {
      insight: {
        herMood: `期待认可 · ${archetypeLabel}`,
        intentSummary: `${nickname}主动向你展示高光时刻，结合她的个人风格，用「细节观察+反差夸法」比干巴巴说「好看」记忆点强十倍。${memoryTag}`,
        temperatureScore: 86,
        doAdvice: style.replyToneGuide || '夸眼神、氛围感或用先抑后扬制造反转惊喜',
        dontAdvice: `${tabooTip}；绝不只回两个字「好看」`
      },
      suggestions: [
        {
          persona: 'push_pull',
          styleTag: '先抑后扬',
          text: '客观讲有个小缺点——这张氛围感拉得太犯规了，发朋友圈怕是要开始收门票',
          rationale: `非常适合「${archetypeLabel}」，开头一秒悬念再反转盛赞，情绪价值爆棚。`,
          charmScore: 96,
          intensity: level
        },
        {
          persona: 'humorous_tease',
          styleTag: '反差花式夸',
          text: '完了，本来觉得自己审美眼光还挺挑的，看到这张直接当场宣布投降',
          rationale: '幽默自嘲抬高她的颜值分量，让她笑着反复回味。',
          charmScore: 95,
          intensity: level
        },
        {
          persona: 'warm_empathy',
          styleTag: '细节偏爱',
          text: '今天眼神特别亮，整个人的光线和状态都很松弛，看着就让人心情跟着变好',
          rationale: '夸到具体神态与松弛氛围，显得你真正用心在欣赏她。',
          charmScore: 93,
          intensity: Math.max(1, level - 1)
        },
        {
          persona: 'sweet_flirt',
          styleTag: '种草线下',
          text: `这要是周末坐在${memoryInvitePhrase}对面，我估计光顾着看你，连点单都忘了${spiceTail}`,
          rationale: '把夸奖与她喜欢的线下约会场景绑定，自然升温。',
          charmScore: 94,
          intensity: Math.min(5, level + 1)
        }
      ]
    },
    tired: {
      insight: {
        herMood: `能量见底 · ${archetypeLabel}`,
        intentSummary: `根据历史记录，${nickname}此刻需要的是无条件偏爱与情绪兜底，不是听分析建议。顺着她的喜好给一个轻松小盼头最有效。${memoryTag}`,
        temperatureScore: 78,
        doAdvice: style.replyToneGuide || '先站她这边撑腰，再用她喜欢的美食/放松小约定帮她充电',
        dontAdvice: `${tabooTip}；严禁说「早点睡」「工作都这样」`
      },
      suggestions: [
        {
          persona: 'warm_empathy',
          styleTag: '温柔充电',
          text: `听起来今天电量掉到 1% 了，准许${nickname}现在原地摆烂，今晚我负责逗你笑`,
          rationale: '无条件给情绪许可+主动陪伴，不索取回复，治愈感满分。',
          charmScore: 95,
          intensity: Math.max(1, level - 1)
        },
        {
          persona: 'smooth_invite',
          styleTag: '记忆点回血',
          text: `辛苦啦小战士，作为补偿，周末我带你去${memoryInvitePhrase}好好回回血`,
          rationale: `精准调用她的兴趣记忆「${memoryInvitePhrase}」，把安慰自然转为约会预期。`,
          charmScore: 96,
          intensity: level
        },
        {
          persona: 'humorous_tease',
          styleTag: '替她出气',
          text: '谁把你折腾这么累的报名字，我立刻用意念给他电脑断网三小时替你出气',
          rationale: '用轻松荒诞的小玩笑瞬间冲散加班的烦躁感。',
          charmScore: 92,
          intensity: level
        },
        {
          persona: 'sweet_flirt',
          styleTag: '宠溺嘴甜',
          text: `今天这班谁爱上谁上，反正我们${nickname}已经超额完成可爱指标了${spiceTail}`,
          rationale: '先替她撑腰再顺嘴夸可爱，让疲惫秒变嘴角上扬。',
          charmScore: 94,
          intensity: Math.min(5, level + 1)
        }
      ]
    },
    hesitation: {
      insight: {
        herMood: `轻微矜持 · ${archetypeLabel}`,
        intentSummary: `${nickname}说「看情况/不一定」通常是降低压力测试你的风度。对她这种风格越从容后退半步，她反而越容易主动靠近。${memoryTag}`,
        temperatureScore: 67,
        doAdvice: style.replyToneGuide || '秒撤压迫感展现高姿态，顺带保留一个轻松钩子',
        dontAdvice: `${tabooTip}；绝不追问「那你什么时候有空」`
      },
      suggestions: [
        {
          persona: 'push_pull',
          styleTag: '高姿态退半步',
          text: `哈哈别有压力，你先忙自己的，${memoryInvitePhrase}的VIP位我先替你留着`,
          rationale: '大气收手撤掉压迫感+保留稀缺感，往往触发她主动敲定时间。',
          charmScore: 96,
          intensity: Math.max(2, level - 1)
        },
        {
          persona: 'humorous_tease',
          styleTag: '松弛留盲盒',
          text: '行，那我单方面把周六下午标成「盲盒档期」，你哪天心情好随时空降',
          rationale: '幽默大方不卑不亢，把决定权优雅交给她，舒适度拉满。',
          charmScore: 94,
          intensity: level
        },
        {
          persona: 'warm_empathy',
          styleTag: '细节体贴',
          text: `没事呀，本来也只是想起你喜欢${interest}随口一提，等你彻底闲下来咱们再碰头`,
          rationale: '不经意展现你记得她的喜好且毫无紧迫感，好感度悄悄涨。',
          charmScore: 92,
          intensity: Math.max(1, level - 1)
        },
        {
          persona: 'ice_breaker',
          styleTag: '轻盈换话题',
          text: '懂了大忙人～话说你最近是在忙大项目，还是偷偷计划什么好玩的事呢？',
          rationale: '丝毫不纠结邀约，轻松切回日常互动维持热度。',
          charmScore: 90,
          intensity: 2
        }
      ]
    },
    food_drink: {
      insight: {
        herMood: `生活分享 · ${archetypeLabel}`,
        intentSummary: `聊到吃喝微醺是绝佳的线下桥梁！结合${nickname}的兴趣档案，用画面感把「一起去打卡」种进她心里。${memoryTag}`,
        temperatureScore: 81,
        doAdvice: style.replyToneGuide || '用共同体口吻+小分工自然邀约',
        dontAdvice: `${tabooTip}；别只回「多吃点」浪费窗口`
      },
      suggestions: [
        {
          persona: 'smooth_invite',
          styleTag: '顺势约打卡',
          text: `你这一提我都馋了，正好想起${memoryInvitePhrase}，找天带你去验验货？`,
          rationale: '借她的话头顺理成章发出低压力打卡邀约。',
          charmScore: 95,
          intensity: level
        },
        {
          persona: 'push_pull',
          styleTag: '分工式拉扯',
          text: '可以带你去吃，但说好了——你负责挑最好拍的角落，我负责把你拍成氛围大片',
          rationale: '切中女生爱拍照小心思，用分工感拉近两人距离。',
          charmScore: 94,
          intensity: level
        },
        {
          persona: 'humorous_tease',
          styleTag: '默契调侃',
          text: '完蛋，看来咱俩在「互相种草美食」这件事上已经达成高度默契了',
          rationale: '轻松建立「咱俩很有默契」的亲密框架。',
          charmScore: 92,
          intensity: level
        },
        {
          persona: 'sweet_flirt',
          styleTag: '偏爱投喂',
          text: `记小本本上了，下次见面必须安排到位，绝不让${nickname}饿着回家`,
          rationale: '贴心细节感+轻度期待，让女生觉得被放在心上。',
          charmScore: 93,
          intensity: Math.min(5, level + 1)
        }
      ]
    },
    ice_break: {
      insight: {
        herMood: `初识破冰 · ${archetypeLabel}`,
        intentSummary: `刚认识${nickname}前几句决定第一印象，结合她的兴趣与画风用轻松有趣的开场脱颖而出。${memoryTag}`,
        temperatureScore: 71,
        doAdvice: style.replyToneGuide || '用轻松观察或小猜测开场，激发她的好奇心',
        dontAdvice: `${tabooTip}；别发「你好很高兴认识你」`
      },
      suggestions: [
        {
          persona: 'ice_breaker',
          styleTag: '高分破冰',
          text: '终于加上了！先做个小调研：你是平时比较慢热，还是熟了之后其实特别能聊的类型？',
          rationale: '低门槛二选一，轻松破冰并试探她的聊天节奏。',
          charmScore: 94,
          intensity: 2
        },
        {
          persona: 'push_pull',
          styleTag: '冷读钩子',
          text: '第一眼觉得你挺高冷的，但我直觉猜你私底下其实很爱开玩笑，我猜对了吗？',
          rationale: '冷读小猜测几乎 100% 能引发女生好奇反问。',
          charmScore: 96,
          intensity: level
        },
        {
          persona: 'humorous_tease',
          styleTag: '幽默开场',
          text: `hello～刚看你资料感觉品味很在线，我现在紧张得像在参加${interest}面试`,
          rationale: '结合她的兴趣轻夸+自嘲，瞬间消除陌生距离。',
          charmScore: 95,
          intensity: level
        },
        {
          persona: 'warm_empathy',
          styleTag: '自然大方',
          text: '哈喽呀，刚忙完就来打招呼了，今天过得还顺利不？',
          rationale: '礼貌松弛不紧绷，适合文静慢热型女生。',
          charmScore: 89,
          intensity: 1
        }
      ]
    },
    general: {
      insight: {
        herMood: `互动升温 · ${archetypeLabel}`,
        intentSummary: `已同步${nickname}累计 ${historyCount} 条历史上下文，当前节奏舒适，正适合结合她的风格做轻度推拉或话题延展。${memoryTag}`,
        temperatureScore: 76,
        doAdvice: style.replyToneGuide || '用画面感陈述句+轻度调侃代替机械提问',
        dontAdvice: tabooTip
      },
      suggestions: [
        {
          persona: 'humorous_tease',
          styleTag: archetype === 'banter' ? '接梗拉扯' : '幽默升温',
          text: `你每次接话都挺出人意料的，我发现跟${nickname}聊天比刷短视频还容易上头`,
          rationale: '生活化比喻表达欣赏，轻松自然不油腻。',
          charmScore: 94,
          intensity: level
        },
        {
          persona: 'push_pull',
          styleTag: '欲擒故纵',
          text: `先提醒你啊，再这么会聊天，我可就不保证只把你当普通朋友了${spiceTail}`,
          rationale: '半玩笑试探推进关系边界，进可攻退可守。',
          charmScore: 95,
          intensity: Math.min(5, level + 1)
        },
        {
          persona: 'warm_empathy',
          styleTag: '细节共鸣',
          text: '听你这么一说我倒挺好奇的，快展开讲讲，我小板凳都搬好了',
          rationale: '给足倾听诚意和轻松画面感，勾起她的分享欲。',
          charmScore: 91,
          intensity: Math.max(1, level - 1)
        },
        {
          persona: 'smooth_invite',
          styleTag: '记忆点种草',
          text: `别光在手机里聊得这么开心了，感觉咱们线下约着去${memoryInvitePhrase}能笑一下午`,
          rationale: `自然融入她档案中的「${memoryInvitePhrase}」，顺滑种草线下见面。`,
          charmScore: 93,
          intensity: level
        }
      ]
    }
  };

  const chosen = bank[scenario] || bank.general;
  const sorted = [...chosen.suggestions]
    .map((s) => ({ ...s, id: crypto.randomUUID() }))
    .sort((a, b) => {
      if (a.persona === effectivePersona && b.persona !== effectivePersona) return -1;
      if (b.persona === effectivePersona && a.persona !== effectivePersona) return 1;
      return b.charmScore - a.charmScore;
    });

  return {
    insight: chosen.insight,
    suggestions: sorted,
    usedMockMode: true,
    appliedStyleSummary: `${nickname} · ${archetypeLabel}${memoryHook ? ` · 记忆:${memoryHook}` : ''}`
  };
}

export function simulateHerReply(userMessage = '', crushProfile = {}) {
  const nickname = crushProfile?.nickname || '小鹿';
  const archetype = detectStyleArchetype(crushProfile);
  const t = userMessage.toLowerCase();

  if (/小灶|话痨|超频|考察|闷骚/.test(t)) {
    return archetype === 'banter'
      ? '哟还超频上了，那周末线下你要是敢冷场，咖啡钱可全算你的 😏'
      : '哈哈你这张嘴真是太会绕了，那周末我倒要看看你线下是不是也这么能说 🤭';
  }
  if (/小猫|树洞|冰美式|浓缩|哄睡|语音/.test(t)) {
    return archetype === 'gentle'
      ? '哇你还记得我家猫呀！突然觉得心里暖暖的，要不咱打十分钟语音？ 🥹'
      : '噗，那你现在方便嘛？要是真睡不着，连麦聊会也不是不行 🙈';
  }
  if (/投降|门票|眼神|大片/.test(t)) {
    return '哪有你说的那么夸张啦哈哈，不过听完心情确实变好很多 ✨';
  }
  if (/摆烂|回血|出气|可爱指标/.test(t)) {
    return '有你这句话感觉电量瞬间回了一半！那周末你说的那家店可别食言哦';
  }
  if (/盲盒|vip|空降|闲下来/.test(t)) {
    return '其实周六下午好像可以空出来一点时间诶，你说的那家店具体在哪呀？';
  }
  if (/验验货|投毒|拍照|甜品|脱口秀|黑胶/.test(t)) {
    return '成交！那你拍照技术过关吗，拍不好看可是要罚你请喝第二杯的 😌';
  }
  if (/慢热|面试|高冷|猜对/.test(t)) {
    return '哎哟还真被你猜中一半，我确实属于熟了之后话挺多的那种哈哈';
  }
  return archetype === 'banter'
    ? `哈哈算你接得住梗，今天给你的表现打个 88 分吧 😌`
    : `哈哈听你这么一说莫名觉得挺有意思的，${nickname}感觉跟你聊天还挺放松的～`;
}
