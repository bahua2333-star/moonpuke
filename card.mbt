///|
/// moonpuke —— 中国经典扑克规则引擎（纯 MoonBit，零依赖）。
///
/// 背景：MoonBit 生态已有棋牌规则库 wbgxiaosu/moonqipai，收录围棋、
/// 象棋、国际象棋、五子棋、黑白棋、跳棋、21 点、梭哈、UNO 九种游戏，
/// 但中国经典扑克（斗地主 / 跑得快 / 掼蛋）这一整类在 mooncakes 上
/// 检索不到现成包。本库补齐这一类：三款游戏共享同一套牌型判定与
/// 出牌枚举层，差异（副数、级牌、逢人配、贡牌、必管等）以规则参数
/// 和各游戏状态机表达。
///
/// 本文件是共享层地基：牌模型、文本解析/格式化、牌堆构建与种子洗牌。

///|
/// 一张牌。`rank` 编码：3–10 为数字牌，11=J，12=Q，13=K，14=A，
/// 15=2，16=小王，17=大王。`suit` 编码：0=♠，1=♥，2=♣，3=♦，
/// 大小王的 suit 固定为 4（无花色）。
#derive(Debug, Eq)
pub(all) struct Card {
  rank : Int32
  suit : Int32
}

///|
/// 小王的 rank 编码。
pub const RANK_SMALL_JOKER : Int32 = 16

///|
/// 大王的 rank 编码。
pub const RANK_BIG_JOKER : Int32 = 17

///|
/// 构造一张普通牌；rank 不在 3–15 或 suit 不在 0–3 时返回 None。
pub fn make_card(rank : Int32, suit : Int32) -> Card? {
  if rank < 3 || rank > 15 || suit < 0 || suit > 3 {
    None
  } else {
    Some({ rank, suit, })
  }
}

///|
/// 小王。
pub fn small_joker() -> Card {
  { rank: RANK_SMALL_JOKER, suit: 4, }
}

///|
/// 大王。
pub fn big_joker() -> Card {
  { rank: RANK_BIG_JOKER, suit: 4, }
}

///|
/// 是否为大小王。
pub fn Card::is_joker(self : Card) -> Bool {
  self.rank >= RANK_SMALL_JOKER
}

///|
/// 点数文本标签：3–10、J、Q、K、A、2、小王、大王。
pub fn rank_label(rank : Int32) -> String {
  match rank {
    11 => "J"
    12 => "Q"
    13 => "K"
    14 => "A"
    15 => "2"
    16 => "小王"
    17 => "大王"
    _ => rank.to_string()
  }
}

///|
/// 花色符号：♠ ♥ ♣ ♦；大小王返回空串。
pub fn suit_symbol(suit : Int32) -> String {
  match suit {
    0 => "♠"
    1 => "♥"
    2 => "♣"
    3 => "♦"
    _ => ""
  }
}

///|
/// 单张牌的文本形式，如 `A♠`、`10♥`、`大王`。
pub fn Card::label(self : Card) -> String {
  rank_label(self.rank) + suit_symbol(self.suit)
}

///|
/// 按点数从大到小、花色从小到大排序（原地）。手牌展示的惯例顺序。
pub fn sort_cards(cards : Array[Card]) -> Unit {
  cards.sort_by(fn(a, b) {
    if a.rank != b.rank {
      b.rank - a.rank
    } else {
      a.suit - b.suit
    }
  })
}

///|
/// 格式化一组牌：排序后空格分隔，如 `大王 小王 2♠ A♥ K♦`。
/// 不修改入参顺序（内部拷贝）。
pub fn format_cards(cards : Array[Card]) -> String {
  let sorted = cards.copy()
  sort_cards(sorted)
  let sb = StringBuilder()
  for i in 0..<sorted.length() {
    if i > 0 {
      sb.write_string(" ")
    }
    sb.write_string(sorted[i].label())
  }
  sb.to_string()
}

///|
/// 只格式化点数（忽略花色），如 `334455`、`10JQKA`、`小王大王`。
/// 用于牌型层面的比较与去重签名。
pub fn format_ranks(cards : Array[Card]) -> String {
  let ranks : Array[Int32] = []
  for c in cards {
    ranks.push(c.rank)
  }
  ranks.sort_by(fn(a, b) { a - b })
  let sb = StringBuilder()
  for r in ranks {
    sb.write_string(rank_label(r))
  }
  sb.to_string()
}

