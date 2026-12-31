///|
/// 合法出牌枚举：给定手牌与上家牌型，列出所有能压过的出牌组合
/// （即棋牌 App 的「提示」功能）；不给上家牌型时列出全部合法牌型。
///
/// 实现方式是按牌型模式生成点数多重集，而不是枚举手牌子集：
/// 20 张手牌的子集有上百万个，而模式生成只产生合法牌型，
/// 飞机翅膀等组合部分用递归选取。同一组牌有多种牌型解释时
/// （如四组三张既是四链飞机、也可看作三链飞机带单），
/// 只要有一种解释能压过上家就会被列出。

///|
/// 一手合法出牌：实际牌面 + 其牌型判定。
#derive(Debug)
pub(all) struct Play {
  cards : Array[Card]
  combo : Combo
}

///|
/// 从手牌中按点数多重集取出实际牌面（同点数取先出现的花色）。
fn pick_cards(hand : Array[Card], ranks : Array[Int32]) -> Array[Card] {
  let used : Array[Bool] = Array::make(hand.length(), false)
  let out : Array[Card] = []
  for rank in ranks {
    for i in 0..<hand.length() {
      if !used[i] && hand[i].rank == rank {
        used[i] = true
        out.push(hand[i])
        break
      }
    }
  }
  out
}

///|
/// 点数多重集的签名（升序拼接），用于去重。
fn ranks_signature(ranks : Array[Int32]) -> String {
  let sorted = ranks.copy()
  sorted.sort_by(fn(a, b) { a - b })
  let sb = StringBuilder()
  for r in sorted {
    sb.write_string(r.to_string())
    sb.write_string(",")
  }
  sb.to_string()
}

///|
/// 递归选取翅膀：从 counts 中（跳过 [excl_lo, excl_hi] 区间内的点数）
/// 选 need 张牌（同点数可选多张，不超过手牌张数），
/// 每选满一种组合就回调 emit(已选点数数组)。
fn choose_wings(
  counts : Array[Int32],
  excl_lo : Int32,
  excl_hi : Int32,
  need : Int32,
  start_rank : Int32,
  current : Array[Int32],
  emit : (Array[Int32]) -> Unit,
) -> Unit {
  if need == 0 {
    emit(current.copy())
    return
  }
  if start_rank > RANK_BIG_JOKER {
    return
  }
  // 不选这个点数
  choose_wings(counts, excl_lo, excl_hi, need, start_rank + 1, current, emit)
  // 选 1..k 张这个点数
  if start_rank < excl_lo || start_rank > excl_hi {
    let max_take = if counts[start_rank] < need {
      counts[start_rank]
    } else {
      need
    }
    let mut taken = 0
    while taken < max_take {
      current.push(start_rank)
      taken += 1
      choose_wings(
        counts,
        excl_lo,
        excl_hi,
        need - taken,
        start_rank + 1,
        current,
        emit,
      )
    }
    for _ in 0..<taken {
      ignore(current.pop())
    }
  }
}

///|
/// 递归选取对子翅膀：选 need 个不同点数的对子。
fn choose_pair_wings(
  counts : Array[Int32],
  excl_lo : Int32,
  excl_hi : Int32,
  need : Int32,
  start_rank : Int32,
  current : Array[Int32],
  emit : (Array[Int32]) -> Unit,
) -> Unit {
  if need == 0 {
    emit(current.copy())
    return
  }
  if start_rank > RANK_BIG_JOKER {
    return
  }
  choose_pair_wings(
    counts,
    excl_lo,
    excl_hi,
    need,
    start_rank + 1,
    current,
    emit,
  )
  if (start_rank < excl_lo || start_rank > excl_hi) && counts[start_rank] >= 2 {
    current.push(start_rank)
    current.push(start_rank)
    choose_pair_wings(
      counts,
      excl_lo,
      excl_hi,
      need - 1,
      start_rank + 1,
      current,
      emit,
    )
    ignore(current.pop())
    ignore(current.pop())
  }
}

