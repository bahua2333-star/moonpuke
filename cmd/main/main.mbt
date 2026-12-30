///|
/// moonpuke CLI 演示。运行：`moon run cmd/main`

///|
fn main {
  println(
    "moonpuke —— 中国经典扑克规则引擎（斗地主 / 跑得快 / 掼蛋）",
  )
  let deck = @moonpuke.shuffled(@moonpuke.single_deck(), 20261230)
  let hand : Array[@moonpuke.Card] = []
  for i in 0..<17 {
    hand.push(deck[i])
  }
  println(
    "种子洗牌后的一手牌（17 张）: " + @moonpuke.format_cards(hand),
  )
  match @moonpuke.parse_cards("33445510JQKA小王大王") {
    Some(cards) => println("解析演示: " + @moonpuke.format_cards(cards))
    None => println("解析失败")
  }
}