///|
/// 解析牌面文本。支持紧凑写法 `334455`、`10JQKA2`、`小王大王`，
/// 也支持带花色写法 `A♠ K♥ 10♦` 或 `♠A ♥K`；空格、逗号忽略。
/// 未写花色的牌按同点数出现次序轮流分配 ♠♥♣♦，保证同点数牌
/// 花色互不相同（双副牌时第五张起重复）。解析失败返回 None。
pub fn parse_cards(text : String) -> Array[Card]? {
  let chars : Array[Char] = []
  for ch in text {
    chars.push(ch)
  }
  let cards : Array[Card] = []
  let seen : Array[Int32] = Array::make(18, 0)
  let mut pending_suit = -1
  let mut i = 0
  while i < chars.length() {
    let ch = chars[i]
    if ch == ' ' || ch == ',' || ch == '，' || ch == '\t' {
      i += 1
      continue
    }
    // 花色符号：出现在牌前则记为 pending，出现在牌后则修正上一张。
    let suit_of = match ch {
      '♠' => 0
      '♥' => 1
      '♣' => 2
      '♦' => 3
      _ => -1
    }
    if suit_of >= 0 {
      if pending_suit < 0 &&
        cards.length() > 0 &&
        cards[cards.length() - 1].suit == 4 &&
        !cards[cards.length() - 1].is_joker() {
        // 上一张是未定花色的普通牌（suit 暂记 4），把花色补上。
        let last = cards[cards.length() - 1]
        cards[cards.length() - 1] = { rank: last.rank, suit: suit_of, }
      } else {
        pending_suit = suit_of
      }
      i += 1
      continue
    }
    // 大小王
    if ch == '小' || ch == '大' {
      if i + 1 >= chars.length() || chars[i + 1] != '王' {
        return None
      }
      cards.push(if ch == '小' { small_joker() } else { big_joker() })
      seen[if ch == '小' { RANK_SMALL_JOKER } else { RANK_BIG_JOKER }] += 1
      pending_suit = -1
      i += 2
      continue
    }
    // 普通点数
    let rank : Int32 = match ch {
      '3' => 3
      '4' => 4
      '5' => 5
      '6' => 6
      '7' => 7
      '8' => 8
      '9' => 9
      '2' => 15
      'J' | 'j' => 11
      'Q' | 'q' => 12
      'K' | 'k' => 13
      'A' | 'a' => 14
      '1' =>
        if i + 1 < chars.length() && chars[i + 1] == '0' {
          i += 1
          10
        } else {
          return None
        }
      _ => return None
    }
    let suit = if pending_suit >= 0 {
      pending_suit
    } else {
      4 // 暂记未定，解析结束后统一分配
    }
    cards.push({ rank, suit, })
    seen[rank] += 1
    pending_suit = -1
    i += 1
  }
  // 给未定花色的牌按同点数出现次序轮流分配花色。
  let assigned : Array[Int32] = Array::make(18, 0)
  for idx in 0..<cards.length() {
    let c = cards[idx]
    if c.suit == 4 && !c.is_joker() {
      cards[idx] = { rank: c.rank, suit: assigned[c.rank] % 4, }
      assigned[c.rank] += 1
    }
  }
  Some(cards)
}

///|
/// 一副标准牌：52 张普通牌 + 小王 + 大王，共 54 张。
pub fn single_deck() -> Array[Card] {
  let deck : Array[Card] = []
  for rank in 3..<=15 {
    for suit in 0..<4 {
      deck.push({ rank, suit, })
    }
  }
  deck.push(small_joker())
  deck.push(big_joker())
  deck
}

///|
/// 双副牌（掼蛋用）：108 张。
pub fn double_deck() -> Array[Card] {
  let deck = single_deck()
  let extra = single_deck()
  for c in extra {
    deck.push(c)
  }
  deck
}

///|
/// 确定性伪随机数发生器（xorshift64*）。同一种子得到同一序列，
/// 方便复现牌局与测试。种子为 0 时自动替换为固定非零值。
#derive(Debug)
pub(all) struct Rng {
  mut state : UInt64
}

///|
/// 用种子创建随机数发生器。
pub fn make_rng(seed : Int32) -> Rng {
  let s = seed.to_uint64()
  {
    state: if s == 0UL {
      0x9E3779B97F4A7C15UL
    } else {
      s * 0x2545F4914F6CDD1DUL + 1UL
    },
  }
}

///|
/// 下一个 64 位随机数。
pub fn Rng::next_u64(self : Rng) -> UInt64 {
  let mut x = self.state
  x = x ^ (x >> 12)
  x = x ^ (x << 25)
  x = x ^ (x >> 27)
  self.state = x
  x * 0x2545F4914F6CDD1DUL
}

///|
/// [0, bound) 内的随机整数。bound 必须为正。
pub fn Rng::next_int(self : Rng, bound : Int32) -> Int32 {
  (self.next_u64() % bound.to_uint64()).to_int()
}

///|
/// 用种子洗牌（Fisher–Yates），返回新数组，不修改入参。
pub fn shuffled(cards : Array[Card], seed : Int32) -> Array[Card] {
  let deck = cards.copy()
  let rng = make_rng(seed)
  let mut i = deck.length() - 1
  while i > 0 {
    let j = rng.next_int(i + 1)
    let tmp = deck[i]
    deck[i] = deck[j]
    deck[j] = tmp
    i -= 1
  }
  deck
}

///|
/// 统计各点数张数，返回长度 18 的数组（下标即 rank 编码）。
pub fn rank_counts(cards : Array[Card]) -> Array[Int32] {
  let counts : Array[Int32] = Array::make(18, 0)
  for c in cards {
    if c.rank >= 0 && c.rank < 18 {
      counts[c.rank] += 1
    }
  }
  counts
}

///|
/// 从手牌中移除一组牌（按 rank+suit 精确匹配）。全部移除成功返回
/// 新手牌；有任何一张不在手牌中返回 None。双副牌的同名牌按张数扣。
pub fn remove_cards(hand : Array[Card], played : Array[Card]) -> Array[Card]? {
  let rest = hand.copy()
  for p in played {
    let mut found = -1
    for i in 0..<rest.length() {
      if found < 0 && rest[i] == p {
        found = i
      }
    }
    if found < 0 {
      return None
    }
    ignore(rest.remove(found))
  }
  Some(rest)
}

///|
/// 手牌是否包含一组牌（按 rank+suit 精确匹配、计张数）。
pub fn contains_cards(hand : Array[Card], played : Array[Card]) -> Bool {
  remove_cards(hand, played) is Some(_)
}
