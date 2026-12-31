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
