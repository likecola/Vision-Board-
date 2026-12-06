import 'package:flutter/foundation.dart';

/// App language ('ko' by default, 'en' optional).
final ValueNotifier<String> appLang = ValueNotifier<String>('ko');

String tr(String ko, String en) => appLang.value == 'en' ? en : ko;

class DiagMood {
  const DiagMood({
    required this.emoji,
    required this.titleKo,
    required this.titleEn,
    required this.descKo,
    required this.descEn,
    required this.kwKo,
    required this.kwEn,
    required this.costume,
    required this.tagKo,
    required this.tagEn,
  });

  final String emoji;
  final String titleKo, titleEn;
  final String descKo, descEn;
  final List<String> kwKo, kwEn;
  final String tagKo, tagEn;

  /// Stella's costume (MascotPainter costume key)
  final String costume;

  String get title => tr(titleKo, titleEn);
  String get desc => tr(descKo, descEn);

  /// One-line type name (used by the mood button hint and next to the result bars)
  String get tag => tr(tagKo, tagEn);
  List<String> get keywords => appLang.value == 'en' ? kwEn : kwKo;
}

const diagMoods = <String, DiagMood>{
  'manifestation': DiagMood(
    emoji: '✨',
    titleKo: '개척자',
    titleEn: 'MANIFESTATION',
    descKo: '원하는 걸 먼저 크게 외치는 사람.\n말하는 대로 결국 내 것으로 만들어요.',
    descEn:
        'You claim what you want out loud, first.\nWhat you speak eventually becomes yours.',
    kwKo: ['#개척', '#확신', '#현실화'],
    kwEn: ['#manifest', '#conviction', '#claimit'],
    costume: 'manifestation',
    tagKo: '선언하고 이루는 도전형',
    tagEn: 'Says it out loud, then makes it happen',
  ),
  'soft_life': DiagMood(
    emoji: '🌿',
    titleKo: '관찰자',
    titleEn: 'SOFT LIFE',
    descKo: '이루고 싶은 건 여유로운 일상 그 자체.\n나만의 속도로 움직이는 사람.',
    descEn:
        'What you want most is an unhurried life.\nYou move strictly at your own pace.',
    kwKo: ['#여유', '#평온', '#나만의속도'],
    kwEn: ['#slow', '#calm', '#ownpace'],
    costume: 'soft_life',
    tagKo: '평온과 나만의 속도를 택하는 휴식형',
    tagEn: 'Chooses calm and a slower pace',
  ),
  'that_girl': DiagMood(
    emoji: '💪',
    titleKo: '실천가',
    titleEn: 'THAT GIRL',
    descKo: '큰 목표도 매일의 작은 습관으로 쪼개는 사람.\n꾸준한 루틴으로 결국 원하는 곳에 닿아요.',
    descEn:
        'You slice big goals into small daily habits.\nSteady routines always get you there.',
    kwKo: ['#루틴', '#자기관리', '#꾸준함'],
    kwEn: ['#routine', '#discipline', '#daily'],
    costume: 'that_girl',
    tagKo: '루틴으로 쌓아가는 계획형',
    tagEn: 'Builds results with daily routines',
  ),
  'cyber_dream': DiagMood(
    emoji: '🔮',
    titleKo: '창작자',
    titleEn: 'DREAMCORE',
    descKo: '남들과 다른 나만의 길을 직접 만드는 사람.\n머릿속 상상을 눈앞의 현실로 바꿔요.',
    descEn:
        'You carve out a path completely your own.\nTurning wild daydreams into real life.',
    kwKo: ['#나만의길', '#감각적', '#아이디어'],
    kwEn: ['#dreamcore', '#ownpath', '#original'],
    costume: 'cyber_dream',
    tagKo: '나만의 길을 만드는 창작형',
    tagEn: 'Creates a path of their own',
  ),
  'wanderlust': DiagMood(
    emoji: '🌍',
    titleKo: '탐험가',
    titleEn: 'WANDERLUST',
    descKo: '이루고 싶은 건 직접 닿아 보는 경험들.\n한곳에 머물지 않는 자유로운 사람.',
    descEn:
        'What you want most are places to reach.\nAlways ready for the next horizon.',
    kwKo: ['#여행', '#자유', '#새로운경험'],
    kwEn: ['#travel', '#freedom', '#explore'],
    costume: 'wanderlust',
    tagKo: '경험을 찾아 떠나는 탐험형',
    tagEn: 'Chases new places and experiences',
  ),
};

