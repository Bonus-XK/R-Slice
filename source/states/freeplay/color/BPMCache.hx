package states.freeplay.color;

//? not psych. uses sys
class BPMCache {
    private static final DEFAULT_BPM_MAP:Map<String,Int> = [
        "tutorial" => 100,
        "bopeebo" => 100,
        "fresh" => 120,
        "dad-battle" => 180,
        "spookeez" => 150,
        "south" => 165,
        "monster" => 95,
        "pico" => 150,
        "philly-nice" => 175,
        "blammed" => 165,
        "satin-panties" => 110,
        "high" => 125,
        "milf" => 180,
        "cocoa" => 100,
        "eggnog" => 150,
        "winter-horrorland" => 159,
        "senpai" => 144,
        "roses" => 120,
        "thorns" => 190,
        "ugh" => 160,
        "guns" => 125,
        "stress" => 178,
    ];
    private var bpmMap:Map<String,Int> = DEFAULT_BPM_MAP.copy();
    private var bpmFinder:EReg = ~/"bpm": *([0-9]+)/g; //TODO fix this regex;
    private var chartClean:EReg = ~/"notes": *\[.*\]/gs;
    /** 只扫描谱面文件首尾各这么多字节，避免把 GB 级超大谱面整个读进内存。 */
    private static final SCAN_CHUNK:Int = 65536;
    public static var instance = new BPMCache();
    public function new() {}

    public function getBPM(sngDataPath:String, fileSngName:String):Int {
        if(bpmMap.exists(sngDataPath)){
            //trace("loading from cache");
            return bpmMap[sngDataPath];
        }
        bpmMap[sngDataPath] = 0;
        if(!NativeFileSystem.exists(sngDataPath)){
            trace('Missing data folder for $fileSngName in $sngDataPath for BPM scrapping!!'); //TODO
            return 0;
        }
        var chartFiles = NativeFileSystem.readDirectory(sngDataPath);

        chartFiles = chartFiles.filter(s -> s.toLowerCase().startsWith(fileSngName) && s.endsWith(".json"));
        for (chartFile in chartFiles)
        {
            var chartPath = sngDataPath + "/" + chartFile;
            if(!NativeFileSystem.exists(chartPath)) continue;

            var headTail = readHeadTail(chartPath);
            if (headTail == null || headTail.length == 0) continue;

            // 谱面里每个 section 都可能带 bpm；优先取文件末尾的歌曲级 bpm（JSON 末尾字段），
            // 找不到再回退到首个匹配。
            var found:Null<Int> = null;
            var r:EReg = bpmFinder;
            var lastMatch:String = null;
            var pos:Int = 0;
            while (pos < headTail.length && r.matchSub(headTail, pos))
            {
                lastMatch = r.matched(1);
                pos = r.matchedPos().pos + r.matchedPos().len;
            }
            if (lastMatch != null)
                found = Std.parseInt(lastMatch);
            if (found != null && found > 0)
            {
                bpmMap[sngDataPath] = found;
                break;
            }
        }
        if (bpmMap[sngDataPath] == 0)
            trace('failed to scrap initial BPM for $fileSngName');
        return bpmMap[sngDataPath];
    }

    /** 读取文件头/尾片段拼成字符串（GB 级谱面也不会整文件加载）。 */
    private function readHeadTail(path:String):String
    {
        #if sys
        try
        {
            var f = sys.io.File.read(path, true);
            f.seek(0, SeekEnd);
            var size:Int = f.tell();
            f.seek(0, SeekBegin);
            var head:String = f.read(Std.int(Math.min(SCAN_CHUNK, size))).toString();
            if (size <= SCAN_CHUNK)
            {
                f.close();
                return head;
            }
            var tailSize:Int = Std.int(Math.min(SCAN_CHUNK, size));
            f.seek(size - tailSize, SeekBegin);
            var tail:String = f.read(tailSize).toString();
            f.close();
            return tail + "\n" + head;
        }
        catch (e:Dynamic)
        {
            return null;
        }
        #else
        var content:String = NativeFileSystem.getContent(path);
        if (content == null) return null;
        return chartClean.replace(content, "");
        #end
    }

    public function clearCache() {
        bpmMap = DEFAULT_BPM_MAP.copy();
    }
}
