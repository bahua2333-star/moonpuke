///|
/// 共享牌型层：斗地主与跑得快的牌型体系同源（单/对/三带/顺子/连对/
/// 飞机/四带/炸弹/王炸），差异用 `ComboRules` 参数表达；掼蛋的级牌与
/// 逢人配体系不同，在 guandan.mbt 单独实现，但复用 `Combo` 与压牌比较。
///
/// 规则口径（斗地主，竞技二打一标准）：
/// - 顺子至少 5 张，2 与大小王不能进顺子，A 为顺子最大（10JQKA）。
/// - 连对至少 3 对，2 与大小王不能进连对。
/// - 飞机：至少 2 组连续三张，可不带、带等量单张或等量对子；
///   带单张时翅膀可以是对子拆开的两张（按两张单牌计）。
/// - 四带二：带两张单牌或一对；四带两对为独立牌型。
/// - 炸弹压一切非炸弹牌型，王炸最大。

///|
/// 牌型种类。
#derive(Debug, Eq)
pub(all) enum ComboKind {
  Invalid
  Single
  Pair
  Triple
  TripleWithSingle
  TripleWithPair
  Straight
  PairChain
  Plane
  PlaneWithSingles
  PlaneWithPairs
  FourWithTwoSingles
  FourWithTwoPairs
  FourWithThree
  Bomb
  Rocket
  StraightFlush
}

///|
/// 牌型判定结果。`main_rank` 是比较大小的主点数（顺子/连对/飞机取
/// 最大一组的主点数）；`length` 是总张数；`chain` 是序列组数
/// （顺子张数、连对对数、飞机三张组数，非序列牌型为 1）；
/// `bomb_tier` 为炸弹等级，非炸弹为 0，斗地主炸弹 1、王炸 2，
/// 掼蛋按 4 张 < 5 张 < 同花顺 < 6 张 < 7 张 < 8 张 < 四王递增。
#derive(Debug, Eq)
pub(all) struct Combo {
  kind : ComboKind
  main_rank : Int32
  length : Int32
  chain : Int32
  bomb_tier : Int32
}

///|
/// 无效牌型。
pub fn invalid_combo(length : Int32) -> Combo {
  { kind: Invalid, main_rank: 0, length, chain: 0, bomb_tier: 0, }
}

///|
/// 牌型的中文名。
pub fn ComboKind::name(self : ComboKind) -> String {
  match self {
    Invalid => "无效牌型"
    Single => "单张"
    Pair => "对子"
    Triple => "三张"
    TripleWithSingle => "三带一"
    TripleWithPair => "三带对"
    Straight => "顺子"
    PairChain => "连对"
    Plane => "飞机"
    PlaneWithSingles => "飞机带单"
    PlaneWithPairs => "飞机带对"
    FourWithTwoSingles => "四带二"
    FourWithTwoPairs => "四带两对"
    FourWithThree => "四带三"
    Bomb => "炸弹"
    Rocket => "王炸"
    StraightFlush => "同花顺"
  }
}

///|
/// 牌型描述，如 `飞机带单（主点 K，共 8 张）`。
pub fn Combo::describe(self : Combo) -> String {
  if self.kind == Invalid {
    "无效牌型"
  } else {
    self.kind.name() +
    "（主点 " +
    rank_label(self.main_rank) +
    "，共 " +
    self.length.to_string() +
    " 张）"
  }
}

///|
/// 是否为炸弹类牌型（含王炸、同花顺）。
pub fn Combo::is_bomb(self : Combo) -> Bool {
  self.bomb_tier > 0
}

///|
/// 共享牌型的规则差异参数。斗地主与跑得快共用判定代码，
/// 靠这组开关区分：跑得快三张必须带对、四张带三、连对 2 对起。
#derive(Debug, Eq)
pub(all) struct ComboRules {
  /// 连对最少对数（斗地主 3，跑得快 2）。
  min_pair_chain : Int32
  /// 三张能否单独出（斗地主可以，跑得快不行）。
  triple_alone : Bool
  /// 三带一是否合法（斗地主可以，跑得快必须三带对）。
  triple_with_single : Bool
  /// 四带二是否合法（斗地主）。
  four_with_two : Bool
  /// 四带三是否合法（跑得快）。
  four_with_three : Bool
}

