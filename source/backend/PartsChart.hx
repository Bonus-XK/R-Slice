package backend;

import backend.Song.SwagSong;
import backend.Song.SwagSection;
import StringTools;
import haxe.Json;
import haxe.io.Bytes;
import sys.FileSystem;
import sys.io.File;

/**
 * [RSlice] Parts 组合难度（移植自 Meteoric Engine 的 Parts 模式）
 *
 * 模组（如 stupid-griefer-overchart）把一首歌拆成 <song>-1.mec ... <song>-N.mec 多个 Part，
 * 每个 Part 内含数千万颗堆叠微音符；开启 Parts 组合模式后，难度列表会追加 "Parts"，
 * 选中它时通过 PackedScanner 以 **共享合并状态** 流式扫描全部 Part：
 *   - 同轨 ±15ms 内的堆叠音符合并为一个簇（density 计数）；
 *   - 合并后的簇数只有几万，直接把簇转成 RSlice 的普通 SwagSong 音符（1 簇 = 1 个可玩音符）。
 * 扫描结果落盘缓存（chartcache/parts-*.json），二次进歌毫秒级跳过 66 个 Part 的流式扫描。
 */
class PartsChart
{
	public static inline var PARTS_DIFFICULTY:String = 'Parts';
	/** 堆叠合并窗口（毫秒），与 Meteoric 默认 ghostRange 一致。 */
	public static inline var GHOST_RANGE:Float = 15.0;

	// [RSlice] 最近一次载入/扫描统计（供侧边 Note 数量栏显示）
	public static var lastRaw:Float = 0;
	public static var lastMerged:Float = 0;
	public static var lastTotalNotes:Float = 0;
	public static var lastParts:Int = 0;

	public static function isPartsDifficulty(name:String):Bool
	{
		return name != null && name.toLowerCase() == 'parts';
	}

	public static function isPartsChartName(jsonInput:String):Bool
	{
		if (jsonInput == null) return false;
		var cut:Int = jsonInput.lastIndexOf('-');
		if (cut <= 0) return false;
		return isPartsDifficulty(jsonInput.substr(cut + 1));
	}

	public static function isCombo(jsonInput:String):Bool
	{
		return jsonInput != null && (jsonInput.indexOf('+') >= 0 || isPartsChartName(jsonInput));
	}

	/**
	 * 解析组合谱面的「存在性凭证」路径（同 Meteoric：返回第一个真实存在的 Part 路径）。
	 */
	public static function resolveChartPath(jsonInput:String, ?folder:String):String
	{
		var paths:Array<String> = resolvePartPaths(jsonInput, folder == null ? jsonInput : folder);
		if (paths == null) return null;
		for (p in paths)
			if (p != null && NativeFileSystem.exists(p)) return p;
		return null;
	}

	/** 把 `song-1+2+3` 或 `song-parts` 解析成各 Part 的实际文件路径列表。 */
	public static function resolvePartPaths(jsonInput:String, folder:String):Array<String>
	{
		if (jsonInput == null || folder == null) return null;
		if (jsonInput.indexOf('+') < 0 && !isPartsChartName(jsonInput)) return null;
		var songBase:String = Paths.formatToSongPath(folder);
		var jsonName:String = Paths.formatToSongPath(jsonInput);
		var cut:Int = jsonName.lastIndexOf('-');
		if (cut <= 0) return null;
		var base:String = jsonName.substr(0, cut);
		var combo:String = jsonName.substr(cut + 1);
		var parts:Array<String> = combo.split('+');

		if (parts.length == 1 && StringTools.trim(parts[0]).toLowerCase() == 'parts')
			return enumerateAllPartPaths(base, folder);

		var out:Array<String> = [];
		for (p in parts)
		{
			var t:String = StringTools.trim(p);
			if (t.length == 0) continue;
			var resolved:String = resolveSingleChartPath(base + '-' + t, folder);
			if (resolved != null) out.push(resolved);
		}
		if (out.length < 2) return null;
		return out;
	}

