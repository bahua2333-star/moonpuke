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
  let target = @moonpuke.classify(must_parse("667788"))
  assert_eq(target.kind, PairChain)
  let mut hits = 0
  for seed in 1..<=30 {
    let hand = random_hand(seed * 31 + 7, 20)
    for play in @moonpuke.legal_plays(hand, target, rules) {
      if play.combo.kind == PairChain {
        hits += 1
      }
      assert_true(@moonpuke.beats_cards(play.cards, target))
      assert_true(play.combo.kind != Invalid)
      assert_true(@moonpuke.beats(play.combo, target))
      assert_true(@moonpuke.contains_cards(hand, play.cards))
    }
  }
  assert_true(hits > 0)
}

///|
test "property: decompose covers hand in min_steps" {
  let rules = @moonpuke.doudizhu_rules()
  for seed in 1..<=30 {
    let hand = random_hand(seed * 17 + 3, 17)
    let plan = @moonpuke.decompose(hand, rules)
    assert_eq(plan.length(), @moonpuke.min_steps(hand, rules))
    // 逐张核对点数和花色，防止重复使用同一张牌。
    let covered : Array[@moonpuke.Card] = []
    for play in plan {
      assert_true(play.combo.kind != Invalid)
      for c in play.cards {
        covered.push(c)
      }
    }
    assert_eq(@moonpuke.format_cards(covered), @moonpuke.format_cards(hand))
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
  // 用实际牌面构造顺子和逢人配，另留一组确实无解的牌。
  let mut ambiguous = 0
  for seed in 1..<=30 {
    let start = 3 + seed % 8
    let fixed : Array[@moonpuke.Card] = []
    for i in 0..<4 {
      fixed.push({ rank: start + i, suit: (i + seed) % 4, })
    }
    let level = 15
    fixed.push({ rank: level, suit: 1, })
    let cards = @moonpuke.shuffled(fixed, seed)
    let options = @moonpuke.guandan_interpretations(cards, level)
    let best = @moonpuke.classify_guandan(cards, level)
    assert_true(options.contains(best))
    assert_eq(best.kind, Straight)
    assert_eq(best.main_rank, start + 4)
    if options.length() > 1 {
      ambiguous += 1
    }
    for combo in options {
      assert_true(!@moonpuke.beats(combo, best))
    }
    let invalid = @moonpuke.shuffled(
      must_parse("3♠7♥J♣小王大王"),
      seed,
    )
    assert_eq(@moonpuke.guandan_interpretations(invalid, level).length(), 0)
    assert_eq(@moonpuke.classify_guandan(invalid, level).kind, Invalid)
  }
  assert_true(ambiguous > 0)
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
