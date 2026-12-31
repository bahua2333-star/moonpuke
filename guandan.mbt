///|
/// 掼蛋规则层：双副牌、级牌、逢人配（红桃级牌为万能牌）、
/// 同花顺与炸弹等级、贡牌/还贡/抗贡、升级计分。
///
/// 规则口径（竞技掼蛋通用规则）：
/// - 点数大小：大王 > 小王 > 2 > 级牌 > A > K > … > 3；
///   打 2 时级牌即 2，不再有单独的 2 档。
/// - 牌型：单张、对子、三同张、三带二、顺子（5 张，A2345 最小、
///   10JQKA 最大，2 只出现在 A2345 中）、三连对（AA2233 最小）、
///   钢板（两组连续三张，AAA222 最小）、炸弹（4–8 张同点）、
///   同花顺、四大天王（两小王 + 两大王）。
/// - 炸弹等级：4 张 < 5 张 < 同花顺 < 6 张 < 7 张 < 8 张 < 四大天王，
///   同级比主点。顺子/三连对/钢板中的级牌按自然点数计。
/// - 逢人配可配除大小王外任意牌；判定枚举全部配法，
///   只要有一种解释成立即合法（见 guandan_interpretations）。

///|
/// 掼蛋中某点数的大小值（level 为当前级牌点数，3–15，14=A，15=2）。
pub fn guandan_value(rank : Int32, level : Int32) -> Int32 {
  if rank == RANK_BIG_JOKER {
    19
  } else if rank == RANK_SMALL_JOKER {
    18
  } else if rank == level {
    16
  } else if rank == 15 {
    17
  } else {
    rank
  }
}

///|
/// 是否为逢人配（红桃级牌）。
pub fn is_wild(card : Card, level : Int32) -> Bool {
  card.rank == level && card.suit == 1
}

///|
/// 序列点数集合的主点：连续且最大不超过 A 时取最大点；
/// A2345 / AA2233 / AAA222 这类低序列取其自然主点（5 / 3 / 2，按大小比较）。
/// 不是合法序列返回 -1。ranks 为互不相同的点数数组。
fn sequence_main(ranks : Array[Int32]) -> Int32 {
  let sorted = ranks.copy()
  sorted.sort_by(fn(a, b) { a - b })
  let n = sorted.length()
  // 低序列特例：{3,4,5,14,15}=A2345，{3,14,15}=AA2233，{14,15}=AAA222
  if n == 5 &&
    sorted[0] == 3 &&
    sorted[1] == 4 &&
    sorted[2] == 5 &&
    sorted[3] == 14 &&
    sorted[4] == 15 {
    return 5
  }
  if n == 3 && sorted[0] == 3 && sorted[1] == 14 && sorted[2] == 15 {
    return 3
  }
  if n == 2 && sorted[0] == 14 && sorted[1] == 15 {
    // 这里是序列比较值，不能使用单张 2 的编码 15。
    return 2
  }
  if sorted[n - 1] > 14 {
    return -1
  }
  for i in 1..<n {
    if sorted[i] != sorted[i - 1] + 1 {
      return -1
    }
  }
  sorted[n - 1]
}

///|
/// 炸弹张数对应的等级：4→1，5→2，6→4，7→5，8→6（同花顺为 3）。
fn guandan_bomb_tier(size : Int32) -> Int32 {
  match size {
    4 => 1
    5 => 2
    6 => 4
    7 => 5
    _ => 6
  }
}