	static function resolveSingleChartPath(partName:String, folder:String):String
	{
		var key:String = Paths.formatToSongPath(folder) + '/' + Paths.formatToSongPath(partName);
		var jsonPath:String = Paths.json(key);
		var mecPath:String = jsonPath.substr(0, jsonPath.length - 5) + '.mec';
		if (NativeFileSystem.exists(mecPath)) return mecPath;
		if (NativeFileSystem.exists(jsonPath)) return jsonPath;
		return null;
	}

	/**
	 * 枚举 <base>-<数字>.mec/.json 的全部 Part（按数字序排序；同序号 .mec 优先）。
	 */
	static function enumerateAllPartPaths(base:String, folder:String):Array<String>
	{
		var songBase:String = Paths.formatToSongPath(base);
		var rel:String = 'data/' + songBase + '/';
		var roots:Array<String> = [];
		var seen:Map<String, Bool> = new Map();
		function addRoot(r:String):Void
		{
			if (r == null || r.length == 0 || seen.exists(r)) return;
			seen.set(r, true);
			roots.push(r);
		}
		addRoot(Mods.currentModDirectory);
		for (m in Mods.getGlobalMods()) addRoot(m);
		#if MODS_ALLOWED
		for (m in Mods.getModDirectories()) addRoot(m);
		#end

		var dirs:Array<String> = [];
		var dirSeen:Map<String, Bool> = new Map();
		function addDir(d:String):Void
		{
			if (d == null || dirSeen.exists(d)) return;
			if (NativeFileSystem.exists(d) && NativeFileSystem.isDirectory(d))
			{
				dirSeen.set(d, true);
				dirs.push(d);
			}
		}
		for (root in roots) addDir(Paths.mods(root + '/' + rel));
		addDir(Paths.mods(rel));
		// 本体资源目录兜底
		var assetDir:String = Paths.getFolderPath(rel.substr(0, rel.length - 1));
		addDir(assetDir);

		var prefix:String = base + '-';
		for (dir in dirs)
		{
			var byNum:Map<Int, String> = new Map();
			var numOf:Map<String, Int> = new Map();
			var files:Array<String> = NativeFileSystem.readDirectory(dir);
			for (f in files)
			{
				if (!StringTools.startsWith(f, prefix)) continue;
				var extLen:Int = 0;
				if (StringTools.endsWith(f, '.mec')) extLen = 4;
				else if (StringTools.endsWith(f, '.json')) extLen = 5;
				else continue;
				var numStr:String = f.substr(prefix.length, f.length - prefix.length - extLen);
				var n:Null<Int> = Std.parseInt(numStr);
				if (n == null) continue;
				var full:String = dir + '/' + f;
				var prev:String = byNum.get(n);
				if (prev != null && StringTools.endsWith(prev, '.mec')) continue;
				byNum.set(n, full);
				numOf.set(full, n);
			}
			var count:Int = 0;
			for (_ in byNum.keys()) count++;
			if (count < 2) continue;
			var paths:Array<String> = [for (k in byNum.keys()) byNum.get(k)];
			paths.sort(function(a:String, b:String):Int return numOf.get(a) - numOf.get(b));
			trace('[PARTS] enumerate base=' + base + ' dir=' + dir + ' found=' + paths.length);
			return paths;
		}
		return null;
	}

	/** 读取谱面文件原始字节（.mec 保持压缩态，不整份解压）。 */
	static function readRawBytes(path:String):Bytes
	{
		#if sys
		if (FileSystem.exists(path)) return File.getBytes(path);
		#end
		var key:String = path;
		if (StringTools.startsWith(key, 'assets/')) key = key.substr(7);
		return openfl.Assets.getBytes(key);
	}

	// ---------------- 轻量 JSON 字段提取（只用于 8KB 头部预览） ----------------
	static inline function isWs(c:Int):Bool
	{
		return c == 32 || c == 10 || c == 13 || c == 9;
	}

