// UIKitPreview.swift
// 在 Xcode 的 SwiftUI `#Preview` 中预览任意 UIKit 视图的辅助控制器。
// 功能要点：
// 1) 支持三种尺寸确定策略：显式 `frame.size`、`sizeThatFits(_:)`、Auto Layout 的 `systemLayoutSizeFitting`。
// 2) 支持使用 `CGFloat.infinity` 表示跟容器同宽/同高或同时填满容器。
// 3) 未能确定有效尺寸时主动抛出错误，帮助开发者尽早发现问题。
// 使用方式见文件末尾的 `#Preview` 示例。
import UIKit
import SwiftUI

/// 布局选项，用于控制预览视图的对齐、安全区、边距与尺寸边界。
/// 使用场景：在 SwiftUI 的 `#Preview` 中微调 UIKit 视图的摆放与最终尺寸。
/// 说明：最终尺寸会在测量后按最小/最大值进行夹取；当显式尺寸包含 `CGFloat.infinity` 时，
/// 将按可用区域（扣除 `contentInsets` 与是否启用 `useSafeArea`）进行填充。
public struct LayoutOptions {
    /// 水平对齐方式
    public enum HorizontalAlignment {
        /// 靠容器左侧
        case leading
        /// 居中
        case center
        /// 靠容器右侧
        case trailing
    }
    /// 垂直对齐方式
    public enum VerticalAlignment {
        /// 靠容器顶部
        case top
        /// 居中
        case center
        /// 靠容器底部
        case bottom
    }
    /// 预览视图的水平对齐策略（默认 `.center`）
    public var horizontalAlignment: HorizontalAlignment
    /// 预览视图的垂直对齐策略（默认 `.center`）
    public var verticalAlignment: VerticalAlignment
    /// 与容器（或安全区）之间的内边距
    public var contentInsets: UIEdgeInsets
    /// 是否使用安全区作为布局参照；为 `true` 时，内边距相对于安全区生效
    public var useSafeArea: Bool
    /// 测量结果的下界（`nil` 表示不限制）
    public var minSize: CGSize?
    /// 测量结果的上界（`nil` 表示不限制）
    public var maxSize: CGSize?
    /// 初始化布局选项
    /// - Parameters:
    ///   - horizontalAlignment: 水平对齐（默认 `.center`）
    ///   - verticalAlignment: 垂直对齐（默认 `.center`）
    ///   - contentInsets: 内边距（默认 `.zero`）
    ///   - useSafeArea: 是否使用安全区（默认 `false`）
    ///   - minSize: 最小尺寸（`nil` 不限制）
    ///   - maxSize: 最大尺寸（`nil` 不限制）
    public init(
        horizontalAlignment: HorizontalAlignment = .center,
        verticalAlignment: VerticalAlignment = .center,
        contentInsets: UIEdgeInsets = .zero,
        useSafeArea: Bool = false,
        minSize: CGSize? = nil,
        maxSize: CGSize? = nil
    ) {
        self.horizontalAlignment = horizontalAlignment
        self.verticalAlignment = verticalAlignment
        self.contentInsets = contentInsets
        self.useSafeArea = useSafeArea
        self.minSize = minSize
        self.maxSize = maxSize
    }
}

/// 在 SwiftUI 的 `#Preview` 中预览任意 `UIView` 的辅助控制器。
/// 
/// 功能与策略：
/// - 尺寸测量优先级：显式尺寸 > `sizeThatFits(_:)` > Auto Layout 的 `systemLayoutSizeFitting`。
/// - Infinity 语义：显式宽/高为 `CGFloat.infinity` 时，按可用区域（扣除 `contentInsets`，如启用 `useSafeArea` 则基于安全区）填充。
/// - 动态重算：在 `viewDidLayoutSubviews` 中根据容器（或安全区）尺寸变化重算并应用约束。
/// - 对齐与边距：通过 `LayoutOptions` 控制水平/垂直对齐、内边距、安全区与尺寸边界。
/// - 校验与提示：无法得到有效尺寸时触发 `fatalError`，便于尽早发现问题。
@available(iOS 13.0, *)
open class PreviewViewController: UIViewController {

    /// 需要被预览的 `UIView` 实例
    private let previewView: UIView
    /// 记录外部传入的显式尺寸（当 `frame.size` 为有效非零值时）
    private let explicitSize: CGSize?
    /// 布局选项，控制对齐、边距、安全区与尺寸边界
    private let options: LayoutOptions
    /// 当前激活的约束集合，用于在更新布局前统一撤销，避免重复约束
    private var activeConstraints: [NSLayoutConstraint] = []