///|
/// 具体牌面判定（不做逢人配替换，红桃级牌按级牌本身计）。
fn classify_guandan_concrete(cards : Array[Card], level : Int32) -> Combo {
  let n = cards.length()
  if n == 0 {
    return invalid_combo(0)
  }
  let counts = rank_counts(cards)
  // 四大天王
  if n == 4 && counts[RANK_SMALL_JOKER] == 2 && counts[RANK_BIG_JOKER] == 2 {
    return { kind: Bomb, main_rank: 19, length: 4, chain: 1, bomb_tier: 7, }
  }
  let distinct : Array[Int32] = []
  for rank in 3..<=17 {
    if counts[rank] > 0 {
      distinct.push(rank)
    }
  }
  // 炸弹：4–8 张同点
  if n >= 4 && n <= 8 && distinct.length() == 1 {
    return {
      kind: Bomb,
      main_rank: guandan_value(distinct[0], level),
      length: n,
      chain: 1,
      bomb_tier: guandan_bomb_tier(n),
    }
  }
  if n == 1 {
    return {
      kind: Single,
      main_rank: guandan_value(cards[0].rank, level),
      length: 1,
      chain: 1,
      bomb_tier: 0,
    }
  }
  if n == 2 && distinct.length() == 1 {
    return {
      kind: Pair,
      main_rank: guandan_value(distinct[0], level),
      length: 2,
      chain: 1,
      bomb_tier: 0,
    }
  }
  if n == 3 && distinct.length() == 1 {
    return {
      kind: Triple,
      main_rank: guandan_value(distinct[0], level),
      length: 3,
      chain: 1,
      bomb_tier: 0,
    }
  }
  if n == 5 {
    // 三带二
    let triples = ranks_with_count(counts, 3)
    let pairs = ranks_with_count(counts, 2)
    if triples.length() == 1 && pairs.length() == 1 {
      return {
        kind: TripleWithPair,
        main_rank: guandan_value(triples[0], level),
        length: 5,
        chain: 1,
        bomb_tier: 0,
      }
    }
    // 顺子 / 同花顺
    if distinct.length() == 5 {
      let main = sequence_main(distinct)
      if main > 0 {
        let mut flush = true
        for c in cards {
          if c.suit != cards[0].suit {
            flush = false
          }
        }
        if flush {
          return {
            kind: StraightFlush,
            main_rank: main,
            length: 5,
            chain: 5,
            bomb_tier: 3,
          }
        }
        return {
          kind: Straight,
          main_rank: main,
          length: 5,
          chain: 5,
          bomb_tier: 0,
        }
      }
    }
  }
  if n == 6 {
    // 钢板：两组连续三张
    let triples = ranks_with_count(counts, 3)
    if triples.length() == 2 {
      let main = sequence_main(triples)
      if main > 0 {
        return {
          kind: Plane,
          main_rank: main,
          length: 6,
          chain: 2,
          bomb_tier: 0,
        }
      }
    }
    // 三连对：三组连续对子
    let pairs = ranks_with_count(counts, 2)
    if pairs.length() == 3 {
      let main = sequence_main(pairs)
      if main > 0 {
        return {
          kind: PairChain,
          main_rank: main,
          length: 6,
          chain: 3,
          bomb_tier: 0,
        }
      }
    }
  }
  invalid_combo(n)
}

///|
/// 全部合法解释：枚举逢人配的每种配法（配除大小王外任意点数/花色），
/// 收集成立的牌型并去重。无逢人配时至多一种解释。
pub fn guandan_interpretations(
  cards : Array[Card],
  level : Int32,
) -> Array[Combo] {
  let fixed : Array[Card] = []
  let mut wilds = 0
  for c in cards {
    if is_wild(c, level) {
      wilds += 1
    } else {
      fixed.push(c)
    }
  }
  // 双副牌最多有两张红桃级牌，拒绝非法输入后再做替换搜索。
  if wilds > 2 || cards.length() > 8 || level < 3 || level > 15 {
    return []
  }
  let results : Array[Combo] = []
  let seen : Map[String, Bool] = Map([])
  let consider = fn(concrete : Array[Card]) {
    let combo = classify_guandan_concrete(concrete, level)
    if combo.kind != Invalid {
      let key = combo.kind.name() +
        combo.main_rank.to_string() +
        "," +
        combo.chain.to_string() +
        "," +
        combo.bomb_tier.to_string()
      if !seen.contains(key) {
        seen.set(key, true)
        results.push(combo)
      }
    }
  }
  // 递归给每张逢人配指派点数与花色（双副牌至多 2 张逢人配，
  // 52^2=2704 种配法，逐一判定足够快）
  fn assign(
    idx : Int32,
    wilds : Int32,
    level : Int32,
    current : Array[Card],
    consider : (Array[Card]) -> Unit,
  ) -> Unit {
    if idx == wilds {
      consider(current)
      return
    }
    for rank in 3..<=15 {
      for suit in 0..<4 {
        current.push({ rank, suit, })
        assign(idx + 1, wilds, level, current, consider)
        ignore(current.pop())
      }
    }
  }
  assign(0, wilds, level, fixed, consider)
  results
}

///|
/// 掼蛋牌型判定：返回最优解释（炸弹等级优先，其次主点大者）。
/// 无合法解释返回 Invalid。
pub fn classify_guandan(cards : Array[Card], level : Int32) -> Combo {
  let options = guandan_interpretations(cards, level)
  if options.length() == 0 {
    return invalid_combo(cards.length())
  }
  let mut best = options[0]
  for combo in options {
    if combo.bomb_tier > best.bomb_tier ||
      (combo.bomb_tier == best.bomb_tier && combo.main_rank > best.main_rank) {
      best = combo
    }
  }
  best
}

///|
/// 一组掼蛋牌能否压过目标牌型（任一逢人配解释能压即算能压）。
pub fn guandan_beats(
  cards : Array[Card],
  target : Combo,
  level : Int32,
) -> Bool {
  for combo in guandan_interpretations(cards, level) {
    if beats(combo, target) {
      return true
    }
  }
  false
}