///|
/// 斗地主规则参数。
pub fn doudizhu_rules() -> ComboRules {
  {
    min_pair_chain: 3,
    triple_alone: true,
    triple_with_single: true,
    four_with_two: true,
    four_with_three: false,
  }
}

///|
/// 跑得快规则参数（口径：连对 2 对起，三带对，四带三）。
pub fn paodekuai_rules() -> ComboRules {
  {
    min_pair_chain: 2,
    triple_alone: false,
    triple_with_single: false,
    four_with_two: false,
    four_with_three: true,
  }
}

///|
/// 找出张数恰好为 n 的点数列表（升序）。
fn ranks_with_count(counts : Array[Int32], n : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  for rank in 3..<=17 {
    if counts[rank] == n {
      out.push(rank)
    }
  }
  out
}

///|
/// 按斗地主规则判定牌型。
pub fn classify(cards : Array[Card]) -> Combo {
  classify_with(cards, doudizhu_rules())
}

///|
/// 按给定规则参数判定牌型：基础牌型在此判定，
/// 顺子/连对/飞机转交 classify_sequences。
pub fn classify_with(cards : Array[Card], rules : ComboRules) -> Combo {
  let n = cards.length()
  if n == 0 {
    return invalid_combo(0)
  }
  let counts = rank_counts(cards)
  // 王炸：小王 + 大王
  if n == 2 && counts[RANK_SMALL_JOKER] == 1 && counts[RANK_BIG_JOKER] == 1 {
    return {
      kind: Rocket,
      main_rank: RANK_BIG_JOKER,
      length: 2,
      chain: 1,
      bomb_tier: 2,
    }
  }
  let quads = ranks_with_count(counts, 4)
  let triples = ranks_with_count(counts, 3)
  let pairs = ranks_with_count(counts, 2)
  let singles = ranks_with_count(counts, 1)
  // 炸弹：四张同点（大小王各只有一张，不会误判）
  if n == 4 && quads.length() == 1 {
    return {
      kind: Bomb,
      main_rank: quads[0],
      length: 4,
      chain: 1,
      bomb_tier: 1,
    }
  }
  if n == 1 {
    return {
      kind: Single,
      main_rank: cards[0].rank,
      length: 1,
      chain: 1,
      bomb_tier: 0,
    }
  }
  if n == 2 && pairs.length() == 1 {
    return {
      kind: Pair,
      main_rank: pairs[0],
      length: 2,
      chain: 1,
      bomb_tier: 0,
    }
  }
  if n == 3 && triples.length() == 1 {
    if rules.triple_alone {
      return {
        kind: Triple,
        main_rank: triples[0],
        length: 3,
        chain: 1,
        bomb_tier: 0,
      }
    }
    return invalid_combo(n)
  }
  // 三带一
  if n == 4 && triples.length() == 1 && singles.length() == 1 {
    if rules.triple_with_single {
      return {
        kind: TripleWithSingle,
        main_rank: triples[0],
        length: 4,
        chain: 1,
        bomb_tier: 0,
      }
    }
    return invalid_combo(n)
  }
  // 三带对
  if n == 5 && triples.length() == 1 && pairs.length() == 1 {
    return {
      kind: TripleWithPair,
      main_rank: triples[0],
      length: 5,
      chain: 1,
      bomb_tier: 0,
    }
  }
  // 四带二（两张单牌，或一对）
  if rules.four_with_two &&
    n == 6 &&
    quads.length() == 1 &&
    (singles.length() == 2 || pairs.length() == 1) {
    return {
      kind: FourWithTwoSingles,
      main_rank: quads[0],
      length: 6,
      chain: 1,
      bomb_tier: 0,
    }
  }
  // 四带两对
  if rules.four_with_two && n == 8 && quads.length() == 1 && pairs.length() == 2 {
    return {
      kind: FourWithTwoPairs,
      main_rank: quads[0],
      length: 8,
      chain: 1,
      bomb_tier: 0,
    }
  }
  // 四带三（跑得快：四张带任意三张）
  if rules.four_with_three && n == 7 && quads.length() == 1 {
    return {
      kind: FourWithThree,
      main_rank: quads[0],
      length: 7,
      chain: 1,
      bomb_tier: 0,
    }
  }
  classify_sequences(cards, counts, rules)
}

