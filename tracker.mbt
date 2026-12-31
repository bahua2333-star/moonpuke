///|
/// 记牌器：由已知的牌（自己的手牌 + 已打出的牌）推断未见牌的分布。
///
/// 标准牌堆用 new_tracker，裁剪牌堆用 tracker_for_deck。
/// 记录自己的起手牌后，只追加此前未见的牌，不能再重复记入自己的出牌。

///|
/// 记牌器状态。`seen` 按 rank*5+suit 索引（suit 0–3 为花色，4 为王）。
#derive(Debug)
pub(all) struct CardTracker {
  /// 牌堆副数（1 或 2）。
  decks : Int32
  /// 已见牌计数（含构造时排除的牌）。
  mut seen : Array[Int32]
}

///|
/// 标准牌堆记牌器。decks 为牌堆副数（斗地主 1，掼蛋 2）。
pub fn new_tracker(decks : Int32) -> CardTracker {
  { decks, seen: Array::make(18 * 5, 0), }
}

///|
/// 为实际牌堆创建记牌器。支持单副、双副及其子集，如 paodekuai_deck(15)。
/// 将缺少的牌标为不可用。非法牌面或超过双副上限时返回 None。
pub fn tracker_for_deck(deck : Array[Card]) -> CardTracker? {
  let tracker = new_tracker(2)
  if !tracker.record(deck) {
    return None
  }
  let mut decks = 1
  for count in tracker.seen {
    if count > 1 {
      decks = 2
    }
  }
  let result = new_tracker(decks)
  for c in single_deck() {
    let i = c.rank * 5 + c.suit
    result.seen[i] = decks - tracker.seen[i]
  }
  Some(result)
}

///|
fn valid_tracker_card(card : Card) -> Bool {
  if card.is_joker() {
    card.rank <= RANK_BIG_JOKER && card.suit == 4
  } else {
    card.rank >= 3 && card.suit >= 0 && card.suit < 4
  }
}

///|
/// 记录一组已见牌。全部记录成功返回 true；有任何一张超过牌堆
/// 总量（如单副记到第五张 3）则整组拒绝且不改变状态，返回 false。
pub fn CardTracker::record(self : CardTracker, cards : Array[Card]) -> Bool {
  let delta : Array[Int32] = Array::make(18 * 5, 0)
  for c in cards {
    if !valid_tracker_card(c) {
      return false
    }
    delta[c.rank * 5 + c.suit] += 1
  }
  for i in 0..<delta.length() {
    if delta[i] > 0 {
      if self.seen[i] + delta[i] > self.decks {
        return false
      }
    }
  }
  for i in 0..<delta.length() {
    self.seen[i] += delta[i]
  }
  true
}

///|
/// 某张具体的牌还剩几张未见（双副时同名牌有两张）。
pub fn CardTracker::remaining_card(self : CardTracker, card : Card) -> Int32 {
  if !valid_tracker_card(card) {
    return 0
  }
  self.decks - self.seen[card.rank * 5 + card.suit]
}

///|
/// 某点数还剩几张未见（所有花色合计，大小王按点数单独计）。
pub fn CardTracker::remaining_rank(self : CardTracker, rank : Int32) -> Int32 {
  if rank < 3 || rank > RANK_BIG_JOKER {
    return 0
  }
  let total = if rank >= RANK_SMALL_JOKER { self.decks } else { self.decks * 4 }
  let mut seen_count = 0
  for suit in 0..<5 {
    seen_count += self.seen[rank * 5 + suit]
  }
  total - seen_count
}

///|
/// 未见牌总张数。
pub fn CardTracker::unseen_count(self : CardTracker) -> Int32 {
  let mut seen_count = 0
  for n in self.seen {
    seen_count += n
  }
  self.decks * 54 - seen_count
}

///|
/// 各点数未见张数（长度 18 的数组，下标即 rank 编码），
/// 供 UI 直接渲染记牌器面板。
pub fn CardTracker::remaining_ranks(self : CardTracker) -> Array[Int32] {
  let out : Array[Int32] = Array::make(18, 0)
  for rank in 3..<=17 {
    out[rank] = self.remaining_rank(rank)
  }
  out
}

///|
/// 未见牌中最大的点数（按 rank 编码比较，大王 17 最大）；
/// 全部牌都已见时返回 -1。判断「外面还有没有比我大的牌」用。
pub fn CardTracker::max_remaining_rank(self : CardTracker) -> Int32 {
  let mut rank = 17
  while rank >= 3 {
    if self.remaining_rank(rank) > 0 {
      return rank
    }
    rank -= 1
  }
  -1
}

///|
/// 记牌器摘要文本，如 `大王:1 小王:0 2:3 A:2 K:4 …`，
/// 只列还有未见牌的点数（从大到小）。
pub fn CardTracker::summary(self : CardTracker) -> String {
  let sb = StringBuilder()
  let mut first = true
  let mut rank = 17
  while rank >= 3 {
    let rest = self.remaining_rank(rank)
    if rest > 0 {
      if !first {
        sb.write_string(" ")
      }
      sb.write_string(rank_label(rank))
      sb.write_string(":")
      sb.write_string(rest.to_string())
      first = false
    }
    rank -= 1
  }
  sb.to_string()
}

///|
/// 便捷构造：给定副数与全部已知牌（手牌 + 已出牌），
/// 返回记好这些牌的记牌器；已知牌不合法时返回 None。
pub fn tracker_from(decks : Int32, known : Array[Card]) -> CardTracker? {
  let tracker = new_tracker(decks)
  if tracker.record(known) {
    Some(tracker)
  } else {
    None
  }
}
