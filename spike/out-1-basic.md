# 测试章节

本文档覆盖 tinkr 往返需要验证的五类 Quarto 语法。

## 1\. shortcode 标注

这是洛特卡定律的表述，{{\< mat "洛特卡定律" role="theory" >}}是信息计量学三大定律之一。普赖斯{{\< mat "普赖斯" role="person" >}}提出了指数增长规律。

## 2\. callout 提示框

::: {.callout-note}
这是 Quarto 的 callout 提示框，包含 **加粗** 和 `行内代码`。
:::

::: {.callout-warning title="注意"}
带标题的 warning callout，内含一个 {{\< mat "布拉德福定律" role="theory" >}}标注。
:::

## 3\. LaTeX 公式

修正 $mCD\_h$ 指标的演化测度，其定义为：

$$ CD\_t = \\frac{\\sum\_{i=1}^{n} w\_i c\_i}{n} $$

其中 $mCD$ 是修正后的中心度，$c\_i$ 是第 $i$ 个节点的引用强度。

## 4\. 公式旁锚定（P2 遗留问题的解法）

$mCD\_h$ {{\< mat "mCD\_h" role="metric" >}} 是修正 $mCD$ {{\< mat "CD指数" role="metric" >}} 指标，用于刻画中心度的演化。

## 5\. R 代码块

```r
x <- 1:10
mean(x)
```

