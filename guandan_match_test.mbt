///|
/// 掼蛋整场测试：升级、过 A、贡牌/还贡/抗贡。

///|
test "guandan round result" {
  // 头游 0、二游 2 同队：双下升 3
  let (team, steps) = @moonpuke.guandan_round_result([0, 2, 1, 3])
  assert_eq(team, 0)
  assert_eq(steps, 3)
  // 头游 1、三游 3 同队：单下升 2
  let (team2, steps2) = @moonpuke.guandan_round_result([1, 0, 3, 2])
  assert_eq(team2, 1)
  assert_eq(steps2, 2)
  // 头游 0、末游 2 同队：平局升 1
  let (_, steps3) = @moonpuke.guandan_round_result([0, 1, 3, 2])
  assert_eq(steps3, 1)
}

///|
test "guandan level advance" {
  assert_eq(@moonpuke.guandan_next_level(15), 3) // 2 的下一级是 3
  assert_eq(@moonpuke.guandan_next_level(13), 14) // K -> A
  assert_eq(@moonpuke.guandan_next_level(14), 14) // A 封顶
  assert_eq(@moonpuke.guandan_advance(15, 3), 5) // 2 双下升到 5
  assert_eq(@moonpuke.guandan_advance(12, 3), 14) // Q 升 3 封顶 A
}

///|
test "guandan match progression and passing A" {
  let match_ = @moonpuke.new_guandan_match()
  assert_eq(match_.current_level(), 15)
  // 0 队双下：2 -> 5
  let (team, steps) = match_.apply_round([0, 2, 1, 3])
  assert_eq(team, 0)
  assert_eq(steps, 3)
  assert_eq(match_.levels[0], 5)
  assert_eq(match_.current_level(), 5)
  // 1 队单下：2 -> 4
  ignore(match_.apply_round([1, 0, 3, 2]))
  assert_eq(match_.levels[1], 4)
  // 把 0 队推到 A 再平局：不升级、记失败
  match_.levels[0] = 14
  ignore(match_.apply_round([0, 1, 3, 2]))
  assert_eq(match_.levels[0], 14)
  assert_eq(match_.a_failures[0], 1)
  assert_eq(match_.winner, -1)
  // 打 A 单下：过 A 获胜
  ignore(match_.apply_round([2, 1, 0, 3]))
  assert_eq(match_.winner, 0)
  // 整场结束后再结算被拒绝
  let (team_after, _) = match_.apply_round([0, 2, 1, 3])
  assert_eq(team_after, -1)
}

///|
test "guandan three A failures drop back to 2" {
  let match_ = @moonpuke.new_guandan_match()
  match_.levels[1] = 14
  for _ in 0..<3 {
    ignore(match_.apply_round([1, 0, 2, 3])) // 1 队头游、末游平局
  }
  assert_eq(match_.levels[1], 15)
  assert_eq(match_.a_failures[1], 0)
}

///|
test "guandan tribute card excludes wild" {
  // 打 5：红桃 5 是逢人配不能贡，最大的是大王
  let hand = must_parse("大王♥5A♠K♦")
  match @moonpuke.guandan_tribute_card(hand, 5) {
    Some(card) => assert_eq(card.rank, @moonpuke.RANK_BIG_JOKER)
    None => fail("should have a tribute card")
  }
  // 没有王时贡 2；2 大于级牌
  let hand2 = must_parse("2♠5♥A♦")
  match @moonpuke.guandan_tribute_card(hand2, 5) {
    Some(card) => assert_eq(card.rank, 15)
    None => fail("should have a tribute card")
  }
  // 还贡必须 10 以下
  assert_true(@moonpuke.guandan_valid_return(must_parse("10♠")[0], 5))
  assert_true(!@moonpuke.guandan_valid_return(must_parse("J♠")[0], 5))
  match @moonpuke.guandan_return_card(must_parse("大王A♠9♣7♣"), 5) {
    Some(card) => assert_eq(card.rank, 9)
    None => fail("should have a return card")
  }
}

///|
test "guandan tribute plan single double and resist" {
  // 上局 0 头游、1 二游、3 三游、2 末游（单下）：只有末游 2 贡头游 0
  let hands = [
    must_parse("345678"),
    must_parse("345678"),
    must_parse("大王34567"),
    must_parse("345678"),
  ]
  let plan = @moonpuke.guandan_tribute_plan([0, 1, 3, 2], hands, 5)
  assert_eq(plan.tributes.length(), 1)
  assert_eq(plan.tributes[0].from_player, 2)
  assert_eq(plan.tributes[0].to_player, 0)
  assert_eq(plan.tributes[0].card.rank, @moonpuke.RANK_BIG_JOKER)
  assert_eq(plan.leader, 2) // 末游先出
  assert_true(!plan.resisted)
  // 双下：末游、三游各贡一笔
  let plan2 = @moonpuke.guandan_tribute_plan([0, 2, 1, 3], hands, 5)
  assert_eq(plan2.tributes.length(), 2)
  assert_eq(plan2.tributes[0].from_player, 3)
  assert_eq(plan2.tributes[1].from_player, 1)
  // 抗贡：末游双大王，免贡且头游先出
  let hands_resist = [
    must_parse("345678"),
    must_parse("345678"),
    must_parse("大王大王3456"),
    must_parse("345678"),
  ]
  let plan3 = @moonpuke.guandan_tribute_plan([0, 1, 3, 2], hands_resist, 5)
  assert_true(plan3.resisted)
  assert_eq(plan3.tributes.length(), 0)
  assert_eq(plan3.leader, 0)
}

///|
test "guandan apply tribute swap" {
  let hands = [
    must_parse("3456789"),
    must_parse("345678"),
    must_parse("大王34567"),
    must_parse("345678"),
  ]
  let plan = @moonpuke.guandan_tribute_plan([0, 1, 3, 2], hands, 5)
  let tribute = plan.tributes[0]
  // 还贡 J 不合法，被拒绝且手牌不变
  assert_true(
    !@moonpuke.guandan_apply_tribute(hands, tribute, must_parse("J♠")[0], 5),
  )
  // 还贡 9 合法：头游得到大王，末游得到 9
  assert_true(
    @moonpuke.guandan_apply_tribute(hands, tribute, must_parse("9♣")[0], 5),
  )
  assert_true(@moonpuke.contains_cards(hands[0], must_parse("大王")))
  assert_true(@moonpuke.contains_cards(hands[2], must_parse("9♣")))
  assert_eq(hands[0].length(), 7)
  assert_eq(hands[2].length(), 6)
}
