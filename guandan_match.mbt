///|
/// 掼蛋整场对局：升级计分、过 A、贡牌/还贡/抗贡。
///
/// 规则口径（竞技掼蛋通用规则）：
/// - 四人两队，玩家 0、2 一队，1、3 一队；级数从 2 打到 A。
/// - 每局按出完顺序升级：头游+二游同队（双下）升 3 级，
///   头游+三游同队（单下）升 2 级，头游+末游同队（平局）升 1 级。
/// - 打 A 时必须双下或单下才算过 A 获胜；平局不升级并记一次失败，
///   累计三次失败降回 2 重新打。
/// - 贡牌：末游向头游进贡最大的一张牌（逢人配除外），
///   头游还贡一张 10 以下的牌；双下时三游另向二游进贡。
///   贡牌方持有双大王（双下时两人合计）可抗贡，免贡且头游先出；
///   正常贡牌后由末游先出。

///|
/// 玩家所属队伍：0、2 为 0 队，1、3 为 1 队。
pub fn guandan_team(player : Int32) -> Int32 {
  player % 2
}

///|
/// 级数序列的下一步：2(15) → 3 → 4 → … → K(13) → A(14)。
/// 已在 A 时返回 A 本身（是否过 A 由 apply_round 判定）。
pub fn guandan_next_level(level : Int32) -> Int32 {
  if level == 15 {
    3
  } else if level >= 14 {
    14
  } else {
    level + 1
  }
}

///|
/// 从某级数连升 steps 级后的级数（封顶 A）。
pub fn guandan_advance(level : Int32, steps : Int32) -> Int32 {
  let mut current = level
  for _ in 0..<steps {
    current = guandan_next_level(current)
  }
  current
}

///|
/// 一局的结果判定：order 为出完顺序（头游、二游、三游、末游的
/// 玩家编号）。返回 (获胜队伍, 升级级数 1/2/3)。
pub fn guandan_round_result(order : Array[Int32]) -> (Int32, Int32) {
  let team = guandan_team(order[0])
  if guandan_team(order[1]) == team {
    (team, 3)
  } else if guandan_team(order[2]) == team {
    (team, 2)
  } else {
    (team, 1)
  }
}

///|
/// 掼蛋整场状态：两队当前级数、打 A 失败次数、胜者。
#derive(Debug)
pub(all) struct GuandanMatch {
  /// 两队当前打的级数（rank 编码，15=2，14=A）。
  mut levels : Array[Int32]
  /// 两队打 A 累计失败次数，三次降回 2。
  mut a_failures : Array[Int32]
  /// 已完成的局数。
  mut rounds : Int32
  /// 整场胜者队伍，未结束为 -1。
  mut winner : Int32
  /// 上一局出完顺序，贡牌判定用；首局为空。
  mut last_order : Array[Int32]
}

///|
/// 开新场：两队都从 2 打起。
pub fn new_guandan_match() -> GuandanMatch {
  {
    levels: [15, 15],
    a_failures: [0, 0],
    rounds: 0,
    winner: -1,
    last_order: [],
  }
}

///|
/// 当前该打的级数：上一局获胜队打自己的级数（首局打 2）。
/// 贡牌阶段的级牌以此为准。
pub fn GuandanMatch::current_level(self : GuandanMatch) -> Int32 {
  if self.last_order.length() == 0 {
    15
  } else {
    self.levels[guandan_team(self.last_order[0])]
  }
}

///|
/// 结算一局：按出完顺序给获胜队升级，处理过 A 与三次失败降级。
/// 返回 (获胜队伍, 升级级数)；整场已结束或 order 不合法返回 (-1, 0)。
pub fn GuandanMatch::apply_round(
  self : GuandanMatch,
  order : Array[Int32],
) -> (Int32, Int32) {
  if self.winner >= 0 || order.length() != 4 {
    return (-1, 0)
  }
  let seen : Array[Bool] = Array::make(4, false)
  for p in order {
    if p < 0 || p > 3 || seen[p] {
      return (-1, 0)
    }
    seen[p] = true
  }
  let (team, steps) = guandan_round_result(order)
  self.rounds += 1
  self.last_order = order.copy()
  if self.levels[team] == 14 {
    // 打 A：双下/单下过 A 获胜；平局记失败，三次降回 2
    if steps >= 2 {
      self.winner = team
    } else {
      self.a_failures[team] += 1
      if self.a_failures[team] >= 3 {
        self.levels[team] = 15
        self.a_failures[team] = 0
      }
    }
  } else {
    self.levels[team] = guandan_advance(self.levels[team], steps)
  }
  (team, steps)
}

