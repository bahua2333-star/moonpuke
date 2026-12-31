///|
/// 斗地主状态机测试。

///|
fn make_game(
  h0 : String,
  h1 : String,
  h2 : String,
  landlord : Int32,
) -> @moonpuke.DoudizhuGame raise {
  {
    hands: [must_parse(h0), must_parse(h1), must_parse(h2)],
    bottom: [],
    landlord,
    current: landlord,
    last_play: None,
    last_player: -1,
    pass_count: 0,
    bombs: 0,
    landlord_plays: 0,
    farmer_plays: 0,
    winner: -1,
    base_score: 100,
  }
}

///|
test "deal and call landlord" {
  let game = @moonpuke.new_doudizhu(7, 100)
  assert_eq(game.hands[0].length(), 17)
  assert_eq(game.hands[1].length(), 17)
  assert_eq(game.hands[2].length(), 17)
  assert_eq(game.bottom.length(), 3)
  assert_true(game.call_landlord(1))
  assert_eq(game.hands[1].length(), 20)
  assert_eq(game.current, 1)
  assert_true(!game.call_landlord(0)) // 不能重复定地主
}

///|
test "play flow and pass rotation" {
  let game = make_game("345", "456", "567", 0)
  assert_true(!game.pass(0)) // 领出不能过
  assert_true(game.play(0, must_parse("3")))
  assert_true(!game.play(1, must_parse("3"))) // 手里没有 3
  assert_true(game.play(1, must_parse("4")))
  assert_true(game.pass(2))
  assert_true(game.pass(0)) // 两人过牌，领出权回玩家 1
  assert_eq(game.current, 1)
  assert_true(game.is_leading())
  assert_true(!game.play(1, must_parse("56"))) // 56 不是合法牌型
  assert_true(game.play(1, must_parse("5♥")))
}

///|
test "follow must beat" {
  let game = make_game("39", "44", "55", 0)
  assert_true(game.play(0, must_parse("3")))
  assert_true(!game.play(1, must_parse("44"))) // 对子压不了单张
  assert_true(game.play(1, must_parse("4")))
}

///|
test "bomb counting and spring score" {
  // 地主一手炸弹出完，农民未出牌：春天，倍数 = 炸弹2 × 春天2 = 4
  let game = make_game("3333", "456", "789", 0)
  assert_true(game.play(0, must_parse("3333")))
  assert_eq(game.winner, 0)
  assert_true(game.is_spring())
  assert_eq(game.multiplier(), 4)
  let (landlord_score, farmer_score) = game.score()
  assert_eq(landlord_score, 800)
  assert_eq(farmer_score, -400)
}

///|
test "anti spring score" {
  // 地主只出一手，农民出完：反春
  let game = make_game("345", "3333", "789", 0)
  assert_true(game.play(0, must_parse("3")))
  assert_true(game.play(1, must_parse("3333")))
  assert_eq(game.winner, 1)
  assert_true(game.is_anti_spring())
  let (landlord_score, farmer_score) = game.score()
  assert_eq(landlord_score, -800)
  assert_eq(farmer_score, 400)
}

///|
test "plane ambiguity accepted when following" {
  // 上家飞机带单主点 5（333444555+678），玩家出 444555666777：
  // 规范解释是四链飞机，但三链飞机带单（444555666+777）的解释能压过
  let target = @moonpuke.classify(must_parse("333444555678"))
  let mine = must_parse("444555666777")
  assert_true(@moonpuke.beats_cards(mine, target))
  let hints = @moonpuke.legal_plays(mine, target, @moonpuke.doudizhu_rules())
  assert_true(play_signatures(hints).contains("444555666777"))
  let game = make_game("3334445556789", "444555666777", "3", 0)
  assert_true(game.play(0, must_parse("333444555678")))
  assert_true(game.play(1, must_parse("444555666777")))
  assert_eq(game.winner, 1)
}

///|
test "following requires all cards, even if a bomb subset wins" {
  let target = @moonpuke.classify(must_parse("333444555678"))
  let mine = must_parse("9999AAKKQQJJ")
  assert_true(!@moonpuke.beats_cards(mine, target))
  let game = make_game("3334445556789", "9999AAKKQQJJ", "2", 0)
  assert_true(game.play(0, must_parse("333444555678")))
  assert_true(!game.play(1, mine))
  assert_eq(game.current, 1)
  assert_eq(game.hands[1].length(), 12)
}
