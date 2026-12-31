///|
/// 掼蛋牌型判定测试（级牌默认打 5）。

///|
fn gkind(text : String, level : Int32) -> @moonpuke.ComboKind raise {
  @moonpuke.classify_guandan(must_parse(text), level).kind
}

///|
test "guandan basic kinds" {
  assert_eq(gkind("3", 5), Single)
  assert_eq(gkind("33", 5), Pair)
  assert_eq(gkind("333", 5), Triple)
  assert_eq(gkind("33344", 5), TripleWithPair)
  assert_eq(gkind("34567", 5), Straight)
  assert_eq(gkind("334455", 5), PairChain)
  assert_eq(gkind("333444", 5), Plane)
  assert_eq(gkind("3333", 5), Bomb)
  assert_eq(gkind("33333333", 5), Bomb)
  assert_eq(gkind("小王小王大王大王", 5), Bomb) // 四大天王
  assert_eq(
    @moonpuke.classify_guandan(must_parse("小王小王大王大王"), 5).bomb_tier,
    7,
  )
}

///|
test "guandan low sequences" {
  // A2345 最小顺子，主点 5；10JQKA 最大
  let low = @moonpuke.classify_guandan(must_parse("A2345"), 7)
  assert_eq(low.kind, Straight)
  assert_eq(low.main_rank, 5)
  let high = @moonpuke.classify_guandan(must_parse("10JQKA"), 7)
  assert_eq(high.main_rank, 14)
  assert_true(@moonpuke.beats(high, low))
  // AA2233 最小三连对，AAA222 最小钢板
  assert_eq(gkind("AA2233", 7), PairChain)
  let lowest = @moonpuke.classify_guandan(must_parse("AAA222"), 7)
  let middle = @moonpuke.classify_guandan(must_parse("333444"), 7)
  let highest = @moonpuke.classify_guandan(must_parse("KKKAAA"), 7)
  assert_eq(lowest.kind, Plane)
  assert_true(@moonpuke.beats(middle, lowest))
  assert_true(@moonpuke.beats(highest, middle))
  assert_true(!@moonpuke.beats(lowest, highest))
  assert_eq(gkind("JQKA2", 7), Invalid)
}

///|
test "guandan level card value" {
  // 打 5 时：2 > 级牌 5 > A
  let pair5 = @moonpuke.classify_guandan(must_parse("55"), 5)
  let pair_a = @moonpuke.classify_guandan(must_parse("AA"), 5)
  let pair2 = @moonpuke.classify_guandan(must_parse("22"), 5)
  assert_true(@moonpuke.beats(pair5, pair_a))
  assert_true(@moonpuke.beats(pair2, pair5))
  // 打 A 时 A 是级牌，大于 K、小于 2
  let pair_a_level = @moonpuke.classify_guandan(must_parse("AA"), 14)
  assert_true(
    @moonpuke.beats(
      pair_a_level,
      @moonpuke.classify_guandan(must_parse("KK"), 14),
    ),
  )
  assert_true(@moonpuke.beats(pair2, pair_a_level))
}

///|
test "guandan bomb tiers and straight flush" {
  // 4 张 < 5 张 < 同花顺 < 6 张 < 四大天王
  let bomb4 = @moonpuke.classify_guandan(must_parse("3333"), 7)
  let bomb5 = @moonpuke.classify_guandan(must_parse("33333"), 7)
  let flush = @moonpuke.classify_guandan(must_parse("3♠4♠5♠6♠7♠"), 9)
  let bomb6 = @moonpuke.classify_guandan(must_parse("333333"), 7)
  let kings = @moonpuke.classify_guandan(
    must_parse("小王小王大王大王"),
    7,
  )
  assert_eq(flush.kind, StraightFlush)
  assert_true(@moonpuke.beats(bomb5, bomb4))
  assert_true(@moonpuke.beats(flush, bomb5))
  assert_true(@moonpuke.beats(bomb6, flush))
  assert_true(@moonpuke.beats(kings, bomb6))
  // 同花顺之间比主点
  let flush_high = @moonpuke.classify_guandan(
    must_parse("10♥J♥Q♥K♥A♥"),
    7,
  )
  assert_true(@moonpuke.beats(flush_high, flush))
}

///|
test "wild card substitution" {
  // 打 5，5♥ 是逢人配：3456 + 逢人配可配成顺子（配 7 或配 2 成 A2345 需 A）
  assert_eq(gkind("34565♥", 5), Straight)
  // 333 + 逢人配 = 四张炸弹（配 3）或三带二需对子不成
  let combo = @moonpuke.classify_guandan(must_parse("3335♥"), 5)
  assert_eq(combo.kind, Bomb)
  // 逢人配配同花顺：3♠4♠5♠6♠ + 逢人配（打 9，9♥）配 7♠
  let flush = @moonpuke.classify_guandan(must_parse("3♠4♠5♠6♠9♥"), 9)
  assert_eq(flush.kind, StraightFlush)
  // 两张逢人配：33 + 双逢人配 = 四张炸弹
  let combo2 = @moonpuke.classify_guandan(must_parse("335♥5♥"), 5)
  assert_eq(combo2.kind, Bomb)
  // 逢人配不能配王：小王 + 逢人配不是对子，但可作单张解释不存在（2 张必须成对）
  assert_eq(gkind("小王5♥", 5), Invalid)
}

///|
test "guandan beats with wild" {
  // 目标顺子 34567，手牌 4568+逢人配（打 9）可配 7 成 45678 压过
  let target = @moonpuke.classify_guandan(must_parse("34567"), 9)
  assert_true(@moonpuke.guandan_beats(must_parse("45689♥"), target, 9))
  assert_true(!@moonpuke.guandan_beats(must_parse("34569♥"), target, 9))
}

///|
test "guandan rejects impossible wildcard counts" {
  assert_eq(gkind("5♥5♥5♥", 5), Invalid)
  assert_eq(gkind("3", 2), Invalid)
}
