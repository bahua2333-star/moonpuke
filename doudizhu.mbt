///|
/// 斗地主对局状态机：发牌、叫地主（简化流程）、出牌/过牌轮转、
/// 胜负判定与计分（底分 × 炸弹翻倍 × 春天/反春）。
///
/// 叫地主采用简化口径：由外部决定地主后调用 `call_landlord`，
/// 底牌归地主并由地主先出；抢地主的倍数变化可通过调高底分表达。
/// 出牌校验走枚举：只要所出牌有一种牌型解释能压过上家即合法，
/// 飞机等歧义牌型不会被误判。

///|
/// 一局斗地主的状态。玩家编号 0、1、2。
#derive(Debug)
pub(all) struct DoudizhuGame {
  /// 三家手牌。
  mut hands : Array[Array[Card]]
  /// 底牌（叫地主后归地主，清空）。
  mut bottom : Array[Card]
  /// 地主编号，未定为 -1。
  mut landlord : Int32
  /// 当前轮到谁出牌。
  mut current : Int32
  /// 上一手有效出牌（领出阶段为 None）。
  mut last_play : Play?
  /// 上一手出牌的玩家。
  mut last_player : Int32
  /// 连续过牌数，达到 2 时领出权回到上家。
  mut pass_count : Int32
  /// 本局已出的炸弹（含王炸）个数。
  mut bombs : Int32
  /// 地主出牌次数（反春判定）。
  mut landlord_plays : Int32
  /// 农民合计出牌次数（春天判定）。
  mut farmer_plays : Int32
  /// 胜者编号，未结束为 -1。
  mut winner : Int32
  /// 底分。
  mut base_score : Int32
}

///|
/// 开新局：种子洗牌，每家 17 张，底牌 3 张。
pub fn new_doudizhu(seed : Int32, base_score : Int32) -> DoudizhuGame {
  let deck = shuffled(single_deck(), seed)
  let hands : Array[Array[Card]] = [[], [], []]
  for i in 0..<51 {
    hands[i % 3].push(deck[i])
  }
  let bottom : Array[Card] = []
  for i in 51..<54 {
    bottom.push(deck[i])
  }
  for hand in hands {
    sort_cards(hand)
  }
  {
    hands,
    bottom,
    landlord: -1,
    current: 0,
    last_play: None,
    last_player: -1,
    pass_count: 0,
    bombs: 0,
    landlord_plays: 0,
    farmer_plays: 0,
    winner: -1,
    base_score,
  }
}

///|
/// 定地主：底牌归地主，地主先出。成功返回 true。
pub fn DoudizhuGame::call_landlord(self : DoudizhuGame, player : Int32) -> Bool {
  if self.landlord >= 0 || player < 0 || player > 2 {
    return false
  }
  self.landlord = player
  for c in self.bottom {
    self.hands[player].push(c)
  }
  self.bottom = []
  sort_cards(self.hands[player])
  self.current = player
  true
}

///|
/// 当前玩家是否处于领出状态（可以出任意合法牌型）。
pub fn DoudizhuGame::is_leading(self : DoudizhuGame) -> Bool {
  match self.last_play {
    None => true
    Some(_) => self.last_player == self.current
  }
}

///|
/// 出牌。校验：轮次、手牌包含、牌型合法、跟牌时能压过上家。
/// 成功后推进轮次并更新炸弹计数与胜负。失败不改变状态。
pub fn DoudizhuGame::play(
  self : DoudizhuGame,
  player : Int32,
  cards : Array[Card],
) -> Bool {
  if self.winner >= 0 || self.landlord < 0 || player != self.current {
    return false
  }
  let hand = self.hands[player]
  if !contains_cards(hand, cards) {
    return false
  }
  let rules = doudizhu_rules()
  let combo : Combo = match self.last_play {
    Some(last) if self.last_player != player => {
      // 跟牌：枚举中存在同牌面且能压过的解释才合法
      let sig = format_ranks(cards)
      let mut found : Combo? = None
      for p in legal_plays(hand, last.combo, rules) {
        if format_ranks(p.cards) == sig {
          found = Some(p.combo)
          break
        }
      }
      match found {
        Some(c) => c
        None => return false
      }
    }
    _ => {
      let c = classify_with(cards, rules)
      if c.kind == Invalid {
        return false
      }
      c
    }
  }
  match remove_cards(hand, cards) {
    Some(rest) => self.hands[player] = rest
    None => return false
  }
  if combo.is_bomb() {
    self.bombs += 1
  }
  if player == self.landlord {
    self.landlord_plays += 1
  } else {
    self.farmer_plays += 1
  }
  self.last_play = Some({ cards: cards.copy(), combo, })
  self.last_player = player
  self.pass_count = 0
  if self.hands[player].length() == 0 {
    self.winner = player
  }
  self.current = (player + 1) % 3
  true
}

///|
/// 过牌。领出状态不能过牌；连续两人过牌后由上家重新领出。
pub fn DoudizhuGame::pass(self : DoudizhuGame, player : Int32) -> Bool {
  if self.winner >= 0 || player != self.current || self.is_leading() {
    return false
  }
  self.pass_count += 1
  if self.pass_count >= 2 {
    self.last_play = None
    self.pass_count = 0
  }
  self.current = (player + 1) % 3
  true
}

///|
/// 是否春天：地主获胜且农民一手未出。
pub fn DoudizhuGame::is_spring(self : DoudizhuGame) -> Bool {
  self.winner >= 0 && self.winner == self.landlord && self.farmer_plays == 0
}

///|
/// 是否反春：农民获胜且地主只出过一手。
pub fn DoudizhuGame::is_anti_spring(self : DoudizhuGame) -> Bool {
  self.winner >= 0 && self.winner != self.landlord && self.landlord_plays == 1
}

///|
/// 本局倍数：每个炸弹翻一倍，春天/反春再翻一倍。
pub fn DoudizhuGame::multiplier(self : DoudizhuGame) -> Int32 {
  let mut m = 1
  for _ in 0..<self.bombs {
    m *= 2
  }
  if self.is_spring() || self.is_anti_spring() {
    m *= 2
  }
  m
}

///|
/// 结算：返回 (地主得分, 每个农民得分)。未结束返回 (0, 0)。
pub fn DoudizhuGame::score(self : DoudizhuGame) -> (Int32, Int32) {
  if self.winner < 0 {
    return (0, 0)
  }
  let unit = self.base_score * self.multiplier()
  if self.winner == self.landlord {
    (unit * 2, -unit)
  } else {
    (-unit * 2, unit)
  }
}
