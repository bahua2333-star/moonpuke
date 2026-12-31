///|
/// 牌模型测试：解析/格式化、牌堆、洗牌确定性、移除。

///|
fn must_parse(text : String) -> Array[@moonpuke.Card] raise {
  match @moonpuke.parse_cards(text) {
    Some(cards) => cards
    None => fail("parse failed: " + text)
  }
}

///|
test "parse compact ranks" {
  let cards = must_parse("334455")
  assert_eq(cards.length(), 6)
  assert_eq(@moonpuke.format_ranks(cards), "334455")
  let cards2 = must_parse("10JQKA2")
  assert_eq(@moonpuke.format_ranks(cards2), "10JQKA2")
  let jokers = must_parse("小王大王")
  assert_eq(jokers.length(), 2)
  assert_eq(@moonpuke.format_ranks(jokers), "小王大王")
}

///|
test "parse with suits roundtrip" {
  let cards = must_parse("大王 小王 2♠ A♥ K♦")
  assert_eq(@moonpuke.format_cards(cards), "大王 小王 2♠ A♥ K♦")
  let cards2 = must_parse("♠A ♥K ♦10")
  assert_eq(@moonpuke.format_cards(cards2), "A♠ K♥ 10♦")
}

///|
test "parse assigns distinct suits to same rank" {
  let cards = must_parse("3333")
  let suits : Array[Int32] = []
  for c in cards {
    assert_true(!suits.contains(c.suit))
    suits.push(c.suit)
  }
}

///|
test "parse rejects garbage" {
  assert_true(@moonpuke.parse_cards("334X") is None)
  assert_true(@moonpuke.parse_cards("1") is None)
  assert_true(@moonpuke.parse_cards("小") is None)
  assert_true(@moonpuke.parse_cards("") is Some([]))
}

///|
test "decks" {
  assert_eq(@moonpuke.single_deck().length(), 54)
  assert_eq(@moonpuke.double_deck().length(), 108)
  let counts = @moonpuke.rank_counts(@moonpuke.single_deck())
  assert_eq(counts[3], 4)
  assert_eq(counts[15], 4)
  assert_eq(counts[16], 1)
  assert_eq(counts[17], 1)
}

///|
test "shuffle is deterministic and preserves cards" {
  let a = @moonpuke.shuffled(@moonpuke.single_deck(), 42)
  let b = @moonpuke.shuffled(@moonpuke.single_deck(), 42)
  let order = fn(cards : Array[@moonpuke.Card]) {
    let sb = StringBuilder()
    for card in cards {
      sb.write_string(card.label())
      sb.write_string(" ")
    }
    sb.to_string()
  }
  assert_eq(order(a), order(b))
  assert_eq(a.length(), 54)
  let counts = @moonpuke.rank_counts(a)
  assert_eq(counts[14], 4)
  let c = @moonpuke.shuffled(@moonpuke.single_deck(), 43)
  assert_true(order(a) != order(c))
}

///|
test "remove and contains" {
  let hand = must_parse("334455大王")
  let played = must_parse("33")
  assert_true(@moonpuke.contains_cards(hand, played))
  match @moonpuke.remove_cards(hand, played) {
    Some(rest) => assert_eq(@moonpuke.format_ranks(rest), "4455大王")
    None => fail("remove failed")
  }
  assert_true(!@moonpuke.contains_cards(hand, must_parse("333")))
}

///|
test "implicit suits skip occupied cards of the same rank" {
  for text in ["34563", "33♠", "3♠34563", "3333"] {
    assert_true(@moonpuke.tracker_from(1, must_parse(text)) is Some(_))
  }
  assert_true(@moonpuke.tracker_from(2, must_parse("33333333")) is Some(_))
}

///|
test "explicit suits prevent accidental wildcards" {
  assert_true(@moonpuke.parse_suited_cards("455♥") is None)
  assert_true(@moonpuke.parse_suited_cards("♥♣5") is None)
  assert_true(@moonpuke.parse_suited_cards("5♠♥") is None)
  assert_true(@moonpuke.parse_suited_cards("♥小王") is None)
  match @moonpuke.parse_suited_cards("♠5 5♥ 小王") {
    Some(cards) => {
      assert_true(!@moonpuke.is_wild(cards[0], 5))
      assert_true(@moonpuke.is_wild(cards[1], 5))
      assert_eq(cards[2], @moonpuke.small_joker())
    }
    None => fail("all non-jokers have suits")
  }
}
