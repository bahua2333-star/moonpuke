///|
/// moonpuke CLI 演示：三款游戏核心功能一览。
/// 运行：`moon run cmd/main`

///|
fn must_parse(text : String) -> Array[@moonpuke.Card] {
  match @moonpuke.parse_cards(text) {
    Some(cards) => cards
    None => abort("演示牌面无法解析：" + text)
  }
}

///|
fn suited(text : String) -> Array[@moonpuke.Card] {
  match @moonpuke.parse_suited_cards(text) {
    Some(cards) => cards
    None => abort("演示牌面缺少花色或格式错误：" + text)
  }
}

///|
fn main {
  println(
    "moonpuke —— 中国经典扑克规则引擎（斗地主 / 跑得快 / 掼蛋）",
  )
  println("")

  // 共享牌型层：判定与压牌
  let plane = must_parse("3334445566")
  println("牌型判定 3334445566 -> " + @moonpuke.classify(plane).describe())
  let target = @moonpuke.classify(must_parse("34567"))
  println(
    "压牌比较 45678 压 34567 -> " +
    @moonpuke.beats_cards(must_parse("45678"), target).to_string(),
  )

  // 斗地主：发牌、叫地主、出牌提示、拆牌
  println("")
  println("[斗地主]")
  let game = @moonpuke.new_doudizhu(20261230, 1)
  println("玩家 0 手牌: " + @moonpuke.format_cards(game.hands[0]))
  println("底牌: " + @moonpuke.format_cards(game.bottom))
  ignore(game.call_landlord(0))
  println("地主手牌（20 张）: " + @moonpuke.format_cards(game.hands[0]))
  let hand = game.hands[0]
  let hints = @moonpuke.legal_plays(
    hand,
    @moonpuke.classify(must_parse("88")),
    @moonpuke.doudizhu_rules(),
  )
  println("上家出 88 时的提示数量: " + hints.length().to_string())
  let plan = @moonpuke.decompose(hand, @moonpuke.doudizhu_rules())
  println("地主手牌最少出牌步数: " + plan.length().to_string())
  for play in plan {
    println(
      "  " + @moonpuke.format_cards(play.cards) + "  " + play.combo.describe(),
    )
  }

  // 跑得快：牌堆口径与规则差异
  println("")
  println("[跑得快]")
  let deck15 = @moonpuke.paodekuai_deck(15)
  println("15 张玩法牌堆张数: " + deck15.length().to_string())
  println(
    "3344 按跑得快规则 -> " +
    @moonpuke.classify_with(must_parse("3344"), @moonpuke.paodekuai_rules()).describe(),
  )
  println(
    "3344 按斗地主规则 -> " +
    @moonpuke.classify(must_parse("3344")).describe(),
  )

  let game15 = @moonpuke.new_paodekuai(11, @moonpuke.default_paodekuai_config())
  match @moonpuke.tracker_for_deck(deck15) {
    Some(t) if t.record(game15.hands[0]) =>
      println(
        "记入玩家 0 的 15 张手牌后，未见牌 " +
        t.unseen_count().to_string() +
        " 张",
      )
    _ => abort("跑得快牌堆和手牌不匹配")
  }

  // 掼蛋：级牌、逢人配、贡牌与升级
  println("")
  println("[掼蛋]")
  let level = 5
  println(
    "打 5 时 55 压 AA -> " +
    @moonpuke.beats(
      @moonpuke.classify_guandan(suited("5♠5♣"), level),
      @moonpuke.classify_guandan(suited("A♠A♥"), level),
    ).to_string(),
  )
  println(
    "逢人配 5♥ 配 3333 -> " +
    @moonpuke.classify_guandan(suited("3♠3♥3♣3♦5♥"), level).describe(),
  )
  let match_ = @moonpuke.new_guandan_match()
  let (team, steps_up) = match_.apply_round([0, 2, 1, 3])
  println(
    "首局 0 队双下：队伍 " +
    team.to_string() +
    " 升 " +
    steps_up.to_string() +
    " 级，当前打 " +
    @moonpuke.rank_label(match_.current_level()),
  )
  // 截取四家的部分手牌，演示双下后的进贡方向。
  let hands = [
    suited("3♠4♠5♠6♠7♠8♠9♠"),
    suited("3♣4♣5♣6♣7♣8♣"),
    suited("3♥4♥5♥6♥7♥8♥"),
    suited("大王3♦4♦5♦6♦7♦"),
  ]
  let tribute_plan = @moonpuke.guandan_tribute_plan(
    [0, 2, 1, 3],
    hands,
    match_.current_level(),
  )
  for tribute in tribute_plan.tributes {
    println(
      "贡牌：玩家 " +
      tribute.from_player.to_string() +
      " 贡 " +
      tribute.card.label() +
      " 给玩家 " +
      tribute.to_player.to_string(),
    )
  }
  println("本局先出：玩家 " + tribute_plan.leader.to_string())

  // 记牌器
  println("")
  println("[记牌器]")
  match @moonpuke.tracker_from(1, hand) {
    Some(tracker) => {
      println(
        "地主手牌已记入，未见牌 " +
        tracker.unseen_count().to_string() +
        " 张",
      )
      println(tracker.summary())
    }
    None => abort("记牌失败")
  }
}
