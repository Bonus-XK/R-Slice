package backend.crash;

import haxe.Exception;
import flixel.system.debug.log.LogStyle;
import backend.VsliceOptions;
#if sys
import haxe.PosInfos;
import openfl.display.Sprite;
import haxe.Log;

class Logger{
    private static var file:FileOutput;
    public static var enforceLogSettings:Bool = false;
    // [RSlice] 日志去重节流: 某些模组脚本每帧写同一条警告(例如不存在的 shader 参数),
    // 逐行格式化 + 写文件 + flush 会把帧率拖垮; 这里 1 秒内的重复消息只计数不写盘。
    private static var lastMsg:String = null;
    private static var lastMsgTime:Float = 0;
    private static var lastMsgRepeats:Int = 0;
    private static final REPEAT_SUPPRESS_WINDOW:Float = 1.0;
    public static function startLogging() {
        #if LEGACY_PSYCH
        file = File.write("latest.log");
        #else
        try{
            file = File.write(StorageUtil.getStorageDirectory()+"/latest.log");
        }
        catch(x:Exception){
            #if (LEGACY_PSYCH)
            FlxG.stage.window.alert(x.message, "File logging failed to init");
            #else
            #if macos
            if(StorageUtil.getStorageDirectory().contains("AppTranslocation"))
                CoolUtil.showPopUp("MacOS decided to isolate RSlice from the rest of your system!"+
                "As such, you need to move RSlice away from the \"Downloads\" folder into either your applications, or another folder.","File logging failed to init");
            else
            #end
            CoolUtil.showPopUp(x.message,"File logging failed to init");
            #end
        }
        LogStyle.WARNING.onLog.add(log);
        LogStyle.ERROR.onLog.add(log);
        #end
        Log.trace = log;
    }
    
    private static function log(v:Dynamic, ?infos:PosInfos):Void {
        var now:Float = haxe.Timer.stamp();
        var rawMsg:String = Std.string(v);
        if (lastMsg != null && rawMsg == lastMsg && now - lastMsgTime < REPEAT_SUPPRESS_WINDOW)
        {
            lastMsgRepeats++;
            return;
        }
        var str = Log.formatOutput(v,infos);
        var prefix:String = '';
        if (lastMsgRepeats > 0)
        {
            prefix = '(last log repeated ' + lastMsgRepeats + ' times)\n';
            lastMsgRepeats = 0;
        }
        lastMsg = rawMsg;
        lastMsgTime = now;
        str = prefix + str;
        #if FIREBASE_CRASH_HANDLER
        Crashlytics.log(str);
        #end
        if(enforceLogSettings){
            if(VsliceOptions.LOGGING == "None") return;
            if(VsliceOptions.LOGGING == "Console") Sys.println(str);
            if(VsliceOptions.LOGGING == "File" && file != null) {
                file.writeString(str+"\n");
                file.flush();
            }
        }
        else{
            #if debug
            Sys.println(str);
            #else
            if( file != null) {
                file.writeString(str+"\n");
                file.flush();
            }
            #end
        }
    }
}
#end