///|
/// 序列牌型判定：顺子、连对、飞机（不带/带单/带对）。
/// 2 与大小王不能进入任何序列，A 是序列上限。
/// 飞机有多种解释时取链最长的一种作为规范解释；
/// 出牌合法性校验走枚举（legal_plays），会覆盖全部解释。
fn classify_sequences(
  cards : Array[Card],
  counts : Array[Int32],
  rules : ComboRules,
) -> Combo {
  let n = cards.length()
  // 顺子：至少 5 张、点数互不相同且连续、最大不超过 A
  if n >= 5 {
    let mut ok = true
    let mut min_rank = 99
    let mut max_rank = 0
    for rank in 3..<=17 {
      if counts[rank] > 0 {
        if counts[rank] != 1 || rank > 14 {
          ok = false
        }
        if rank < min_rank {
          min_rank = rank
        }
        if rank > max_rank {
          max_rank = rank
        }
      }
    }
    if ok && max_rank - min_rank == n - 1 {
      return {
        kind: Straight,
        main_rank: max_rank,
        length: n,
        chain: n,
        bomb_tier: 0,
      }
    }
  }
  // 连对：每点恰好 2 张、点数连续、最大不超过 A
  if n % 2 == 0 && n / 2 >= rules.min_pair_chain {
    let chain = n / 2
    let mut ok = true
    let mut min_rank = 99
    let mut max_rank = 0
    for rank in 3..<=17 {
      if counts[rank] > 0 {
        if counts[rank] != 2 || rank > 14 {
          ok = false
        }
        if rank < min_rank {
          min_rank = rank
        }
        if rank > max_rank {
          max_rank = rank
        }
      }
    }
    if ok && max_rank - min_rank == chain - 1 {
      return {
        kind: PairChain,
        main_rank: max_rank,
        length: n,
        chain,
        bomb_tier: 0,
      }
    }
  }
  // 飞机：chain 组连续三张 + 0 / chain 张单 / chain 对翅膀
  let mut chain = n / 3
  while chain >= 2 {
    let wings = n - 3 * chain
    if wings == 0 || wings == chain || wings == 2 * chain {
      let mut start = 3
      while start + chain - 1 <= 14 {
        let mut ok = true
        for rank in start..<(start + chain) {
          if counts[rank] != 3 {
            ok = false
          }
        }
        if ok && wings == 2 * chain {
          // 带对：翅膀必须恰好是 chain 个对子
          let mut pair_ranks = 0
          for rank in 3..<=17 {
            if rank < start || rank >= start + chain {
              if counts[rank] == 2 {
                pair_ranks += 1
              } else if counts[rank] != 0 {
                ok = false
              }
            }
          }
          if pair_ranks != chain {
            ok = false
          }
        }
        if ok {
          let kind = if wings == 0 {
            Plane
          } else if wings == chain {
            PlaneWithSingles
          } else {
            PlaneWithPairs
          }
          return {
            kind,
            main_rank: start + chain - 1,
            length: n,
            chain,
            bomb_tier: 0,
          }
        }
        start += 1
      }
    }
    chain -= 1
  }
  invalid_combo(n)
}

///|
/// 压牌比较：`a` 能否压过 `b`。
/// 炸弹类按等级（bomb_tier）比较，同级比主点；
/// 非炸弹必须同牌型、同张数、同链长且主点更大。
pub fn beats(a : Combo, b : Combo) -> Bool {
  if a.kind == Invalid || b.kind == Invalid {
    return false
  }
  if a.bomb_tier > 0 || b.bomb_tier > 0 {
    if a.bomb_tier != b.bomb_tier {
      return a.bomb_tier > b.bomb_tier
    }
    return a.main_rank > b.main_rank
  }
  a.kind == b.kind &&
  a.length == b.length &&
  a.chain == b.chain &&
  a.main_rank > b.main_rank
}

///|
/// 一组牌（按斗地主规则判定）能否压过目标牌型。
pub fn beats_cards(cards : Array[Card], target : Combo) -> Bool {
  follow_combo(cards, target, doudizhu_rules()) is Some(_)
}