/// Long "my traits" text for the result screen + photo tip for the board
const diagMoodLong = <String, ({String ko, String en, String tipKo, String tipEn})>{
  'manifestation': (
    ko: '목표를 머릿속에만 두지 않고 말과 행동으로 꺼내는 타입이에요. 확신이 에너지가 되어 주변까지 움직이게 하죠. 가끔은 쉬어가는 칸도 보드에 하나 남겨 두세요.',
    en: 'You do not keep goals in your head; you say them and act on them. Your conviction becomes energy that moves people around you. Leave one square on your board for rest, too.',
    tipKo: '이미 이룬 모습 — 원하는 직함, 무대, 수입 목표 같은 사진',
    tipEn:
        'Scenes of it already done: the title, the stage, the income you want',
  ),
  'soft_life': (
    ko: '속도보다 방향, 성과보다 평온이 중요한 타입이에요. 좋아하는 것에 둘러싸일 때 가장 잘 자라요. "무엇을 할까"보다 "어떤 하루를 살고 싶은가"를 보드에 담아 보세요.',
    en: 'Direction over speed, calm over achievement. You grow best when surrounded by what you love. Fill your board with the kind of day you want to live, not a to-do list.',
    tipKo: '좋아하는 공간, 느긋한 아침, 쉼이 느껴지는 사진',
    tipEn: 'Favorite spaces, slow mornings, anything that feels like rest',
  ),
  'that_girl': (
    ko: '큰 목표를 매일 할 수 있는 크기로 쪼개는 계획형이에요. 꾸준함이 가장 큰 무기죠. 결과뿐 아니라 "매일의 루틴"도 같이 붙이면 더 힘이 나요.',
    en: 'You slice big goals into pieces small enough to do daily. Consistency is your superpower. Pin the routine as well as the result and it will carry you further.',
    tipKo: '운동, 식단, 루틴, 체크리스트처럼 매일 하는 것들의 사진',
    tipEn: 'Workouts, meals, routines, checklists: things you do every day',
  ),
  'cyber_dream': (
    ko: '남들과 다른 나만의 방식을 만들어 가는 창작형이에요. 아이디어가 많고, 상상을 현실로 옮기는 과정 자체를 즐겨요. 보드에는 영감 조각을 마음껏 모아 보세요.',
    en: 'A maker who builds a way that is entirely your own. You are full of ideas and enjoy turning imagination into something real. Collect every spark of inspiration on your board.',
    tipKo: '만들고 싶은 작업물, 브랜드 분위기, 좋아하는 감각적인 이미지',
    tipEn: 'Work you want to make, brand moods, images with a feel you love',
  ),
  'wanderlust': (
    ko: '새로운 장소와 경험에서 에너지를 얻는 탐험형이에요. 한곳에 머물기보다 넓어지는 쪽을 택하죠. 가고 싶은 곳과 해보고 싶은 경험을 보드에 모아 보세요.',
    en: 'An explorer who gets energy from new places and experiences. You choose widening over staying put. Gather the places you want to go and the things you want to try.',
    tipKo: '가고 싶은 도시, 여행지, 지도, 여권 같은 사진',
    tipEn: 'Cities you want to visit, landscapes, maps, passports',
  ),
};

/// The mood that pairs best with this one
const diagBestPartner = <String, String>{
  'manifestation': 'that_girl',
  'soft_life': 'wanderlust',
  'that_girl': 'manifestation',
  'cyber_dream': 'manifestation',
  'wanderlust': 'soft_life',
};

class DiagCard {
  const DiagCard(this.mood, this.emoji, this.ko, this.en);
  final String mood, emoji, ko, en;
  String get text => tr(ko, en);
}

class DiagRound {
  const DiagRound(this.qKo, this.qEn, this.cards);
  final String qKo, qEn;
  final List<DiagCard> cards;
  String get question => tr(qKo, qEn);
}

