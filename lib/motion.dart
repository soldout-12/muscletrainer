/// Artist-authored timing for the pre-rendered poses. Enum names are stable
/// SQLite identifiers, including all 12 original entries.
enum Move {
  bench('下放至胸侧', '向上推起', 3400),
  pull('下拉至上胸', '缓慢回放', 3400),
  press('向上推举', '下放至耳侧', 3400),
  row('拉向髋部', '伸臂下放', 3400),
  legs('屈膝回收', '蹬出', 4000),
  bug('左手与右腿伸展', '右手与左腿伸展', 6200),
  curl('屈肘弯举', '缓慢放下', 3400),
  pushdown('伸肘下压', '屈肘回放', 3400),
  thrust('伸髋抬起', '缓慢落髋', 3400),
  raise('双腿抬起', '缓慢下放', 3400),
  squat('屈髋下蹲', '伸膝起身', 4000),
  pushup('屈肘下降', '双手撑起', 3400),
  incline('下放至上胸', '斜向推起', 3400),
  machineChest('向前推', '控制回收', 3400),
  cableFly('弧线合拢', '缓慢打开', 3400),
  pecDeck('向内夹胸', '控制打开', 3400),
  barBench('下放', '推起', 3400),
  supportedRow('肘向后拉', '缓慢伸臂', 3400),
  cableRow('拉向腰部', '伸臂回放', 3400),
  straightDown('直臂下压', '抬臂回放', 3400),
  assisted('向上拉', '控制下降', 3400),
  barRow('拉向腹部', '伸臂下放', 3400),
  lateral('两侧抬起', '缓慢落下', 3400),
  cableLateral('向外平举', '控制回落', 3400),
  reverseFly('向后展开', '缓慢合拢', 3400),
  facePull('拉向面部', '向前还原', 3400),
  standingPress('上推', '回落至肩前', 3400),
  hammer('中立握弯举', '缓慢下放', 3400),
  cableCurl('屈肘上拉', '控制放低', 3400),
  overhead('头顶伸肘', '屈肘回落', 3400),
  singleDown('伸肘下压', '屈肘还原', 3400),
  dip('屈肘下降', '伸肘撑起', 3400),
  pallof('胸前推出', '缓慢收回', 3400),
  sidePlank('保持侧撑 · 吸气', '保持侧撑 · 呼气', 4000),
  hangRaise('抬腿', '缓慢放下', 3400),
  crunch('向下卷腹', '缓慢展开', 3400),
  plank('维持支撑 · 吸气', '维持支撑 · 呼气', 4000),
  legCurl('屈膝勾起', '慢慢伸膝', 3400),
  extension('向前伸膝', '屈膝回落', 3400),
  rdl('屈髋下放', '伸髋站起', 4000),
  split('屈膝下降', '前脚蹬起', 4000),
  calf('抬脚跟', '脚跟落地', 3400),
  deadlift('屈髋回放', '伸髋站起', 4000),
  wristCurl('屈腕上举', '伸腕下放', 3400),
  reverseCurl('反握弯举', '缓慢回落', 3400),
  bandPull('水平展开', '控制合拢', 3400),
  bandRow('拉向腰间', '伸臂还原', 3400),
  bandGlute('收臀抬髋', '慢慢落髋', 3400),
  goblet('屈膝下蹲', '蹬地起身', 3400),
  kettlebellDead('屈髋下放', '伸髋起身', 3400),
  mountain('左膝前移', '右膝前移', 6200),
  birdDog('左手右腿伸展', '右手左腿伸展', 6200),
  uprightRow('双肘向外上提', '沿身前缓慢下放', 3400),
  isoPulldown('双肘向下拉', '控制拉臂回升', 3600),
  benchCrunch('呼气卷起肩背', '吸气缓慢躺回', 3600);

  const Move(this.forward, this.back, this.durationMs);
  final String forward, back;
  final int durationMs;
  bool get alternating =>
      this == Move.bug || this == Move.birdDog || this == Move.mountain;
  bool get timed => this == Move.sidePlank || this == Move.plank;
  bool get twoViews => const {
    Move.bench,
    Move.pull,
    Move.row,
    Move.press,
    Move.legs,
    Move.bug,
    Move.isoPulldown,
    Move.benchCrunch,
  }.contains(this);
  String phase(double t) {
    if (alternating) {
      return t < .25
          ? forward
          : t < .5
          ? '收回'
          : t < .75
          ? back
          : '收回';
    }
    if (timed) return t < .5 ? forward : back;
    return t < .08
        ? '起始'
        : t < .50
        ? forward
        : t < .60
        ? '短暂停顿'
        : back;
  }

  Map<String, Object> toJson() => {
    'atlas': name,
    'durationMs': durationMs,
    'forward': forward,
    'back': back,
    'frameCount': alternating ? 72 : 36,
    'views': twoViews ? 2 : 1,
  };
}
