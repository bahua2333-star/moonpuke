///|
fn main {
  match @moonpuke.parse_cards("33334455") {
    Some(hand) => {
      println(@moonpuke.classify(hand).describe())
      let plan = @moonpuke.decompose(hand, @moonpuke.doudizhu_rules())
      println("最少出牌次数：" + plan.length().to_string())
    }
    None => abort("牌面格式错误")
  }
}
