## 修改目标
- 为 `LayoutOptions` 及其成员添加清晰的中文 `///` 文档注释，说明用途、参数语义与默认值。
- 仅添加注释，不改动任何 API 或行为。

## 变更范围
- `Sources/UIKitPreview/UIKitPreview.swift:10-34` 内的 `LayoutOptions` 声明与成员。

## 注释内容
- 结构体注释（置于 `public struct LayoutOptions` 之前）：
  - "控制预览布局的选项：对齐、安全区、边距以及尺寸上下界。适用于 SwiftUI `#Preview` 中微调 UIKit 视图的摆放与大小。"
  - "说明：最终尺寸会在测量后按最小/最大值进行夹取；显式尺寸包含 `CGFloat.infinity` 时按可用区域（扣除内边距与安全区）填充。"
- 枚举与枚举值：
  - `HorizontalAlignment` 上添加 "水平对齐方式"；分别为 `leading`/`center`/`trailing` 添加 "靠左/居中/靠右" 注释。
  - `VerticalAlignment` 上添加 "垂直对齐方式"；分别为 `top`/`center`/`bottom` 添加 "靠上/居中/靠下" 注释。
- 属性注释：
  - `horizontalAlignment`: "预览视图的水平对齐策略（默认 `.center`）"
  - `verticalAlignment`: "预览视图的垂直对齐策略（默认 `.center`）"
  - `contentInsets`: "与容器（或安全区）之间的内边距"
  - `useSafeArea`: "是否使用安全区作为布局参照；true 时内边距作用在安全区边缘"
  - `minSize`: "测量结果的下界（nil 不限制）"
  - `maxSize`: "测量结果的上界（nil 不限制）"
- 初始化方法注释：
  - 在 `init(...)` 之前增加 `///` 注释，使用 `- Parameters:` 逐项说明并标注默认值：
    - `horizontalAlignment`、`verticalAlignment`（默认 `.center`）
    - `contentInsets`（默认 `.zero`）
    - `useSafeArea`（默认 `false`）
    - `minSize`、`maxSize`（默认 `nil`）

## 示例注释片段（将插入为 `///` 文档）
- 结构体：
  - `/// 布局选项，用于控制预览视图的对齐、安全区、边距与尺寸边界。`
- 枚举值：
  - `/// 靠容器左侧` 放在 `case leading` 上方，依次类推。
- 初始化：
  - `/// - Parameters: horizontalAlignment: 水平对齐（默认 .center） ...`

## 风险与兼容性
- 仅添加注释，不影响现有代码的编译与运行；与现有中文注释风格保持一致。