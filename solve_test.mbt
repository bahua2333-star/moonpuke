///|
/// 拆牌最小步数测试。

///|
test "min steps basics" {
  let rules = @moonpuke.doudizhu_rules()
  assert_eq(@moonpuke.min_steps([], rules), 0)
  assert_eq(@moonpuke.min_steps(must_parse("3"), rules), 1)
  assert_eq(@moonpuke.min_steps(must_parse("34567"), rules), 1)
  assert_eq(@moonpuke.min_steps(must_parse("33344456"), rules), 1)
  assert_eq(@moonpuke.min_steps(must_parse("34"), rules), 2)
  assert_eq(@moonpuke.min_steps(must_parse("3344"), rules), 2)
  assert_eq(@moonpuke.min_steps(must_parse("小王大王"), rules), 1)
}

///|
test "min steps finds plane over triples" {
  let rules = @moonpuke.doudizhu_rules()
  // 333444555666 一手飞机，而不是四手三张
  assert_eq(@moonpuke.min_steps(must_parse("333444555666"), rules), 1)
  // 3344556677 是五连对一手；334455667 连对 + 单张两手
  assert_eq(@moonpuke.min_steps(must_parse("3344556677"), rules), 1)
  assert_eq(@moonpuke.min_steps(must_parse("334455667"), rules), 2)
  // 炸弹拆开带牌更优：3333 44 55 -> 四带两对一手
  assert_eq(@moonpuke.min_steps(must_parse("33334455"), rules), 1)
}

///|
test "decompose covers hand exactly" {
  let rules = @moonpuke.doudizhu_rules()
  let hand = must_parse("3344556677883小王大王")
  let parts = @moonpuke.decompose(hand, rules)
  assert_eq(parts.length(), @moonpuke.min_steps(hand, rules))
  let mut total = 0
  for p in parts {
    total += p.cards.length()
    assert_true(p.combo.kind != Invalid)
  }
  assert_eq(total, hand.length())
}

///|
test "min steps full hand" {
  let rules = @moonpuke.doudizhu_rules()
  let hand = must_parse("345678910JQKA222小王大王")
  let steps = @moonpuke.min_steps(hand, rules)
  // 顺子 345678910JQKA + 222 + 王炸 = 3 手
  assert_eq(steps, 3)
}
