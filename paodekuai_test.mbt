///|
/// 跑得快测试。

///|
test "paodekuai decks" {
  assert_eq(@moonpuke.paodekuai_deck(15).length(), 45)
  assert_eq(@moonpuke.paodekuai_deck(16).length(), 48)
  let counts = @moonpuke.rank_counts(@moonpuke.paodekuai_deck(15))
  assert_eq(counts[14], 1) // 只留一张 A
  assert_eq(counts[15], 1) // 只留一张 2
  assert_eq(counts[16], 0)
  assert_eq(counts[17], 0)
}

///|
test "deal and spade3 first" {
  let game = @moonpuke.new_paodekuai(11, @moonpuke.default_paodekuai_config())
  for p in 0..<3 {
    assert_eq(game.hands[p].length(), 15)
  }
  assert_true(
    @moonpuke.contains_cards(game.hands[game.current], must_parse("3♠")),
  )
}

///|
fn make_paodekuai(
  h0 : String,
  h1 : String,
  h2 : String,
  must_follow : Bool,
) -> @moonpuke.PaodekuaiGame raise {
  {
    hands: [must_parse(h0), must_parse(h1), must_parse(h2)],
    config: {
      hand_size: 15,
      must_follow,
      first_must_include_spade3: true,
      bomb_bonus: 10,
    },
    current: 0,
    last_play: None,
    last_player: -1,
    pass_count: 0,
    bombs_by_player: [0, 0, 0],
    first_play_done: false,
    winner: -1,
  }
}

///|
test "first play must include spade3" {
  let game = make_paodekuai("3♠45", "678", "910J", true)
  assert_true(!game.play(0, must_parse("4")))
  assert_true(game.play(0, must_parse("3♠")))
}

///|
test "must follow rule" {
  let game = make_paodekuai("3♠9", "45", "67", true)
  assert_true(game.play(0, must_parse("3♠")))
  assert_true(!game.pass(1)) // 手里有 4、5 能管，必须管
  assert_true(game.play(1, must_parse("4")))
  // 关闭必管则可过
  let game2 = make_paodekuai("3♠9", "45", "67", false)
  assert_true(game2.play(0, must_parse("3♠")))
  assert_true(game2.pass(1))
}

///|
test "paodekuai combos in game" {
  // 三带对合法，三带一不合法
  let game = make_paodekuai("3♠3♥3♣44", "56789", "10JQKA", false)
  assert_true(!game.play(0, must_parse("3334")))
  assert_true(game.play(0, must_parse("3334♠4♥")))
  assert_eq(game.winner, 0)
}

///|
test "paodekuai score" {
  let game = make_paodekuai("3♠3♥3♣3♦", "45678", "910", false)
  // 首出带 ♠3 的炸弹并出完：赢家得剩余张数 5+2，炸弹奖励每家 10
  assert_true(game.play(0, must_parse("3333")))
  assert_eq(game.winner, 0)
  let scores = game.score()
  assert_eq(scores[0], 7 + 20)
  assert_eq(scores[1], -5 - 10)
  assert_eq(scores[2], -2 - 10)
}
