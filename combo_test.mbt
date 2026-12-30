///|
/// 基础牌型判定测试。

///|
fn kind_of(text : String) -> @moonpuke.ComboKind raise {
  @moonpuke.classify(must_parse(text)).kind
}

///|
test "basic kinds" {
  assert_eq(kind_of("3"), Single)
  assert_eq(kind_of("大王"), Single)
  assert_eq(kind_of("33"), Pair)
  assert_eq(kind_of("333"), Triple)
  assert_eq(kind_of("3334"), TripleWithSingle)
  assert_eq(kind_of("33344"), TripleWithPair)
  assert_eq(kind_of("333345"), FourWithTwoSingles)
  assert_eq(kind_of("333344"), FourWithTwoSingles)
  assert_eq(kind_of("33334455"), FourWithTwoPairs)
  assert_eq(kind_of("3333"), Bomb)
  assert_eq(kind_of("2222"), Bomb)
  assert_eq(kind_of("小王大王"), Rocket)
}

///|
test "main rank" {
  assert_eq(@moonpuke.classify(must_parse("33344")).main_rank, 3)
  assert_eq(@moonpuke.classify(must_parse("AAAKK")).main_rank, 14)
  assert_eq(@moonpuke.classify(must_parse("2222")).main_rank, 15)
  assert_true(@moonpuke.classify(must_parse("3333")).is_bomb())
  assert_true(!@moonpuke.classify(must_parse("33344")).is_bomb())
}

///|
test "invalid basics" {
  assert_eq(kind_of("34"), Invalid)
  assert_eq(kind_of("334"), Invalid)
  assert_eq(kind_of("333444"), Invalid) // 飞机下一阶段实现
  assert_eq(kind_of("34567"), Invalid) // 顺子下一阶段实现
  assert_eq(@moonpuke.classify([]).kind, Invalid)
}

///|
test "paodekuai rule differences" {
  let rules = @moonpuke.paodekuai_rules()
  assert_eq(@moonpuke.classify_with(must_parse("333"), rules).kind, Invalid)
  assert_eq(@moonpuke.classify_with(must_parse("3334"), rules).kind, Invalid)
  assert_eq(
    @moonpuke.classify_with(must_parse("33344"), rules).kind,
    TripleWithPair,
  )
  assert_eq(
    @moonpuke.classify_with(must_parse("3333456"), rules).kind,
    FourWithThree,
  )
  assert_eq(@moonpuke.classify_with(must_parse("333345"), rules).kind, Invalid)
}