	static function fieldValueStart(head:String, key:String):Int
	{
		var pat:String = '"' + key + '"';
		var i:Int = head.indexOf(pat);
		if (i < 0) return -1;
		var j:Int = i + pat.length;
		while (j < head.length && isWs(head.charCodeAt(j))) j++;
		if (j >= head.length || head.charAt(j) != ':') return -1;
		j++;
		while (j < head.length && isWs(head.charCodeAt(j))) j++;
		return j;
	}

	static function headString(head:String, key:String, def:String):String
	{
		var i:Int = fieldValueStart(head, key);
		if (i < 0 || i >= head.length || head.charAt(i) != '"') return def;
		i++;
		var sb:StringBuf = new StringBuf();
		while (i < head.length)
		{
			var c:String = head.charAt(i++);
			if (c == '\\')
			{
				if (i < head.length) sb.add(head.charAt(i++));
			}
			else if (c == '"') break;
			else sb.add(c);
		}
		return sb.toString();
	}

	static function headNumber(head:String, key:String, def:Float):Float
	{
		var i:Int = fieldValueStart(head, key);
		if (i < 0) return def;
		var j:Int = i;
		while (j < head.length)
		{
			var c:Int = head.charCodeAt(j);
			if ((c >= 48 && c <= 57) || c == 45 || c == 43 || c == 46 || c == 101 || c == 69) j++;
			else break;
		}
		if (j <= i) return def;
		var v:Null<Float> = Std.parseFloat(head.substr(i, j - i));
		return (v == null || Math.isNaN(v)) ? def : v;
	}

	static function headBool(head:String, key:String, def:Bool):Bool
	{
		var i:Int = fieldValueStart(head, key);
		if (i < 0) return def;
		if (StringTools.startsWith(head.substr(i), 'true')) return true;
		if (StringTools.startsWith(head.substr(i), 'false')) return false;
		return def;
	}

	// ---------------- 组合谱面加载 ----------------

	/** 组合难度入口：返回可直接交给 RSlice PlayState.generateSong 的普通 SwagSong。 */
	public static function loadCombo(jsonInput:String, ?folder:String):SwagSong
	{
		var t0:Float = Sys.time();
		if (folder == null) folder = jsonInput;
		var partPaths:Array<String> = resolvePartPaths(jsonInput, folder);
		trace('[PARTS] loadCombo jsonInput=' + jsonInput + ' folder=' + folder
			+ ' resolved=' + (partPaths == null ? 'null' : Std.string(partPaths.length)));
		if (partPaths == null || partPaths.length == 0) return null;

		var firstPath:String = partPaths[0];
		var firstBytes:Bytes = readRawBytes(firstPath);
		if (firstBytes == null) return null;
		var head:String = null;
		if (ChartCodec.isPacked(firstBytes))
		{
			var hh:ChartHeader = ChartCodec.readHeader(firstBytes);
			head = ChartCodec.headText(firstBytes, hh, 8192);
		}
		else
		{
			head = firstBytes.toString();
			if (head.length > 8192) head = head.substr(0, 8192);
		}
		if (head == null || head.length == 0) return null;

		var meta = {
			song: headString(head, 'song', 'stupid-griefer'),
			bpm: headNumber(head, 'bpm', 120.0),
			speed: headNumber(head, 'speed', 1.0),
			player1: headString(head, 'player1', 'bf'),
			player2: headString(head, 'player2', 'dad'),
			gfVersion: headString(head, 'gfVersion', 'gf'),
			stage: headString(head, 'stage', 'stage'),
			needsVoices: headBool(head, 'needsVoices', true),
			offset: headNumber(head, 'offset', 0.0),
			arrowSkin: headString(head, 'arrowSkin', null),
			splashSkin: headString(head, 'splashSkin', null),
			format: headString(head, 'format', '')
		};
		if (meta.bpm <= 0) meta.bpm = 120.0;

		// ---- 查缓存 ----
		var cacheFile:String = cachePathFor(partPaths);
		var clusters:Array<PackedChart> = null;
		var usedParts:Int = 0;
		if (cacheFile != null)
		{
			clusters = tryLoadCache(cacheFile);
			if (clusters != null) usedParts = partPaths.length;
			else trace('[PARTS] cache miss: ' + cacheFile);
		}
		else trace('[PARTS] cache disabled (no cache dir)');

		if (clusters == null)
		{
			clusters = scanParts(partPaths, meta.format, meta.bpm);
			usedParts = partPaths.length;
			if (clusters == null) return null;
			if (cacheFile != null) trySaveCache(cacheFile, clusters);
		}

		var song:SwagSong = cast {
			song: meta.song,
			notes: [],
			events: [],
			bpm: meta.bpm,
			needsVoices: meta.needsVoices,
			speed: meta.speed,
			offset: meta.offset,
			player1: meta.player1,
			player2: meta.player2,
			gfVersion: meta.gfVersion,
			stage: meta.stage,
			format: 'psych_v1',
			arrowSkin: meta.arrowSkin,
			splashSkin: meta.splashSkin
		};
		buildSections(song, clusters, meta.bpm);
		// [RSlice] 供侧边栏显示的谱面统计
		if (lastParts <= 0) lastParts = usedParts;
		Reflect.setField(song, 'noteStatsRaw', lastRaw);
		Reflect.setField(song, 'noteStatsMerged', lastMerged);
		Reflect.setField(song, 'noteStatsTotal', lastTotalNotes);
		Reflect.setField(song, 'noteStatsClusters', clusters.length);
		Reflect.setField(song, 'noteStatsParts', lastParts);
		trace('[PARTS] combo ready parts=' + usedParts + ' clusters=' + clusters.length
			+ ' sections=' + song.notes.length + ' bpm=' + meta.bpm
			+ ' elapsed=' + (Math.round((Sys.time() - t0) * 100) / 100) + 's');
		return song;
	}