    /// 使用已构造好的 `UIView` 进行初始化。
    /// 如果该视图的 `frame.size` 为有效非零值，则记为显式尺寸以优先使用。
    /// - Parameters:
    ///   - options: 布局选项（默认 `LayoutOptions()`）
    ///   - previewView: 要预览的 `UIView`
    public init(options: LayoutOptions = LayoutOptions(), _ previewView: UIView) {
        self.previewView = previewView
        let size = previewView.frame.size
        self.explicitSize = (size != .zero && size.width > 0 && size.height > 0) ? size : nil
        self.options = options
        super.init(nibName: nil, bundle: nil)
    }

    /// 通过构建闭包创建需要预览的视图，便于在 `#Preview` 中使用。
    /// 使用尾随闭包语法更简洁，`options` 提供默认值。
    /// - Parameters:
    ///   - options: 布局选项（默认 `LayoutOptions()`）
    ///   - viewBuilder: 返回需要预览的 `UIView`
    public convenience init(options: LayoutOptions = LayoutOptions(), viewBuilder: () -> UIView) {
        self.init(options: options, viewBuilder())
    }

    /// 不支持从 `Interface Builder` 解码初始化。
    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 视图加载：设置预览容器背景色并添加子视图。
    /// 尺寸测量与约束应用在 `viewDidLayoutSubviews` 中进行，确保容器尺寸已确定。
    open override func viewDidLoad() {
        super.viewDidLoad()

        // 设定预览容器背景色，便于观察
        view.backgroundColor = .white
        view.addSubview(previewView)
    }

    /// 布局阶段：根据容器（或安全区）尺寸与 `LayoutOptions` 重算最终尺寸并应用约束。
    /// 该方法在容器尺寸变化（例如预览面板大小变化）时自动重新布局。
    open override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let containerSize = options.useSafeArea ? view.safeAreaLayoutGuide.layoutFrame.size : view.bounds.size
        let finalSize = determineFinalSize(in: containerSize)
        layoutPreviewView(with: finalSize)
    }

    /// 计算最终尺寸（入参为容器尺寸）。
    /// 流程与规则：
    /// - 先按 `contentInsets` 扣除可用区域；如启用 `useSafeArea`，以安全区计算。
    /// - 优先级：显式尺寸 > `sizeThatFits(_:)` > `systemLayoutSizeFitting(_:)`。
    /// - 显式宽/高为 `.infinity` 时，使用可用区域对应维度。
    /// - 结果通过 `applySizeBounds(_:)` 按 `minSize`/`maxSize` 进行夹取。
    /// - 若无法得到有效尺寸，触发 `fatalError` 以提醒提供尺寸策略。
    private func determineFinalSize(in containerSize: CGSize) -> CGSize {
        let insetWidth = max(containerSize.width - (options.contentInsets.left + options.contentInsets.right), 0)
        let insetHeight = max(containerSize.height - (options.contentInsets.top + options.contentInsets.bottom), 0)
        let availableSize = CGSize(width: insetWidth, height: insetHeight)

        if let explicitSize = explicitSize {
            var result = explicitSize
            if explicitSize.width == .infinity { result.width = availableSize.width }
            if explicitSize.height == .infinity { result.height = availableSize.height }
            return applySizeBounds(result)
        }

        let fittingSize = previewView.sizeThatFits(availableSize)
        if fittingSize != .zero && fittingSize.width > 0 && fittingSize.height > 0 {
            return applySizeBounds(fittingSize)
        }

        previewView.setNeedsLayout()
        previewView.layoutIfNeeded()
        let systemSize = previewView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        if systemSize != .zero && systemSize.width > 0 && systemSize.height > 0 {
            return applySizeBounds(systemSize)
        }

        fatalError("PreviewView must have a valid size. Either set frame.size explicitly, implement sizeThatFits(_:), or use Auto Layout constraints.")
    }

    /// 对测量结果按 `minSize` 与 `maxSize` 进行逐边界夹取。
    /// 不改变比例，仅在超出边界时限制到最近的合法值。
    private func applySizeBounds(_ size: CGSize) -> CGSize {
        var w = size.width
        var h = size.height
        if let min = options.minSize {
            w = max(w, min.width)
            h = max(h, min.height)
        }
        if let maxS = options.maxSize {
            w = min(w, maxS.width)
            h = min(h, maxS.height)
        }
        return CGSize(width: w, height: h)
    }

    /// 根据最终尺寸应用约束：
    /// - 填充：当尺寸与可用区域近似相等（含 `contentInsets` 与 `useSafeArea`）时，四边锚定填充容器。
    /// - 非填充：固定宽高，按 `LayoutOptions` 的水平/垂直对齐锚定到对应边或中心。
    /// - 约束管理：在应用前撤销上次激活的约束，避免重复与冲突。
    private func layoutPreviewView(with size: CGSize) {
        NSLayoutConstraint.deactivate(activeConstraints)
        activeConstraints.removeAll()

        previewView.translatesAutoresizingMaskIntoConstraints = false
        let topAnchor = options.useSafeArea ? view.safeAreaLayoutGuide.topAnchor : view.topAnchor
        let bottomAnchor = options.useSafeArea ? view.safeAreaLayoutGuide.bottomAnchor : view.bottomAnchor
        let leadingAnchor = options.useSafeArea ? view.safeAreaLayoutGuide.leadingAnchor : view.leadingAnchor
        let trailingAnchor = options.useSafeArea ? view.safeAreaLayoutGuide.trailingAnchor : view.trailingAnchor
        let centerXAnchor = options.useSafeArea ? view.safeAreaLayoutGuide.centerXAnchor : view.centerXAnchor
        let centerYAnchor = options.useSafeArea ? view.safeAreaLayoutGuide.centerYAnchor : view.centerYAnchor

        let inset = options.contentInsets
        let containerSize = options.useSafeArea ? view.safeAreaLayoutGuide.layoutFrame.size : view.bounds.size
        let insetWidth = max(containerSize.width - (inset.left + inset.right), 0)
        let insetHeight = max(containerSize.height - (inset.top + inset.bottom), 0)
        let fillsContainer = abs(size.width - insetWidth) < 0.5 && abs(size.height - insetHeight) < 0.5

        if fillsContainer {
            let constraints = [
                previewView.topAnchor.constraint(equalTo: topAnchor, constant: inset.top),
                previewView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset.left),
                previewView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset.right),
                previewView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset.bottom)
            ]
            NSLayoutConstraint.activate(constraints)
            activeConstraints.append(contentsOf: constraints)
        } else {
            var constraints: [NSLayoutConstraint] = [
                previewView.widthAnchor.constraint(equalToConstant: size.width),
                previewView.heightAnchor.constraint(equalToConstant: size.height)
            ]

            switch options.horizontalAlignment {
            case .leading:
                constraints.append(previewView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset.left))
            case .center:
                constraints.append(previewView.centerXAnchor.constraint(equalTo: centerXAnchor))
            case .trailing:
                constraints.append(previewView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset.right))
            }

            switch options.verticalAlignment {
            case .top:
                constraints.append(previewView.topAnchor.constraint(equalTo: topAnchor, constant: inset.top))
            case .center:
                constraints.append(previewView.centerYAnchor.constraint(equalTo: centerYAnchor))
            case .bottom:
                constraints.append(previewView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset.bottom))
            }

            NSLayoutConstraint.activate(constraints)
            activeConstraints.append(contentsOf: constraints)
        }
    }
}


