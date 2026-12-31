///|
/// 合法出牌枚举测试。

///|
fn play_signatures(plays : Array[@moonpuke.Play]) -> Array[String] {
  let out : Array[String] = []
  for p in plays {
    out.push(@moonpuke.format_ranks(p.cards))
  }
  out
}

///|
test "legal plays beating a single" {
  let hand = must_parse("345")
  let target = @moonpuke.classify(must_parse("3"))
  let plays = @moonpuke.legal_plays(hand, target, @moonpuke.doudizhu_rules())
  assert_eq(play_signatures(plays).length(), 2) // 4、5
  assert_true(play_signatures(plays).contains("4"))
  assert_true(play_signatures(plays).contains("5"))
}

///|
test "legal plays include bombs and rocket" {
  let hand = must_parse("333345小王大王")
  let target = @moonpuke.classify(must_parse("AA"))
  let plays = @moonpuke.legal_plays(hand, target, @moonpuke.doudizhu_rules())
  let sigs = play_signatures(plays)
  assert_true(sigs.contains("3333")) // 炸弹
  assert_true(sigs.contains("小王大王")) // 王炸
  assert_true(!sigs.contains("45"))
}

///|
test "legal plays beating straight" {
  let hand = must_parse("45678910")
  let target = @moonpuke.classify(must_parse("34567"))
  let plays = @moonpuke.legal_plays(hand, target, @moonpuke.doudizhu_rules())
  let sigs = play_signatures(plays)
  assert_true(sigs.contains("45678"))
  assert_true(sigs.contains("56789"))
  assert_true(sigs.contains("678910"))
  assert_true(!sigs.contains("456789")) // 张数不同
}

///|
test "all plays contains plane interpretations" {
  let hand = must_parse("333444555666")
  let plays = @moonpuke.all_plays(hand, @moonpuke.doudizhu_rules())
  let mut found_plane4 = false
  for p in plays {
    if p.combo.kind == Plane && p.combo.chain == 4 {
      found_plane4 = true
    }
    // 每手枚举出的牌都必须能从手牌中取出
    assert_true(@moonpuke.contains_cards(hand, p.cards))
  }
  assert_true(found_plane4)
}

///|
test "has beating play" {
  let rules = @moonpuke.doudizhu_rules()
  let target = @moonpuke.classify(must_parse("2"))
  assert_true(@moonpuke.has_beating_play(must_parse("3小王"), target, rules))
  assert_true(!@moonpuke.has_beating_play(must_parse("345"), target, rules))
}

///|
test "enumerated plays all beat target and classify valid" {
  let hand = must_parse("33445566778899")
  let target = @moonpuke.classify(must_parse("334455"))
  let plays = @moonpuke.legal_plays(hand, target, @moonpuke.doudizhu_rules())
  assert_true(plays.length() > 0)
  for p in plays {
    assert_true(@moonpuke.beats(p.combo, target))
    assert_true(@moonpuke.classify(p.cards).kind != Invalid)
  }
}
