///|
/// 跑得快对局状态机。地方规则差异大，本库采用以下口径并可配置：
/// - 15 张：去掉大小王、3 张 A（留 A♠）、3 张 2（留 2♠）、1 张 K，
///   共 45 张；16 张：去掉大小王、3 张 A、1 张 2，共 48 张。
/// - 持 ♠3 者先出，首出必须包含 ♠3（可关）。
/// - 牌型：三带对、四带三、连对 2 对起（见 paodekuai_rules）。
/// - 必管（可关）：手里有能压过的牌时不许过牌。
/// - 计分：输家按剩余张数扣分、赢家得其总和；每个炸弹向另两家
///   各收 bomb_bonus 分（默认 10）。

///|
/// 跑得快配置。
#derive(Debug, Eq)
pub(all) struct PaodekuaiConfig {
  /// 每家张数：15 或 16。
  hand_size : Int32
  /// 是否必管。
  must_follow : Bool
  /// 首出是否必须包含 ♠3。
  first_must_include_spade3 : Bool
  /// 每个炸弹向每家收取的奖励分。
  bomb_bonus : Int32
}

///|
/// 默认配置：15 张、必管、首出带 ♠3、炸弹奖励 10 分。
pub fn default_paodekuai_config() -> PaodekuaiConfig {
  {
    hand_size: 15,
    must_follow: true,
    first_must_include_spade3: true,
    bomb_bonus: 10,
  }
}

///|
/// 跑得快牌堆（按上述口径去牌）。
pub fn paodekuai_deck(hand_size : Int32) -> Array[Card] {
  let removed : Array[Card] = [
    small_joker(),
    big_joker(),
    { rank: 14, suit: 1, },
    { rank: 14, suit: 2, },
    { rank: 14, suit: 3, },
  ]
  if hand_size == 15 {
    removed.push({ rank: 15, suit: 1, })
    removed.push({ rank: 15, suit: 2, })
    removed.push({ rank: 15, suit: 3, })
    removed.push({ rank: 13, suit: 3, })
  } else {
    removed.push({ rank: 15, suit: 3, })
  }
  match remove_cards(single_deck(), removed) {
    Some(deck) => deck
    None => []
  }
}

///|
/// 一局跑得快的状态。玩家编号 0、1、2。
#derive(Debug)
pub(all) struct PaodekuaiGame {
  mut hands : Array[Array[Card]]
  mut config : PaodekuaiConfig
  mut current : Int32
  mut last_play : Play?
  mut last_player : Int32
  mut pass_count : Int32
  /// 每家已出的炸弹数。
  mut bombs_by_player : Array[Int32]
  /// 是否已完成首出（♠3 规则）。
  mut first_play_done : Bool
  mut winner : Int32
}

///|
/// 开新局：种子洗牌发牌，持 ♠3 者先出。
pub fn new_paodekuai(seed : Int32, config : PaodekuaiConfig) -> PaodekuaiGame {
  let deck = shuffled(paodekuai_deck(config.hand_size), seed)
  let hands : Array[Array[Card]] = [[], [], []]
  for i in 0..<deck.length() {
    hands[i % 3].push(deck[i])
  }
  let mut first = 0
  for p in 0..<3 {
    sort_cards(hands[p])
    if contains_cards(hands[p], [{ rank: 3, suit: 0, }]) {
      first = p
    }
  }
  {
    hands,
    config,
    current: first,
    last_play: None,
    last_player: -1,
    pass_count: 0,
    bombs_by_player: [0, 0, 0],
    first_play_done: false,
    winner: -1,
  }
}

///|
/// 当前玩家是否处于领出状态。
pub fn PaodekuaiGame::is_leading(self : PaodekuaiGame) -> Bool {
  match self.last_play {
    None => true
    Some(_) => self.last_player == self.current
  }
}

///|
/// 出牌。校验轮次、手牌、牌型（跑得快规则）、跟牌压过上家、
/// 首出包含 ♠3。失败不改变状态。
pub fn PaodekuaiGame::play(
  self : PaodekuaiGame,
  player : Int32,
  cards : Array[Card],
) -> Bool {
  if self.winner >= 0 || player != self.current {
    return false
  }
  let hand = self.hands[player]
  if !contains_cards(hand, cards) {
    return false
  }
  if !self.first_play_done &&
    self.config.first_must_include_spade3 &&
    !contains_cards(cards, [{ rank: 3, suit: 0, }]) {
    return false
  }
  let rules = paodekuai_rules()
  let combo : Combo = match self.last_play {
    Some(last) if self.last_player != player => {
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
    self.bombs_by_player[player] += 1
  }
  self.first_play_done = true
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
/// 过牌。必管开启且手里有能压过的牌时不许过。
pub fn PaodekuaiGame::pass(self : PaodekuaiGame, player : Int32) -> Bool {
  if self.winner >= 0 || player != self.current || self.is_leading() {
    return false
  }
  if self.config.must_follow {
    match self.last_play {
      Some(last) =>
        if has_beating_play(self.hands[player], last.combo, paodekuai_rules()) {
          return false
        }
      None => ()
    }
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
/// 结算三家得分：输家扣剩余张数，赢家得总和；
/// 炸弹奖励按每个炸弹向另两家各收 bomb_bonus 分结算。
/// 未结束时只结算炸弹奖励部分（剩余张数部分为 0）。
pub fn PaodekuaiGame::score(self : PaodekuaiGame) -> Array[Int32] {
  let scores = [0, 0, 0]
  if self.winner >= 0 {
    for p in 0..<3 {
      if p != self.winner {
        scores[p] -= self.hands[p].length()
        scores[self.winner] += self.hands[p].length()
      }
    }
  }
  for p in 0..<3 {
    let bonus = self.bombs_by_player[p] * self.config.bomb_bonus
    if bonus > 0 {
      for q in 0..<3 {
        if q != p {
          scores[q] -= bonus
          scores[p] += bonus
        }
      }
    }
  }
  scores
}