// 示例1: 外部设置固定 size
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    PreviewViewController {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        view.backgroundColor = .red
        return view
    }
}

// 示例2: 设置为跟容器一样大
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    PreviewViewController {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: CGFloat.infinity, height: CGFloat.infinity))
        view.backgroundColor = .blue
        return view
    }
}

// 示例3: 依赖 Auto Layout (systemLayoutSizeFitting)
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    PreviewViewController {
        let label = UILabel()
        label.text = "Hello World"
        label.sizeToFit()
        return label
    }
}

// 示例4: 自定义 sizeThatFits
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    PreviewViewController {
        let customView = CustomView()
        customView.backgroundColor = .systemPink
        return customView
    }
}

// 示例5: 使用 LayoutOptions — 居左、顶部，对齐安全区并留白
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    let opts = LayoutOptions(
        horizontalAlignment: .leading,
        verticalAlignment: .top,
        contentInsets: UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16),
        useSafeArea: true
    )
    PreviewViewController(options: opts) {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 120, height: 80))
        v.backgroundColor = .systemGreen
        return v
    }
}

// 示例6: Infinity 填充 + 内边距
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    let opts = LayoutOptions(contentInsets: UIEdgeInsets(top: 24, left: 24, bottom: 24, right: 24), useSafeArea: true)
    PreviewViewController(options: opts) {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: CGFloat.infinity, height: CGFloat.infinity))
        v.backgroundColor = .systemTeal
        v.layer.cornerRadius = 16
        return v
    }
}

// 示例7: 最大尺寸限制并靠右下对齐
@available(iOS 17.0, macOS 14.0, tvOS 17.0, *)
#Preview {
    let opts = LayoutOptions(
        horizontalAlignment: .trailing,
        verticalAlignment: .bottom,
        maxSize: CGSize(width: 200, height: 200)
    )
    PreviewViewController(options: opts) {
        let label = UILabel()
        label.text = "Clamped Size"
        label.backgroundColor = .systemYellow
        label.sizeToFit()
        return label
    }
}

/// 示例中的自定义视图，用于演示 `sizeThatFits(_:)` 的用法。
internal class CustomView: UIView {
    /// 返回固定大小，供预览控制器使用
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        return CGSize(width: 200, height: 150)
    }
}