///|
/// 贡牌安排：一笔进贡（谁贡给谁、贡哪张）。
#derive(Debug)
pub(all) struct Tribute {
  from_player : Int32
  to_player : Int32
  card : Card
}

///|
/// 一局开局前的贡牌计划。`resisted` 为抗贡（免贡）；
/// `leader` 为本局先出牌的玩家（抗贡时头游先出，否则末游先出）。
#derive(Debug)
pub(all) struct TributePlan {
  tributes : Array[Tribute]
  resisted : Bool
  leader : Int32
}

///|
/// 应贡的牌：手牌中最大的一张（逢人配除外，级牌大小按当前级数计）。
pub fn guandan_tribute_card(hand : Array[Card], level : Int32) -> Card? {
  let mut best : Card? = None
  let mut best_value = -1
  for c in hand {
    if !is_wild(c, level) {
      let value = guandan_value(c.rank, level)
      if value > best_value {
        best_value = value
        best = Some(c)
      }
    }
  }
  best
}

///|
/// 还贡牌是否合法：点数在 10 以下且不是逢人配。
pub fn guandan_valid_return(card : Card, level : Int32) -> Bool {
  card.rank <= 10 && !is_wild(card, level)
}

///|
/// 建议的还贡牌：手牌中 10 以下最大的一张（尽量不拆大牌结构时
/// 可由调用方自选，只要 guandan_valid_return 成立）。
pub fn guandan_return_card(hand : Array[Card], level : Int32) -> Card? {
  let mut best : Card? = None
  for c in hand {
    if guandan_valid_return(c, level) {
      match best {
        None => best = Some(c)
        Some(current) => if c.rank > current.rank { best = Some(c) }
      }
    }
  }
  best
}

///|
/// 按上一局顺序与四家新发的手牌生成贡牌计划。
/// order 为上一局出完顺序，hands 为本局四家手牌，
/// level 为本局级数。首局（order 为空）无贡，由玩家 0 先出。
pub fn guandan_tribute_plan(
  order : Array[Int32],
  hands : Array[Array[Card]],
  level : Int32,
) -> TributePlan {
  if order.length() != 4 {
    return { tributes: [], resisted: false, leader: 0, }
  }
  let (_, steps) = guandan_round_result(order)
  // 贡牌方：末游必贡；双下时三游也贡
  let givers = if steps == 3 { [order[3], order[2]] } else { [order[3]] }
  let receivers = if steps == 3 { [order[0], order[1]] } else { [order[0]] }
  // 抗贡：贡牌方合计持有双大王
  let mut big_jokers = 0
  for giver in givers {
    for c in hands[giver] {
      if c.rank == RANK_BIG_JOKER {
        big_jokers += 1
      }
    }
  }
  if big_jokers >= 2 {
    return { tributes: [], resisted: true, leader: order[0], }
  }
  let tributes : Array[Tribute] = []
  for i in 0..<givers.length() {
    match guandan_tribute_card(hands[givers[i]], level) {
      Some(card) =>
        tributes.push({ from_player: givers[i], to_player: receivers[i], card, })
      None => ()
    }
  }
  { tributes, resisted: false, leader: order[3], }
}

///|
/// 执行一笔贡牌交换：贡牌方交出贡牌、收牌方还回 return_card。
/// 直接修改 hands；任一牌不在对应手牌中返回 false 且不改变状态。
pub fn guandan_apply_tribute(
  hands : Array[Array[Card]],
  tribute : Tribute,
  return_card : Card,
  level : Int32,
) -> Bool {
  if !guandan_valid_return(return_card, level) {
    return false
  }
  match
    (
      remove_cards(hands[tribute.from_player], [tribute.card]),
      remove_cards(hands[tribute.to_player], [return_card]),
    ) {
    (Some(giver_rest), Some(receiver_rest)) => {
      giver_rest.push(return_card)
      receiver_rest.push(tribute.card)
      sort_cards(giver_rest)
      sort_cards(receiver_rest)
      hands[tribute.from_player] = giver_rest
      hands[tribute.to_player] = receiver_rest
      true
    }
    _ => false
  }
}
