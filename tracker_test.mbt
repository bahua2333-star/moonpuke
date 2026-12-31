///|
/// 记牌器测试：单副/双副、超量拒绝、剩余推断。

///|
test "tracker single deck" {
  let tracker = @moonpuke.new_tracker(1)
  assert_eq(tracker.unseen_count(), 54)
  assert_eq(tracker.remaining_rank(15), 4)
  assert_eq(tracker.max_remaining_rank(), @moonpuke.RANK_BIG_JOKER)
  // 记入自己的手牌
  assert_true(tracker.record(must_parse("大王小王222AA")))
  assert_eq(tracker.unseen_count(), 47)
  assert_eq(tracker.remaining_rank(15), 1) // 外面只剩一张 2
  assert_eq(tracker.remaining_rank(14), 2)
  assert_eq(tracker.remaining_rank(@moonpuke.RANK_BIG_JOKER), 0)
  assert_eq(tracker.max_remaining_rank(), 15)
  // 已出的牌继续记
  assert_true(tracker.record(must_parse("2♦")))
  assert_eq(tracker.remaining_rank(15), 0)
  assert_eq(tracker.max_remaining_rank(), 14)
}

///|
test "tracker rejects overcount" {
  let tracker = @moonpuke.new_tracker(1)
  // 单副只有四张 3，记五张被整组拒绝
  assert_true(!tracker.record(must_parse("33333")))
  assert_eq(tracker.remaining_rank(3), 4)
  assert_eq(tracker.unseen_count(), 54)
  // 同一张具体的牌记两次也拒绝
  assert_true(tracker.record(must_parse("A♠")))
  assert_true(!tracker.record(must_parse("A♠")))
  assert_eq(tracker.remaining_card(must_parse("A♠")[0]), 0)
  assert_eq(tracker.remaining_card(must_parse("A♥")[0]), 1)
}

///|
test "tracker double deck guandan" {
  // 掼蛋双副：每点 8 张、王各 2 张
  match @moonpuke.tracker_from(2, must_parse("大王大王小王")) {
    Some(tracker) => {
      assert_eq(tracker.unseen_count(), 105)
      assert_eq(tracker.remaining_rank(@moonpuke.RANK_BIG_JOKER), 0)
      assert_eq(tracker.remaining_rank(@moonpuke.RANK_SMALL_JOKER), 1)
      assert_eq(tracker.remaining_rank(14), 8)
      let ranks = tracker.remaining_ranks()
      assert_eq(ranks[14], 8)
      assert_eq(ranks[@moonpuke.RANK_BIG_JOKER], 0)
    }
    None => fail("tracker_from should succeed")
  }
  // 双副记三张大王不合法
  match @moonpuke.tracker_from(2, must_parse("大王大王大王")) {
    Some(_) => fail("three big jokers in double deck must be rejected")
    None => ()
  }
}

///|
test "tracker summary" {
  let tracker = @moonpuke.new_tracker(1)
  assert_true(tracker.record(@moonpuke.single_deck()))
  assert_eq(tracker.unseen_count(), 0)
  assert_eq(tracker.max_remaining_rank(), -1)
  assert_eq(tracker.summary(), "")
  let tracker2 = @moonpuke.new_tracker(1)
  assert_true(tracker2.record(must_parse("3333")))
  // 3 已记完，摘要里不应出现 3:
  let summary = tracker2.summary()
  assert_true(summary.length() > 0)
}

///|
test "tracker for both paodekuai decks counts only playable cards" {
  for size in [15, 16] {
    let deck = @moonpuke.paodekuai_deck(size)
    match @moonpuke.tracker_for_deck(deck) {
      None => fail("valid paodekuai deck")
      Some(t) => {
        assert_eq(t.unseen_count(), size * 3)
        assert_eq(t.remaining_rank(14), 1)
        assert_eq(t.remaining_rank(15), if size == 15 { 1 } else { 3 })
        assert_eq(t.remaining_rank(17), 0)
        assert_true(!t.record(must_parse("3♠大王")))
        assert_true(!t.record(must_parse("A♥")))
        assert_eq(t.unseen_count(), size * 3)
        let hand : Array[@moonpuke.Card] = []
        for i in 0..<size {
          hand.push(deck[i])
        }
        assert_true(t.record(hand))
        assert_eq(t.unseen_count(), size * 2)
      }
    }
  }
}

///|
test "custom tracker validates suits, multiplicities and bounds" {
  assert_true(
    @moonpuke.tracker_for_deck(must_parse("大王大王大王")) is None,
  )
  assert_true(@moonpuke.tracker_for_deck([{ rank: 17, suit: 0, }]) is None)
  let t = @moonpuke.new_tracker(1)
  assert_true(!t.record([{ rank: 3, suit: 4, }]))
  assert_eq(t.remaining_rank(18), 0)
  assert_eq(t.remaining_card({ rank: -1, suit: 1, }), 0)
  match @moonpuke.tracker_for_deck(@moonpuke.double_deck()) {
    Some(full) => {
      assert_eq(full.unseen_count(), 108)
      assert_true(full.record(@moonpuke.double_deck()))
      assert_eq(full.unseen_count(), 0)
    }
    None => fail("valid double deck")
  }
}
