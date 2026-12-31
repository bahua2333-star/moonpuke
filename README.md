# moonpuke

用纯 MoonBit 编写的斗地主、跑得快和掼蛋规则库，零第三方依赖。

例如，拿到 `33334455` 时，斗地主可以一手出完这组四带两对。用同一个接口切换到跑得快规则后，四带两对不再成立。客户端可以用它校验选牌，对弈程序可以枚举跟牌，复盘工具可以统计未见牌。

## 从源码运行

先安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和 Git。默认使用 Wasm 后端。

```sh
git clone https://github.com/bahua2333-star/moonpuke.git
cd moonpuke
moon run cmd/quickstart
moon run cmd/main
moon test
```

`cmd/quickstart` 只演示一次牌型判断与拆牌，输出如下。

```text
四带两对（主点 3，共 8 张）
最少出牌次数：1
```

`cmd/main` 使用固定种子演示三种玩法。可核对以下结果。

| 场景 | 预期结果 |
| --- | --- |
| 斗地主，种子 20261230，玩家 0 当地主 | 对 88 有 3 种跟牌，20 张手牌最少分 9 手出完 |
| 跑得快，15 张玩法 | 牌堆 45 张，记入自己的 15 张后还有 30 张未见 |
| 同一组 3344 | 跑得快认作连对，斗地主判为无效 |
| 掼蛋打 5，四张 3 加红桃 5 | 可组成五张炸弹 |

## 在另一个项目里使用

从 [Mooncakes](https://mooncakes.io/docs/bahua2333-star/moonpuke) 安装已发布的版本。在现有项目根目录运行以下命令。

```sh
moon update
moon add bahua2333-star/moonpuke
```

在使用该库的包中导入模块。例如，新建项目的 `cmd/main/moon.pkg` 可以写成下面这样。

```text
import {
  "bahua2333-star/moonpuke",
}

pkgtype(kind: "executable")
```

把下面的代码放入该包的 `main.mbt`，在项目根目录执行 `moon run cmd/main`，输出与上面的最小示例相同。

```moonbit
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
```

## 支持范围

| 功能 | 斗地主 | 跑得快 | 掼蛋 |
| --- | --- | --- | --- |
| 判型、压牌 | 支持 | 支持 | 支持级牌、同花顺和逢人配 |
| 列出手牌中的全部可出组合 | 支持 | 支持 | 暂不支持，只判断已经选中的牌 |
| 最少出牌次数、拆牌方案 | 支持 | 支持 | 暂不支持 |
| 单局出牌与过牌轮转 | 支持，地主由外部指定 | 支持，可配置首出与必管 | 暂不支持 |
| 结算 | 炸弹、春天、反春 | 剩余张数与炸弹奖励 | 按外部提供的名次升级、过 A、处理贡牌 |
| 记牌 | 标准 54 张 | 按 45 或 48 张牌堆初始化 | 双副 108 张 |

### 怎样选择接口

- **牌面输入**　只关心点数时用 `parse_cards("334455")`。它会给省略花色的牌分配示例花色。掼蛋、记牌和真实对局用 `parse_suited_cards("5♠ 5♥ 小王")`，省略普通牌花色会返回 `None`。解析仅检查格式，实际副数和张数上限由记牌器校验。
- **判型与压牌**　斗地主用 `classify(cards)` 和 `beats_cards(cards, target)`。前者给出一种规范解释，后者也检查有歧义的飞机。跑得快用 `classify_with(cards, paodekuai_rules())`。已有两手确定的牌型时用 `beats(a, b)`。
- **出牌提示**　用 `all_plays(hand, rules)` 列出牌型，或用 `legal_plays(hand, target, rules)` 找出能压过目标的组合。跟牌结果按点数组合去重。出牌时使用返回的 `Play.cards`，以匹配手中的实际花色。首出黑桃 3、当前轮次等限制由对局的 `play` 处理。
- **拆牌**　只求步数时用 `min_steps(hand, rules)`。需要每一手时用 `decompose(hand, rules)`，其结果长度就是步数。这里假设可以连续自由领出，不考虑对手、首出限制和胜率。
- **掼蛋**　用 `guandan_interpretations(cards, level)` 查看逢人配的全部有效解释。用 `classify_guandan` 取优先解释，跟牌用 `guandan_beats`。级牌编码为 3 至 15，其中 A 为 14，2 为 15。传给 `apply_round` 的四个玩家编号按出完牌的先后排序，0、2 为队友，1、3 为队友。
- **记牌**　标准单副或双副使用 `new_tracker(1)` 或 `new_tracker(2)`。跑得快使用 `tracker_for_deck(paodekuai_deck(15))` 或传入 16 张玩法的牌堆。拿到记牌器后先记录自己的起手牌，后续只记录此前未见的牌。重复记录自己的出牌会导致重复计数。超量时 `record` 返回 `false`，整批记录都不生效。

### 规则约定

- 斗地主连对至少三对，顺子最大到 A。飞机的单张翅膀可以从对子中拆出，四带二可以带一对。叫地主由调用方决定，调用 `call_landlord` 分配底牌。
- 跑得快连对至少两对，允许三带对和四带三。15 张玩法去掉大小王、三张 A、三张 2 和一张 K。16 张玩法去掉大小王、三张 A 和一张 2。
- 掼蛋按本库约定，非序列牌中，打 2 以外的级别时，2 大于级牌，级牌大于 A（打 A 时 A 自身为级牌）。序列按自然点数比较，最低顺子、三连对和钢板分别为 A2345、AA2233、AAA222。四张炸弹 < 五张炸弹 < 同花顺 < 六至八张炸弹 < 四大天王。红桃级牌可替代普通牌，不能替代大小王。
- 不同地方规则可能有差异，实际开局前请核对以上约定。种子洗牌适合测试与复盘。

## 算法与验证

出牌枚举按点数统计手牌，依次生成符合牌型的主体，再从剩余点数中选取翅膀。拆牌搜索把各点数的剩余张数作为缓存键，每一步只尝试包含当前最小点数的组合。任何完整划分中都有一手包含这张牌，自由领出的假设允许先出这一手，所以这种剪枝不会丢掉最优划分。

```sh
moon check --deny-warn
moon build --target all
moon test --target all
moon test --target all --release
```

全后端验证需要 Node.js 和本机 C 编译器。只验证默认 Wasm 后端时运行 `moon test` 即可。测试包含钢板大小、歧义飞机、逢人配、精确花色、裁剪牌堆和对局计分。随机测试使用固定种子。

[自动检查](https://github.com/bahua2333-star/moonpuke/actions) · [接口清单](https://github.com/bahua2333-star/moonpuke/blob/main/pkg.generated.mbti) · [更新记录](https://github.com/bahua2333-star/moonpuke/blob/main/CHANGELOG.md)

## 许可证

[Apache-2.0](https://github.com/bahua2333-star/moonpuke/blob/main/LICENSE)
