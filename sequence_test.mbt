///|
/// 序列牌型与压牌比较测试。

///|
test "straights" {
  assert_eq(kind_of("34567"), Straight)
  assert_eq(kind_of("10JQKA"), Straight)
  assert_eq(kind_of("3456789"), Straight)
  assert_eq(@moonpuke.classify(must_parse("10JQKA")).main_rank, 14)
  // 2 与王不能进顺子；JQKA2 不是顺子
  assert_eq(kind_of("JQKA2"), Invalid)
  assert_eq(kind_of("3456"), Invalid) // 不足 5 张
  assert_eq(kind_of("34568"), Invalid) // 不连续
  assert_eq(kind_of("334567"), Invalid) // 有对子
}

///|
test "pair chains" {
  assert_eq(kind_of("334455"), PairChain)
  assert_eq(kind_of("JJQQKKAA"), PairChain)
  assert_eq(@moonpuke.classify(must_parse("334455")).chain, 3)
  assert_eq(kind_of("3344"), Invalid) // 斗地主连对至少 3 对
  assert_eq(kind_of("KKAA22"), Invalid) // 2 不能进连对
  // 跑得快连对 2 对起
  assert_eq(
    @moonpuke.classify_with(must_parse("3344"), @moonpuke.paodekuai_rules()).kind,
    PairChain,
  )
}

///|
test "planes" {
  assert_eq(kind_of("333444"), Plane)
  assert_eq(kind_of("33344456"), PlaneWithSingles)
  assert_eq(kind_of("3334445566"), PlaneWithPairs)
  assert_eq(kind_of("33344455"), PlaneWithSingles) // 翅膀是对子拆开
  assert_eq(kind_of("QQQKKKAA"), PlaneWithSingles)
  assert_eq(@moonpuke.classify(must_parse("33344456")).main_rank, 4)
  assert_eq(@moonpuke.classify(must_parse("33344456")).chain, 2)
  assert_eq(kind_of("333555"), Invalid) // 三张不连续
  assert_eq(kind_of("222333"), Invalid) // 2 不能进飞机
  assert_eq(kind_of("3334445"), Invalid) // 翅膀数量不对
}

///|
test "beats" {
  let b = fn(a : String, target : String) raise {
    @moonpuke.beats_cards(must_parse(a), @moonpuke.classify(must_parse(target)))
  }
  assert_true(b("4", "3"))
  assert_true(!b("3", "4"))
  assert_true(b("大王", "小王"))
  assert_true(b("4444", "33344")) // 炸弹压三带对
  assert_true(b("5555", "4444")) // 大炸压小炸
  assert_true(b("小王大王", "2222")) // 王炸最大
  assert_true(!b("2222", "小王大王"))
  assert_true(b("45678", "34567"))
  assert_true(!b("456789", "34567")) // 张数不同不能压
  assert_true(b("445566", "334455"))
  assert_true(b("44455567", "33344456")) // 飞机比主点
  assert_true(b("44455566", "33344456")) // 翅膀是对子拆开仍是飞机带单
  assert_true(!b("4445556677", "33344456")) // 飞机带对张数不同不能压
  assert_true(b("4445", "3334")) // 三带一比三张主点
}
