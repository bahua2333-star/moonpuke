///|
/// 属性测试：用种子洗牌生成大量随机手牌，校验跨模块不变量。
/// 种子固定，结果可复现。

///|
/// 取一副牌洗牌后的前 n 张作为随机手牌。
fn random_hand(seed : Int32, n : Int32) -> Array[@moonpuke.Card] {
  let deck = @moonpuke.shuffled(@moonpuke.single_deck(), seed)
  let hand : Array[@moonpuke.Card] = []
  for i in 0..<n {
    hand.push(deck[i])
  }
  hand
}

///|
test "property: shuffled deck is a permutation" {
  for seed in 1..<=50 {
    let deck = @moonpuke.shuffled(@moonpuke.single_deck(), seed * 7919)
    assert_eq(deck.length(), 54)
    // 每张牌恰好出现一次：记牌器记入整副牌应成功且未见为 0
    match @moonpuke.tracker_from(1, deck) {
      Some(tracker) => assert_eq(tracker.unseen_count(), 0)
      None => fail("shuffled deck must be a permutation")
    }
  }
}

///|
test "property: parse and format roundtrip ranks" {
  for seed in 1..<=50 {
    let hand = random_hand(seed * 104729, 17)
    let text = @moonpuke.format_ranks(hand)
    match @moonpuke.parse_cards(text) {
      Some(parsed) => assert_eq(@moonpuke.format_ranks(parsed), text)
      None => fail("formatted ranks must parse back: " + text)
    }
  }
}

///|
test "property: legal plays all beat target and come from hand" {
  let rules = @moonpuke.doudizhu_rules()
  let target = @moonpuke.classify(must_parse("8899"))
  for seed in 1..<=30 {
    let hand = random_hand(seed * 31 + 7, 20)
    for play in @moonpuke.legal_plays(hand, target, rules) {
      assert_true(play.combo.kind != Invalid)
      assert_true(@moonpuke.beats(play.combo, target))
      assert_true(@moonpuke.contains_cards(hand, play.cards))
    }
  }
}

///|
test "property: decompose covers hand in min_steps" {
  let rules = @moonpuke.doudizhu_rules()
  for seed in 1..<=30 {
    let hand = random_hand(seed * 17 + 3, 17)
    let plan = @moonpuke.decompose(hand, rules)
    assert_eq(plan.length(), @moonpuke.min_steps(hand, rules))
    // 拆牌方案的并集恰好是原手牌（点数多重集相等）
    let covered : Array[@moonpuke.Card] = []
    for play in plan {
      assert_true(play.combo.kind != Invalid)
      for c in play.cards {
        covered.push(c)
      }
    }
    assert_eq(@moonpuke.format_ranks(covered), @moonpuke.format_ranks(hand))
  }
}

///|
test "property: tracker remaining plus seen equals deck" {
  for seed in 1..<=30 {
    let hand = random_hand(seed * 13 + 5, 17)
    match @moonpuke.tracker_from(1, hand) {
      Some(tracker) => {
        assert_eq(tracker.unseen_count(), 54 - 17)
        let counts = @moonpuke.rank_counts(hand)
        for rank in 3..<=17 {
          let total = if rank >= @moonpuke.RANK_SMALL_JOKER { 1 } else { 4 }
          assert_eq(tracker.remaining_rank(rank) + counts[rank], total)
        }
      }
      None => fail("a real hand must record cleanly")
    }
  }
}

///|
test "property: guandan classify is among interpretations" {
  // 双副随机抽 10 张、随机级数：最优解释必在全部解释之中，
  // 且任一解释都能被 classify 的炸弹等级压制或持平
  for seed in 1..<=30 {
    let deck = @moonpuke.shuffled(@moonpuke.double_deck(), seed * 101 + 11)
    let cards : Array[@moonpuke.Card] = []
    for i in 0..<10 {
      cards.push(deck[i])
    }
    let level = 3 + seed % 13
    let options = @moonpuke.guandan_interpretations(cards, level)
    let best = @moonpuke.classify_guandan(cards, level)
    if options.length() == 0 {
      assert_eq(best.kind, Invalid)
    } else {
      let mut found = false
      for combo in options {
        if combo == best {
          found = true
        }
        assert_true(best.bomb_tier >= combo.bomb_tier)
      }
      assert_true(found)
    }
  }
}

///|
test "property: doudizhu deal covers deck exactly once" {
  for seed in 1..<=20 {
    let game = @moonpuke.new_doudizhu(seed * 37, 1)
    let all : Array[@moonpuke.Card] = []
    for hand in game.hands {
      assert_eq(hand.length(), 17)
      for c in hand {
        all.push(c)
      }
    }
    assert_eq(game.bottom.length(), 3)
    for c in game.bottom {
      all.push(c)
    }
    match @moonpuke.tracker_from(1, all) {
      Some(tracker) => assert_eq(tracker.unseen_count(), 0)
      None => fail("deal must partition the deck")
    }
  }
}