///|
/// 枚举核心。target 为 None 时列全部合法牌型；
/// must_include_rank >= 0 时只列包含该点数的出牌（拆牌求解用）。
fn enumerate_plays(
  hand : Array[Card],
  target : Combo?,
  rules : ComboRules,
  must_include_rank : Int32,
) -> Array[Play] {
  let counts = rank_counts(hand)
  let results : Array[Play] = []
  let seen : Map[String, Bool] = Map([])
  let emit = fn(ranks : Array[Int32], combo : Combo) {
    if must_include_rank >= 0 && !ranks.contains(must_include_rank) {
      return
    }
    match target {
      Some(t) => if !beats(combo, t) { return }
      None => ()
    }
    // 跟牌时同组牌只列一次；领出时保留全部牌型解释
    let sig = match target {
      Some(_) => ranks_signature(ranks)
      None =>
        ranks_signature(ranks) +
        combo.kind.name() +
        combo.chain.to_string() +
        combo.main_rank.to_string()
    }
    if seen.contains(sig) {
      return
    }
    seen.set(sig, true)
    results.push({ cards: pick_cards(hand, ranks), combo, })
  }
  let mk = fn(
    kind : ComboKind,
    main_rank : Int32,
    length : Int32,
    chain : Int32,
  ) {
    ({ kind, main_rank, length, chain, bomb_tier: 0, } : Combo)
  }
  // 单张 / 对子 / 三张
  for rank in 3..<=17 {
    if counts[rank] >= 1 {
      emit([rank], mk(Single, rank, 1, 1))
    }
    if counts[rank] >= 2 {
      emit([rank, rank], mk(Pair, rank, 2, 1))
    }
    if rules.triple_alone && counts[rank] >= 3 {
      emit([rank, rank, rank], mk(Triple, rank, 3, 1))
    }
  }
  // 三带一 / 三带对
  for t in 3..<=17 {
    if counts[t] >= 3 {
      if rules.triple_with_single {
        for w in 3..<=17 {
          if w != t && counts[w] >= 1 {
            emit([t, t, t, w], mk(TripleWithSingle, t, 4, 1))
          }
        }
      }
      for p in 3..<=17 {
        if p != t && counts[p] >= 2 {
          emit([t, t, t, p, p], mk(TripleWithPair, t, 5, 1))
        }
      }
    }
  }
  // 顺子
  for start in 3..<=10 {
    let mut len = 0
    while start + len <= 14 && counts[start + len] >= 1 {
      len += 1
      if len >= 5 {
        let ranks : Array[Int32] = []
        for r in start..<(start + len) {
          ranks.push(r)
        }
        emit(ranks, mk(Straight, start + len - 1, len, len))
      }
    }
  }
  // 连对
  for start in 3..<=14 {
    let mut chain = 0
    while start + chain <= 14 && counts[start + chain] >= 2 {
      chain += 1
      if chain >= rules.min_pair_chain {
        let ranks : Array[Int32] = []
        for r in start..<(start + chain) {
          ranks.push(r)
          ranks.push(r)
        }
        emit(ranks, mk(PairChain, start + chain - 1, chain * 2, chain))
      }
    }
  }
  // 飞机：不带 / 带单 / 带对
  for start in 3..<=13 {
    let mut chain = 0
    while start + chain <= 14 && counts[start + chain] >= 3 {
      chain += 1
      if chain >= 2 {
        let base : Array[Int32] = []
        for r in start..<(start + chain) {
          base.push(r)
          base.push(r)
          base.push(r)
        }
        let main = start + chain - 1
        emit(base.copy(), mk(Plane, main, chain * 3, chain))
        choose_wings(counts, start, start + chain - 1, chain, 3, [], fn(wings) {
          let ranks = base.copy()
          for w in wings {
            ranks.push(w)
          }
          emit(ranks, mk(PlaneWithSingles, main, chain * 4, chain))
        })
        choose_pair_wings(counts, start, start + chain - 1, chain, 3, [], fn(
          wings,
        ) {
          let ranks = base.copy()
          for w in wings {
            ranks.push(w)
          }
          emit(ranks, mk(PlaneWithPairs, main, chain * 5, chain))
        })
      }
    }
  }
  // 四带二 / 四带两对 / 四带三 / 炸弹
  for q in 3..<=15 {
    if counts[q] >= 4 {
      emit([q, q, q, q], {
        kind: Bomb,
        main_rank: q,
        length: 4,
        chain: 1,
        bomb_tier: 1,
      })
      if rules.four_with_two {
        choose_wings(counts, q, q, 2, 3, [], fn(wings) {
          emit(
            [q, q, q, q, wings[0], wings[1]],
            mk(FourWithTwoSingles, q, 6, 1),
          )
        })
        choose_pair_wings(counts, q, q, 2, 3, [], fn(wings) {
          let ranks = [q, q, q, q]
          for w in wings {
            ranks.push(w)
          }
          emit(ranks, mk(FourWithTwoPairs, q, 8, 1))
        })
      }
      if rules.four_with_three {
        choose_wings(counts, q, q, 3, 3, [], fn(wings) {
          let ranks = [q, q, q, q]
          for w in wings {
            ranks.push(w)
          }
          emit(ranks, mk(FourWithThree, q, 7, 1))
        })
      }
    }
  }
  // 王炸
  if counts[RANK_SMALL_JOKER] >= 1 && counts[RANK_BIG_JOKER] >= 1 {
    emit([RANK_SMALL_JOKER, RANK_BIG_JOKER], {
      kind: Rocket,
      main_rank: RANK_BIG_JOKER,
      length: 2,
      chain: 1,
      bomb_tier: 2,
    })
  }
  // 排序：非炸弹在前（张数少、主点小优先），炸弹在后
  results.sort_by(fn(a, b) {
    if a.combo.bomb_tier != b.combo.bomb_tier {
      a.combo.bomb_tier - b.combo.bomb_tier
    } else if a.combo.length != b.combo.length {
      a.combo.length - b.combo.length
    } else {
      a.combo.main_rank - b.combo.main_rank
    }
  })
  results
}

///|
/// 合法出牌枚举：手牌中所有能压过 target 的出牌（提示功能）。
pub fn legal_plays(
  hand : Array[Card],
  target : Combo,
  rules : ComboRules,
) -> Array[Play] {
  enumerate_plays(hand, Some(target), rules, -1)
}

///|
/// 手牌的全部合法牌型（领出时可选的出牌）。
pub fn all_plays(hand : Array[Card], rules : ComboRules) -> Array[Play] {
  enumerate_plays(hand, None, rules, -1)
}

///|
/// 手牌中是否存在能压过 target 的出牌（必管规则判定用）。
pub fn has_beating_play(
  hand : Array[Card],
  target : Combo,
  rules : ComboRules,
) -> Bool {
  legal_plays(hand, target, rules).length() > 0
}

///|
/// 跟牌时只判断本次提交的整组牌，不能用其中的子集代替。
/// 默认解释失败时，飞机还可能以另一种链长或主点压过目标。
fn follow_combo(
  cards : Array[Card],
  target : Combo,
  rules : ComboRules,
) -> Combo? {
  let combo = classify_with(cards, rules)
  if beats(combo, target) {
    return Some(combo)
  }
  if target.kind == PlaneWithSingles && cards.length() == target.length {
    for play in legal_plays(cards, target, rules) {
      if play.cards.length() == cards.length() {
        return Some(play.combo)
      }
    }
  }
  None
}