	static function scanParts(partPaths:Array<String>, partsFmt:String, bpm:Float):Array<PackedChart>
	{
		Song.ensureCodec();
		var absCols:Bool = (partsFmt != null && StringTools.startsWith(partsFmt, 'psych_v1'));

		// [RSlice] 结构化 .mec 快路径: 跳过 JSON 重建与 PackedScanner 文本解析,
		// 直接按 skeleton + varint 流合并, 冷扫描从十几分钟级降到分钟级以内。
		#if sys
		var allStructured:Bool = partPaths.length > 0;
		for (p in partPaths)
		{
			if (p == null || !PartsFastScan.isStructuredPacked(p))
			{
				allStructured = false;
				break;
			}
		}
		if (allStructured)
		{
			var tFast:Float = Sys.time();
			var fast:PartsFastScan = new PartsFastScan();
			fast.absoluteCols = absCols;
			fast.ghostRange = GHOST_RANGE;
			var ok:Bool = true;
			var usedFast:Int = 0;
			for (p in partPaths)
			{
				if (!fast.scanPart(p))
				{
					ok = false;
					break;
				}
				usedFast++;
				#if cpp
				try { cpp.vm.Gc.run(true); } catch (eGc:Dynamic) {}
				#end
				if (usedFast % 10 == 0 || usedFast == partPaths.length)
					trace('[PARTS] fast scanned ' + usedFast + '/' + partPaths.length + ' parts...');
			}
			if (ok)
			{
				lastRaw = fast.rawCount;
				lastMerged = fast.mergedAway;
				lastTotalNotes = fast.totalNotes;
				lastParts = usedFast;
				trace('[PARTS] scanned(fast) parts=' + usedFast + ' raw=' + fast.rawCount + ' merged=' + fast.mergedAway
					+ ' clusters=' + fast.out.length + ' totalNotes=' + fast.totalNotes
					+ ' scanTime=' + (Math.round((Sys.time() - tFast) * 100) / 100) + 's');
				if (!fast.sawAnyNote) return null;
				return fast.out;
			}
			trace('[PARTS] fast scan failed, falling back to PackedScanner');
		}
		#end

		var scanner:PackedScanner = new PackedScanner(GHOST_RANGE, true, 0);
		scanner.keys = 4;
		scanner.absoluteCols = absCols;
		var t0:Float = Sys.time();
		var used:Int = 0;
		for (p in partPaths)
		{
			if (p == null || !FileSystem.exists(p)) continue;
			var bytes:Bytes = File.getBytes(p);
			if (ChartCodec.isPacked(bytes))
			{
				// 流式解压分块喂给扫描器，不物化 GB 级 JSON
				scanner.beginPart(true);
				ChartCodec.inflate(bytes, function(b:Bytes, len:Int):Void scanner.feed(b, len));
				scanner.endPart();
			}
			else
			{
				scanner.scanPart(p);
			}
			used++;
			// [RSlice] struct 解压每个 Part 会产生数百 MB 临时流；即便存档关闭了自动 GC，
			// 这里也必须手动回收, 否则 66 个 Part 连续扫描会累计数十 GB 被系统 OOM 杀死。
			#if cpp
			try { cpp.vm.Gc.run(true); } catch (eGc:Dynamic) {}
			#end
			if (used % 10 == 0 || used == partPaths.length)
				trace('[PARTS] scanned ' + used + '/' + partPaths.length + ' parts...');
		}
		if (used <= 0) return null;
		var st:Dynamic = scanner.stats();
		lastRaw = cast st.raw;
		lastMerged = cast st.merged;
		lastTotalNotes = cast st.totalNotes;
		lastParts = used;
		trace('[PARTS] scanned parts=' + used + ' raw=' + st.raw + ' merged=' + st.merged
			+ ' clusters=' + st.clusters + ' totalNotes=' + st.totalNotes
			+ ' scanTime=' + (Math.round((Sys.time() - t0) * 100) / 100) + 's');
		if (!scanner.sawAnyNote) return null;
		return scanner.result();
	}

