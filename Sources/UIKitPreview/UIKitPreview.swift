// UIKitPreview.swift
// 在 Xcode 的 SwiftUI `#Preview` 中预览任意 UIKit 视图的辅助控制器。
// 功能要点：
// 1) 支持三种尺寸确定策略：显式 `frame.size`、`sizeThatFits(_:)`、Auto Layout 的 `systemLayoutSizeFitting`。
// 2) 支持使用 `CGFloat.infinity` 表示跟容器同宽/同高或同时填满容器。
// 3) 未能确定有效尺寸时主动抛出错误，帮助开发者尽早发现问题。
// 使用方式见文件末尾的 `#Preview` 示例。
import UIKit

/// PreviewViewController 让任意 `UIView` 可以在 SwiftUI 的 `#Preview` 中展示。
/// - 目标：不依赖 Storyboard/Nib，纯代码即可快速预览。
/// - 尺寸策略优先级：显式尺寸 > `sizeThatFits(_:)` > Auto Layout。
/// - 容器填充：当宽/高为 `CGFloat.infinity` 时按容器维度填充。
@available(iOS 13.0, *)
open class PreviewViewController: UIViewController {

    /// 需要被预览的 `UIView` 实例
    private let previewView: UIView
    /// 记录外部传入的显式尺寸（当 `frame.size` 为有效非零值时）
    private let explicitSize: CGSize?

    /// 使用已构造好的 `UIView` 进行初始化。
    /// 如果该视图的 `frame.size` 为有效非零值，则记为显式尺寸以优先使用。
    public init(_ previewView: UIView) {
        self.previewView = previewView
        // 读取并记录外部设置的尺寸（有效且非零）
        let size = previewView.frame.size
        self.explicitSize = (size != .zero && size.width > 0 && size.height > 0) ? size : nil
        super.init(nibName: nil, bundle: nil)
    }

    /// 通过构建闭包创建需要预览的视图，便于在 `#Preview` 中使用。
    public convenience init(viewBuilder: () -> UIView) {
        self.init(viewBuilder())
    }

    /// 不支持从 `Interface Builder` 解码初始化。
    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 生命周期：视图加载完成后设置背景色、添加子视图并决定布局。
    open override func viewDidLoad() {
        super.viewDidLoad()

        // 设定预览容器背景色，便于观察
        view.backgroundColor = .white
        view.addSubview(previewView)

        // 确定最终使用的尺寸（显式 > sizeThatFits > Auto Layout）
        let finalSize = determineFinalSize()

        // 根据最终尺寸进行布局
        layoutPreviewView(with: finalSize)
    }

    /// 根据优先级依次尝试确定预览视图的尺寸：
    /// 1) 外部显式设置的 `frame.size`
    /// 2) 视图实现的 `sizeThatFits(_:)`
    /// 3) Auto Layout 的 `systemLayoutSizeFitting`
    /// 若均无法得到有效尺寸，则抛出错误提示开发者需要提供尺寸策略。
    private func determineFinalSize() -> CGSize {
        // 1. 如果外部设置了 size，以外部为主
        if let explicitSize = explicitSize {
            // 检查是否是 infinity (表示跟容器一样大)
            if explicitSize.width == .infinity && explicitSize.height == .infinity {
                return view.bounds.size
            } else if explicitSize.width == .infinity {
                return CGSize(width: view.bounds.width, height: explicitSize.height)
            } else if explicitSize.height == .infinity {
                return CGSize(width: explicitSize.width, height: view.bounds.height)
            } else {
                return explicitSize
            }
        }

        // 2. 外部没有设置 size，查看 sizeThatFits
        let fittingSize = previewView.sizeThatFits(view.bounds.size)
        if fittingSize != .zero && fittingSize.width > 0 && fittingSize.height > 0 {
            return fittingSize
        }

        // 3. 查看 systemLayoutSizeFitting
        let systemSize = previewView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        if systemSize != .zero && systemSize.width > 0 && systemSize.height > 0 {
            return systemSize
        }

        // 4. 都没有有效值，报错
        fatalError("PreviewView must have a valid size. Either set frame.size explicitly, implement sizeThatFits(_:), or use Auto Layout constraints.")
    }

    /// 根据决定好的尺寸进行布局：
    /// - 若尺寸等于容器大小：直接填充整个容器；
    /// - 否则：使用约束将视图居中，并固定宽高。
    private func layoutPreviewView(with size: CGSize) {
        // 如果 size 等于容器大小，填充整个容器
        if size == view.bounds.size {
            previewView.frame = view.bounds
            previewView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        } else {
            // 否则居中显示
            previewView.translatesAutoresizingMaskIntoConstraints = false

            NSLayoutConstraint.activate([
                previewView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                previewView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                previewView.widthAnchor.constraint(equalToConstant: size.width),
                previewView.heightAnchor.constraint(equalToConstant: size.height)
            ])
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
        return customView
    }
}

/// 示例中的自定义视图，用于演示 `sizeThatFits(_:)` 的用法。
internal class CustomView: UIView {
    /// 返回固定大小，供预览控制器使用
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        return CGSize(width: 200, height: 150)
    }
}
