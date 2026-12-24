import SwiftUI

struct SettingsView: View {
    @ObservedObject var notifier = Notifier.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage("defaultLead") private var defaultLead: Int = 5

    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("提醒权限") {
                    HStack(spacing: 8) {
                        Image(systemName: notifier.authorized ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(notifier.authorized ? .green : .red)
                        Text(notifier.authorized ? "通知权限已开启" : "还没开通知权限，到点收不到提醒")
                    }
                    Button("开启通知 / 请求授权") {
                        notifier.requestAuthorization { granted in
                            message = granted ? "通知权限已开启 ✓" : "没拿到权限，请到 系统设置 → 通知 → 拾光记事 里打开"
                        }
                    }
                    Button("5 秒后试一下提醒") {
                        notifier.scheduleTest(after: 5)
                        message = "已安排好：5 秒后锁屏或按 Home 键，等通知弹出"
                    }
                    if !message.isEmpty {
                        Text(message)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }

                Section("新待办默认提前") {
                    Stepper("提前 \(defaultLead) 分钟", value: $defaultLead, in: 0...120, step: 5)
                }

                Section("关于") {
                    Text("拾光记事 iOS 版 1.0")
                    Text("数据只存在这台手机里，卸载会清空，不上传服务器。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Text("提醒靠 iPhone 系统通知：到点响提示音、弹横幅，锁屏也会提醒。苹果不允许第三方 App 像安卓那样弹全屏闹钟页并一直响铃，这是系统限制。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Text("语音输入：点输入框后，用 iPhone 键盘右下角的麦克风（听写）说话即可。苹果不允许 App 自动发短信，所以这版没有短信提醒。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                notifier.refreshStatus()
            }
        }
    }
}
