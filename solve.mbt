///|
/// 拆牌求解：把一手牌拆成最少手数的合法牌型组合（最小出牌步数），
/// 是斗地主/跑得快 AI 估值与残局分析的基础。
///
/// 算法：对点数计数向量做记忆化搜索。每一步只枚举包含当前最小点数
/// 的合法牌型——最小的那张牌迟早要跟某一手牌一起出，这样剪枝后
/// 17–20 张手牌也能在毫秒级求出最优拆法。

///|
/// 由点数计数向量重建牌面（花色按出现次序轮流分配）。
fn cards_from_counts(counts : Array[Int32]) -> Array[Card] {
  let cards : Array[Card] = []
  for rank in 3..<=17 {
    for i in 0..<counts[rank] {
      cards.push({
        rank,
        suit: if rank >= RANK_SMALL_JOKER {
          4
        } else {
          i % 4
        },
      })
    }
  }
  cards
}

///|
/// 计数向量的状态键。
fn counts_key(counts : Array[Int32]) -> String {
  let sb = StringBuilder()
  for rank in 3..<=17 {
    sb.write_string(counts[rank].to_string())
    sb.write_string(",")
  }
  sb.to_string()
}

///|
/// 记忆化搜索：返回最小步数，并把最优第一手记入 choice。
fn solve_counts(
  counts : Array[Int32],
  rules : ComboRules,
  memo : Map[String, Int32],
  choice : Map[String, Array[Int32]],
) -> Int32 {
  let mut total = 0
  let mut lowest = -1
  for rank in 3..<=17 {
    total += counts[rank]
    if lowest < 0 && counts[rank] > 0 {
      lowest = rank
    }
  }
  if total == 0 {
    return 0
  }
  let key = counts_key(counts)
  match memo.get(key) {
    Some(v) => return v
    None => ()
  }
  let hand = cards_from_counts(counts)
  let plays = enumerate_plays(hand, None, rules, lowest)
  let mut best = total // 上界：全部拆成单张（跑得快三张等约束下仍是合法上界估计）
  let mut best_ranks : Array[Int32] = [lowest]
  for play in plays {
    let rest = counts.copy()
    for c in play.cards {
      rest[c.rank] -= 1
    }
    let steps = 1 + solve_counts(rest, rules, memo, choice)
    if steps < best {
      best = steps
      best_ranks = []
      for c in play.cards {
        best_ranks.push(c.rank)
      }
    }
  }
  memo.set(key, best)
  choice.set(key, best_ranks)
  best
}

///|
/// 最小出牌步数：把整手牌出完至少需要几手。
/// 空手牌为 0；一手能出完（顺子/飞机/炸弹等）为 1。
pub fn min_steps(hand : Array[Card], rules : ComboRules) -> Int32 {
  let memo : Map[String, Int32] = Map([])
  let choice : Map[String, Array[Int32]] = Map([])
  solve_counts(rank_counts(hand), rules, memo, choice)
}

///|
/// 最优拆牌方案：返回步数最少的一组牌型划分（每手为 Play）。
/// 牌面花色取自原手牌。
pub fn decompose(hand : Array[Card], rules : ComboRules) -> Array[Play] {
  let memo : Map[String, Int32] = Map([])
  let choice : Map[String, Array[Int32]] = Map([])
  let counts = rank_counts(hand)
  ignore(solve_counts(counts, rules, memo, choice))
  let result : Array[Play] = []
  let mut rest_hand = hand.copy()
  while true {
    let mut total = 0
    for rank in 3..<=17 {
      total += counts[rank]
    }
    if total == 0 {
      break
    }
    match choice.get(counts_key(counts)) {
      Some(ranks) => {
        let cards = pick_cards(rest_hand, ranks)
        result.push({ cards, combo: classify_with(cards, rules), })
        match remove_cards(rest_hand, cards) {
          Some(rest) => rest_hand = rest
          None => break
        }
        for r in ranks {
          counts[r] -= 1
        }
      }
      None => break
    }
  }
  result
}
