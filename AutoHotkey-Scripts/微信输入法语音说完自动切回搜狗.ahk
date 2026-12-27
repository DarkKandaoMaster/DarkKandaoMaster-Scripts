#Requires AutoHotkey v2.0 ;我的AutoHotkey是2.0版本的，v2和v1语法不同，所以写上这么一句，如果使用v1解释器运行该脚本那么会报错
#SingleInstance Force ;同一脚本只允许一个实例在运行，重复运行时用新实例替换旧实例，不弹询问框
#NoTrayIcon ;运行该脚本时不显示托盘图标
;用法：平时用搜狗打字，按住右Alt用微信输入法语音输入（微信输入法自己的全局快捷键），松开右Alt后等文字上屏，本脚本自动按 Ctrl+, 切回搜狗
;判断“文字上屏了”的依据（2026-12-27 实测微信输入法 3.0.5.10）：语音时 wetype_update.exe 会显示标题为“语音输入”的浮窗，
;松开右Alt约0.1秒后麦克风关闭，约0.85秒后文字上屏，约0.95秒后浮窗消失；所以等浮窗消失再切回
;Ctrl+, 是搜狗设置里“输入法管理器”下的“搜狗输入法快捷键”，改了那边这里也要改

voiceWin := "语音输入 ahk_class wetype.flutter.setting ahk_exe wetype_update.exe" ;微信输入法的语音浮窗
switchKey := "^," ;切到搜狗的快捷键

~RAlt Up::{ ;~ 表示不拦截右Alt，照常交给微信输入法
    if !WinExist(voiceWin) ;松开时没有语音浮窗，说明这次不是语音输入（比如只是短按了一下），什么都不做
        return
    if !WinWaitClose(voiceWin, , 15) ;等浮窗消失（文字上屏后才消失），最多等15秒，超时就不切，免得切早丢字
        return
    Sleep(150) ;浮窗消失后再稍等一下，留点余量
    Send(switchKey)
}