	/** 把合并簇转换为 RSlice 普通谱面的 sections（绝对轨道：0..3 玩家侧 / 4..7 对手侧）。 */
	static function buildSections(song:SwagSong, clusters:Array<PackedChart>, bpm:Float):Void
	{
		var secMs:Float = (60 / bpm) * 1000 * 4;
		if (secMs < 1) secMs = 1;
		clusters.sort(function(a:PackedChart, b:PackedChart):Int
		{
			if (a.t < b.t) return -1;
			if (a.t > b.t) return 1;
			return 0;
		});
		var maxT:Float = 0;
		for (c in clusters)
			if (c.t > maxT) maxT = c.t;
		var secCount:Int = Math.ceil(maxT / secMs) + 1;
		if (secCount < 1) secCount = 1;
		var sections:Array<SwagSection> = [];
		for (i in 0...secCount)
		{
			var sec:SwagSection = cast {
				sectionNotes: [],
				sectionBeats: 4.0,
				mustHitSection: true,
				altAnim: false,
				gfSection: false
			};
			sections.push(sec);
		}
		for (c in clusters)
		{
			var laneAbs:Int = c.lane + (c.mustHit ? 0 : 4);
			var density:Int = c.density > 0 ? c.density : 1;
			var entry:Array<Dynamic> = [
				c.t,
				laneAbs,
				c.holdLength,
				(c.noteType != null && c.noteType.length > 0) ? c.noteType : null,
				density
			];
			var si:Int = Std.int(Math.floor(c.t / secMs));
			if (si < 0) si = 0;
			if (si >= secCount) si = secCount - 1;
			sections[si].sectionNotes.push(entry);
		}
		song.notes = sections;
	}

	// ---------------- 簇缓存（chartcache/parts-*.json） ----------------

	static function fnv1a(s:String):String
	{
		var h:Int = 0x811c9dc5;
		for (i in 0...s.length)
		{
			h ^= s.charCodeAt(i);
			h = (h * 0x01000193) & 0xFFFFFFFF;
		}
		var t:String = Std.string(h);
		while (t.length < 8) t = '0' + t;
		return t;
	}