/// 3 rounds × 6 cards, pick 2 in each.
///     1) the core goal for the board  2) what you want to leave behind  3) a one-line summary of life a year from now
const diagRounds = <DiagRound>[
  DiagRound(
    '지금 내 보드 한가운데 채우고 싶은 건?',
    'What do you want front and center on your board right now?',
    [
      DiagCard(
        'manifestation',
        '',
        '모두가 인정하는 커리어 성취와 타이틀',
        'Career milestones and titles everyone recognizes',
      ),
      DiagCard(
        'soft_life',
        '',
        '온전히 내 취향으로 채운 나만의 공간과 휴식',
        'My own cozy space and uninterrupted rest',
      ),
      DiagCard(
        'that_girl',
        '',
        '더 건강해진 몸과 흔들림 없는 매일의 루틴',
        'A stronger body and an unshakeable daily routine',
      ),
      DiagCard(
        'cyber_dream',
        '',
        '내 아이디어로 직접 만든 나만의 브랜드·프로젝트',
        'My own brand or project built from my ideas',
      ),
      DiagCard(
        'wanderlust',
        '',
        '새로운 나라와 낯선 도시에서의 설레는 경험',
        'Exciting experiences in new cities and countries',
      ),
      DiagCard(
        'manifestation',
        '',
        '돈 걱정 없이 누리는 넉넉한 경제적 여유',
        'Financial abundance without worrying about money',
      ),
    ],
  ),
  DiagRound('요즘 제일 벗어나고 싶은 건?', 'What do you want to escape most these days?', [
    DiagCard(
      'manifestation',
      '',
      '내 존재감이 묻히고 뒤처지는 느낌',
      'Feeling invisible or left behind',
    ),
    DiagCard(
      'soft_life',
      '',
      '원치 않는 약속과 빡빡한 일정',
      'Unwanted plans and tight schedules',
    ),
    DiagCard(
      'that_girl',
      '',
      '계획대로 안 굴러가는 흐트러진 생활',
      'Sloppy days with zero structure',
    ),
    DiagCard(
      'cyber_dream',
      '',
      '남들 다 하는 뻔하고 지루한 방식',
      'Boring, copy-paste ways of doing things',
    ),
    DiagCard(
      'wanderlust',
      '',
      '똑같은 공간과 일상에 갇힌 답답함',
      'Being stuck in the exact same place',
    ),
    DiagCard(
      'soft_life',
      '',
      '남 눈치 보느라 내 에너지를 쓰는 일',
      'Draining my energy worrying about others',
    ),
  ]),
  DiagRound(
    '1년 뒤, 내 일상을 한 줄로 요약한다면?',
    'One year from now, how would you sum up your life?',
    [
      DiagCard(
        'manifestation',
        '',
        '말한 대로 다 내 것이 된 한 해',
        'Everything I claimed became mine',
      ),
      DiagCard(
        'soft_life',
        '',
        '서두르지 않고 나답게 흘러간 시간',
        'Unhurried days moving at my own pace',
      ),
      DiagCard(
        'that_girl',
        '',
        '매일 쌓아 온 루틴이 결국 큰 성과가 된 한 해',
        'Daily routines finally turning into big wins',
      ),
      DiagCard(
        'cyber_dream',
        '',
        '내 취향과 감각으로 꽉 채운 나만의 브랜드·작업',
        'My own brand and work shaped purely by my taste',
      ),
      DiagCard(
        'wanderlust',
        '',
        '마음 끌리는 곳이면 어디든 훌쩍 떠났던 한 해',
        'A year of taking off whenever somewhere called',
      ),
      DiagCard(
        'that_girl',
        '',
        '스스로 세운 목표들을 하나씩 다 이뤄낸 한 해',
        'Checking off every goal I set for myself',
      ),
    ],
  ),
];

/// Compatibility lines for a shared board: sorted mood-pair key ("a+b") → (ko, en)
const diagCompat = <String, (String, String)>{
  'cyber_dream+manifestation': (
    '상상 현실화 듀오 — 말하는 대로 만들어내요 ⚡',
    'DREAM & CREATE — turning big vision into reality ⚡',
  ),
  'manifestation+soft_life': (
    '불과 물 — 팽팽한 추진력과 여유로운 균형 🔮',
    'FIRE & WATER — bold drive meets quiet balance 🔮',
  ),
  'manifestation+that_girl': (
    '파워 듀오 — 마음먹은 건 무조건 해내는 조합 👑',
    'POWER DUO — unstoppable once you set a goal 👑',
  ),
  'manifestation+wanderlust': (
    '움직이는 몽상가들 — 어디서든 판을 키워요 🚀',
    'DREAMERS ON THE MOVE — making waves everywhere 🚀',
  ),
  'cyber_dream+soft_life': (
    '영감과 휴식 — 치열함과 여유가 딱 맞아요 🌗',
    'SPARK & CALM — creative drive meets deep rest 🌗',
  ),
  'soft_life+that_girl': (
    '쉼과 달림 — 서로의 페이스를 완성해요 ☯',
    'REST & GRIND — you complete each other’s pace ☯',
  ),
  'soft_life+wanderlust': (
    '느린 여행자들 — 같은 속도로 세상을 봐요 🍃',
    'SLOW TRAVELERS — exploring at the exact same pace 🍃',
  ),
  'cyber_dream+that_girl': (
    '실행력 만렙 듀오 — 아이디어 × 꾸준함 📈',
    'EXECUTION DUO — sharp ideas meet daily hustle 📈',
  ),
  'that_girl+wanderlust': (
    '단단한 노마드 — 자유도 계획적으로 누려요 🧭',
    'GROUNDED NOMADS — freedom, backed by discipline 🧭',
  ),
  'cyber_dream+wanderlust': (
    '경계 없는 탐험가들 — 새로운 길을 찾아요 📡',
    'BOUNDLESS EXPLORERS — always finding new ground 📡',
  ),
};

String compatLine(String a, String b) {
  if (a == b)
    return tr('같은 주파수 — 싱크로율 100% 💯', 'SAME FREQUENCY — 100% sync 💯');
  final key = ([a, b]..sort()).join('+');
  final v = diagCompat[key];
  if (v == null)
    return tr('희귀한 조합 — 미지의 궁합 🌌', 'RARE PAIR — uncharted combo 🌌');
  return tr(v.$1, v.$2);
}
