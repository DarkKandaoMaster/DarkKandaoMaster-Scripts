// 用法：平时用搜狗，长按 fn 用微信输入法说话；微信输入法会把当前输入法切成它自己，本程序等文字上屏后自动切回原来的输入法
// 依据（2026-12-27 实测微信输入法 3.0.4）：说话时先占用麦克风，约 0.15 秒后切到微信输入法并弹出语音浮窗；
// 松开 fn 后麦克风关，约 0.9 秒浮窗消失（文字已上屏），所以等浮窗消失再切回
// 说话期间系统读不到 fn（被微信输入法拦了），所以靠"切到微信那一刻麦克风开着 + 出现语音浮窗"判断是在说话；手动切到微信不会被切回
// 不需要任何系统权限
import Cocoa
import Carbon
import CoreAudio

let weTypeID = "com.tencent.inputmethod.wetype.pinyin"

func log(_ s: String) {
    let f = DateFormatter(); f.dateFormat = "MM-dd HH:mm:ss.SSS"
    print("\(f.string(from: Date()))  \(s)"); fflush(stdout)
}

func sourceID(_ src: TISInputSource) -> String {
    guard let p = TISGetInputSourceProperty(src, kTISPropertyInputSourceID) else { return "" }
    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
}
func currentSourceID() -> String { sourceID(TISCopyCurrentKeyboardInputSource().takeRetainedValue()) }

func selectSource(_ id: String) -> Bool {
    let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
    guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
          let src = list.first else { return false }
    return TISSelectInputSource(src) == noErr
}

// 默认麦克风是否正被某个程序占用
func micInUse() -> Bool {
    var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var dev = AudioDeviceID(0); var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
    addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
    var running: UInt32 = 0; size = 4
    AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &running)
    return running != 0
}

// 微信输入法的语音浮窗：WeType 进程的最高层级窗口（layer 很大，约 200~350 宽、130~180 高）
func voiceWindowVisible() -> Bool {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }
    for w in list {
        guard (w[kCGWindowOwnerName as String] as? String) == "微信输入法" else { continue }
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
        let h = b["Height"] as? Double ?? 0
        if layer > 1000 && h >= 100 { return true }
    }
    return false
}

var lastOther = currentSourceID() == weTypeID ? "" : currentSourceID() // 最近一个非微信的输入法
var sessionTimer: Timer?

func startSession(backTo: String) {
    sessionTimer?.invalidate()
    let start = Date()
    var seenWindow = false
    var goneAt: Date?
    log("开始语音，结束后切回 \(backTo)")
    sessionTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { t in
        let elapsed = Date().timeIntervalSince(start)
        if currentSourceID() != weTypeID { log("已不在微信输入法，放弃"); t.invalidate(); return }
        let visible = voiceWindowVisible()
        if visible { seenWindow = true; goneAt = nil }
        if !seenWindow {
            if elapsed > 1.0 { log("1 秒内没出现语音浮窗，当作手动切换，不管"); t.invalidate() }
            return
        }
        if !visible {
            if goneAt == nil { goneAt = Date() }
            if Date().timeIntervalSince(goneAt!) >= 0.15 { // 浮窗消失后稍等一下，防止丢字
                t.invalidate()
                let ok = selectSource(backTo)
                log("浮窗消失，切回 \(backTo)：\(ok ? "成功" : "失败")，当前 \(currentSourceID())")
            }
            return
        }
        if elapsed > 120 { log("超过 120 秒，放弃"); t.invalidate() }
    }
}

func onSourceChanged() {
    let now = currentSourceID()
    if now != weTypeID { lastOther = now; return }
    guard !lastOther.isEmpty else { return }
    if micInUse() { startSession(backTo: lastOther) }
}

DistributedNotificationCenter.default().addObserver(
    forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
    object: nil, queue: .main) { _ in onSourceChanged() }

log("已启动，当前输入法 \(currentSourceID())")
RunLoop.main.run()