	static function cacheDir():String
	{
		#if sys
		try
		{
			var base:String = null;
			try base = lime.system.System.applicationStorageDirectory catch (e:Dynamic) {}
			if (base == null || base.length == 0) return null;
			var d:String = base + 'RSlice/PsychEngine/chartcache';
			if (!FileSystem.exists(d)) FileSystem.createDirectory(d);
			return d;
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	static function cachePathFor(partPaths:Array<String>):String
	{
		#if sys
		try
		{
			var dir:String = cacheDir();
			if (dir == null) return null;
			var sb:StringBuf = new StringBuf();
			sb.add('parts|v3|gr=' + GHOST_RANGE + '|');
			for (p in partPaths)
			{
				sb.add(p);
				sb.add(':');
				try
				{
					// 只依赖路径与文件大小(不含 mtime): 拷来拷去/跨机器明确可复现
					var st = FileSystem.stat(p);
					sb.add(Std.string(st.size));
				}
				catch (e:Dynamic)
				{
					sb.add('missing');
				}
				sb.add(';');
			}
			return dir + '/parts-' + fnv1a(sb.toString()) + '.json';
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	static function tryLoadCache(path:String):Array<PackedChart>
	{
		#if sys
		try
		{
			// 用户缓存缺失时回退到随应用分发的只读种子缓存(CWD=Resources/chartcache/parts-*.json)
			if (!FileSystem.exists(path))
			{
				var slash:Int = path.lastIndexOf('/');
				if (slash >= 0)
				{
					var alt:String = 'chartcache/' + path.substr(slash + 1);
					if (FileSystem.exists(alt)) path = alt;
				}
			}
			if (!FileSystem.exists(path)) return null;
			var txt:String = File.getContent(path);
			if (txt == null || txt.length == 0) return null;
			var obj:Dynamic = Json.parse(txt);
			// v2 = 簇条目追加第 6 项 density（堆叠密度）；v1 旧缓存无密度，直接视为未命中重新扫描
			if (obj == null || obj.v != 2 || obj.c == null) return null;
			// 统计元数据(旧缓存可能缺失, 缺失时按 0 处理)
			var rawV:Dynamic = Reflect.field(obj, 'raw');
			var mergedV:Dynamic = Reflect.field(obj, 'merged');
			var totalV:Dynamic = Reflect.field(obj, 'total');
			var partsV:Dynamic = Reflect.field(obj, 'parts');
			lastRaw = rawV != null ? cast rawV : 0;
			lastMerged = mergedV != null ? cast mergedV : 0;
			lastTotalNotes = totalV != null ? cast totalV : 0;
			lastParts = partsV != null ? Std.int(partsV) : 0;
			var arr:Array<Dynamic> = obj.c;
			var out:Array<PackedChart> = [];
			for (tmp in arr)
			{
				var e:Array<Dynamic> = tmp;
				var n:PackedChart = new PackedChart();
				n.t = e[0];
				n.lane = Std.int(e[1]);
				n.mustHit = (e[2] == 1);
				n.holdLength = e[3];
				if (e.length > 4 && e[4] != null) n.noteType = Std.string(e[4]);
				n.density = (e.length > 5 && e[5] != null) ? Std.int(e[5]) : 1;
				if (n.density < 1) n.density = 1;
				out.push(n);
			}
			trace('[PARTS] cache hit clusters=' + out.length + ' (' + path + ')');
			return out;
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	static function trySaveCache(path:String, clusters:Array<PackedChart>):Void
	{
		#if sys
		try
		{
			var arr:Array<Dynamic> = [];
			for (c in clusters)
				arr.push([
					c.t,
					c.lane,
					c.mustHit ? 1 : 0,
					c.holdLength,
					(c.noteType != null && c.noteType.length > 0) ? c.noteType : null,
					c.density > 0 ? c.density : 1
				]);
			File.saveContent(path, Json.stringify({
				v: 2,
				raw: lastRaw,
				merged: lastMerged,
				total: lastTotalNotes,
				parts: lastParts,
				c: arr
			}));
		}
		catch (e:Dynamic) {}
		#end
	}
}
