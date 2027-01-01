package backend.cne;

import backend.CoolUtil;
import backend.Mods;
import backend.Paths;
import backend.Song;
import backend.Song.SwagSong;
import backend.Song.SwagSection;
import haxe.Json;

using StringTools;

/**
 * CNE (Codename Engine 1.0.1) 歌曲数据兼容层：
 *   songs/<song>/meta.json  + charts/<diff>.json + events.json
 *   -> 转换为 RSlice 的 SwagSong（psych_v1）
 *
 * CNE 谱面格式（funkin.backend.chart.Chart）：
 *   CODENAME  : codenameChart=true + strumLines[].notes 绝对时间
 *   LEGACY    : 旧 FNF 格式（{song: {...}} 小节数组）
 *   PSYCH_NEW : psych_v1 格式
 */
class CNEChart
{
	/** 最近一次成功加载的 CNE 谱面路径（写入 Song._lastPath） */
	public static var lastChartPath:String = null;
	/** 最近一次加载谱面对应的 CNE meta.json */
	public static var lastMeta:Dynamic = null;
	/** 最近一次加载谱面的额外音频后缀（meta.instSuffix / vocalsSuffix） */
	public static var lastInstSuffix:String = '';
	public static var lastVocalsSuffix:String = '';
	/** 最近一次加载谱面的玩家/对手 strumLine 的 vocalsSuffix（CNE 分轨人声命名） */
	public static var lastPlayerVocalsSuffix:String = '';
	public static var lastOppVocalsSuffix:String = '';
	/** 最近一次加载的 CNE 原始事件（ChartEvent 数组），供 CNE 脚本层使用 */
	public static var lastRawEvents:Array<Dynamic> = [];

	// ------------------------------------------------------------------
	// 基础工具
	// ------------------------------------------------------------------

	static function tryParse(text:String):Dynamic
	{
		if (text == null || text.length == 0) return null;
		try return Json.parse(text)
		catch (e:Dynamic) return null;
	}

	public static function colorStringToRGB(color:String):Array<Int>
	{
		if (color != null && color.trim().length > 0)
		{
			try
			{
				var c = CoolUtil.colorFromString(color);
				return [c.red, c.green, c.blue];
			}
			catch (e:Dynamic) {}
		}
		return [146, 113, 253];
	}

	static function field(d:Dynamic, name:String, ?def:Dynamic = null):Dynamic
	{
		if (d == null) return def;
		var v:Dynamic = Reflect.field(d, name);
		return v == null ? def : v;
	}

	static function fNum(d:Dynamic, name:String, def:Float = 0):Float
	{
		var v:Dynamic = field(d, name, null);
		if (v == null) return def;
		var n:Null<Float> = Std.parseFloat(Std.string(v));
		return (n == null || Math.isNaN(n)) ? def : n;
	}

	static function fInt(d:Dynamic, name:String, def:Int = 0):Int
	{
		var v:Dynamic = field(d, name, null);
		if (v == null) return def;
		var n:Null<Int> = Std.parseInt(Std.string(v));
		return n == null ? def : n;
	}

	static function fBool(d:Dynamic, name:String, def:Bool = false):Bool
	{
		var v:Dynamic = field(d, name, null);
		if (v == null) return def;
		if (Std.isOfType(v, Bool)) return cast v;
		var s = Std.string(v).toLowerCase();
		return s == 'true' || s == '1';
	}

	static function pNum(params:Array<Dynamic>, idx:Int, def:Float = 0):Float
	{
		if (params == null || idx < 0 || idx >= params.length || params[idx] == null) return def;
		if (Std.isOfType(params[idx], Bool)) return cast(params[idx], Bool) ? 1 : 0;
		var n:Null<Float> = Std.parseFloat(Std.string(params[idx]));
		return (n == null || Math.isNaN(n)) ? def : n;
	}

	static function pInt(params:Array<Dynamic>, idx:Int, def:Int = 0):Int
	{
		if (params == null || idx < 0 || idx >= params.length || params[idx] == null) return def;
		var n:Null<Int> = Std.parseInt(Std.string(params[idx]));
		return n == null ? def : n;
	}

	static function pBool(params:Array<Dynamic>, idx:Int, def:Bool = false):Bool
	{
		if (params == null || idx < 0 || idx >= params.length || params[idx] == null) return def;
		if (Std.isOfType(params[idx], Bool)) return cast params[idx];
		var s = Std.string(params[idx]).toLowerCase();
		return s == 'true' || s == '1';
	}

	// ------------------------------------------------------------------
	// 目录/元数据
	// ------------------------------------------------------------------

	/** 在当前 CNE mod 的 songs/ 下查找真实目录名（允许大小写与空格差异） */
	public static function findSongFolder(mod:String, songName:String):Null<String>
	{
		#if sys
		if (mod == null || songName == null || songName.length == 0) return null;
		var songsRoot = CNECompat.modRoot(mod) + 'songs/';
		if (!CNECompat.fsIsDir(songsRoot)) return null;
		if (CNECompat.fsIsDir(songsRoot + songName)) return songName;
		var formatted = Paths.formatToSongPath(songName);
		var resolved = CNECompat.resolveSongFolder(mod, formatted);
		if (resolved != formatted && CNECompat.fsIsDir(songsRoot + resolved)) return resolved;
		if (CNECompat.fsIsDir(songsRoot + formatted)) return formatted;
		return null;
		#else
		return null;
		#end
	}

	/** 读取 CNE 歌曲 meta.json（优先 meta-<diff>.json） */
	public static function readMeta(mod:String, songName:String, ?difficulty:String):Dynamic
	{
		#if sys
		var folder = findSongFolder(mod, songName);
		if (folder == null) return null;
		var base = CNECompat.modRoot(mod) + 'songs/' + folder + '/';
		if (difficulty != null && difficulty.length > 0)
		{
			var dPath = base + 'meta-$difficulty.json';
			if (CNECompat.fsExists(dPath))
			{
				var d = tryParse(CNECompat.fsRead(dPath));
				if (d != null) return d;
			}
		}
		var path = base + 'meta.json';
		if (CNECompat.fsExists(path)) return tryParse(CNECompat.fsRead(path));
		#end
		return null;
	}

	/** 读取 CNE meta 的 BPM（Freeplay BPMCache 用） */
	public static function getMetaBpm(mod:String, songName:String):Float
	{
		var meta = readMeta(mod, songName);
		if (meta != null)
		{
			var bpm = fNum(meta, 'bpm', 0);
			if (bpm > 0) return bpm;
		}
		return 0;
	}

	/** 该歌曲在 CNE mod 中实际存在的难度（小写文件名，来源于 meta.difficulties 或 charts 目录） */
	public static function collectDifficulties(mod:String, songName:String):Array<String>
	{
		var result:Array<String> = [];
		#if sys
		var meta = readMeta(mod, songName);
		if (meta != null && field(meta, 'difficulties') != null && Std.isOfType(field(meta, 'difficulties'), Array))
		{
			for (d in cast(field(meta, 'difficulties'), Array<Dynamic>))
				if (d != null && Std.string(d).length > 0 && !result.contains(Std.string(d).toLowerCase()))
					result.push(Std.string(d).toLowerCase());
		}
		if (result.length > 0) return result;

		var folder = findSongFolder(mod, songName);
		if (folder == null) return result;
		var chartsDir = CNECompat.modRoot(mod) + 'songs/' + folder + '/charts/';
		if (!CNECompat.fsIsDir(chartsDir)) return result;
		try
		{
			for (f in sys.FileSystem.readDirectory(chartsDir))
			{
				if (!f.toLowerCase().endsWith('.json')) continue;
				var name = f.substr(0, f.length - 5).toLowerCase();
				if (!result.contains(name)) result.push(name);
			}
		}
		catch (e:Dynamic) {}

		// 与 CNE Chart.loadChartMeta 相同的 easy/normal/hard 排序
		if (result.length == 3)
		{
			var ordered:Array<String> = [];
			for (d in result)
			{
				switch (d.toLowerCase())
				{
					case 'easy':
						ordered.insert(0, d);
					case 'normal':
						ordered.insert(1, d);
					case 'hard':
						ordered.insert(2, d);
				}
			}
			if (ordered.length == 3) result = ordered;
		}
		#end
		return result;
	}

	/** 把 CNE 难度名转换为 RSlice 显示形式（Easy/Normal/Hard/自定义首字母大写） */
	public static function difficultyDisplay(name:String):String
	{
		if (name == null || name.length == 0) return 'Normal';
		var lower = name.toLowerCase();
		switch (lower)
		{
			case 'easy': return 'Easy';
			case 'normal': return 'Normal';
			case 'hard': return 'Hard';
		}
		return name.charAt(0).toUpperCase() + name.substr(1);
	}

	/** 汇总一组歌曲具备的难度，输出 RSlice Difficulty.list 所需的逗号列表名 */
	public static function collectWeekDifficulties(mod:String, songNames:Array<String>):Array<String>
	{
		var all:Array<String> = [];
		for (s in songNames)
		{
			for (d in collectDifficulties(mod, s))
				if (!all.contains(d)) all.push(d);
		}
		if (all.length == 0) all = ['normal'];
		// 排序：easy < normal < hard < 其它（保持出现顺序）
		var ordered:Array<String> = [];
		for (k in ['easy', 'normal', 'hard'])
			if (all.contains(k)) ordered.push(k);
		for (d in all)
			if (!ordered.contains(d)) ordered.push(d);
		return [for (d in ordered) difficultyDisplay(d)];
	}

	/** 找到 songs/<song>/charts/<diff>.json 的实际路径 */
	public static function findChartPath(mod:String, songFolder:String, diff:String):String
	{
		#if sys
		if (songFolder == null || diff == null) return null;
		var chartsDir = CNECompat.modRoot(mod) + 'songs/$songFolder/charts/';
		if (!CNECompat.fsIsDir(chartsDir)) return null;
		var direct = chartsDir + diff + '.json';
		if (CNECompat.fsExists(direct)) return direct;
		var lower = (diff + '.json').toLowerCase();
		try
		{
			for (f in sys.FileSystem.readDirectory(chartsDir))
				if (f.toLowerCase() == lower) return chartsDir + f;
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	// ------------------------------------------------------------------
	// 加载入口
	// ------------------------------------------------------------------

	/**
	 * 若当前 mod 为 CNE 格式且存在对应谱面，则加载并转换；否则返回 null（调用方回退到 RSlice 原生逻辑）。
	 */
	public static function tryLoadSong(jsonInput:String, folder:String):SwagSong
	{
		lastChartPath = null;
		lastRawEvents = [];
		lastInstSuffix = '';
		lastVocalsSuffix = '';
		lastPlayerVocalsSuffix = '';
		lastOppVocalsSuffix = '';
		#if sys
		var mod = Mods.currentModDirectory;
		if (!CNECompat.isCNEMod(mod)) return null;
		if (folder == null) folder = jsonInput;

		var formattedSong = Paths.formatToSongPath(folder);
		var formattedInput = Paths.formatToSongPath(jsonInput);
		var diff = CNECompat.diffFromChartInput(formattedSong, formattedInput);

		var songFolder = findSongFolder(mod, folder);
		if (songFolder == null) songFolder = findSongFolder(mod, jsonInput);
		if (songFolder == null) return null;

		var chartPath = findChartPath(mod, songFolder, diff);
		if (chartPath == null) return null;

		var raw = CNECompat.fsRead(chartPath);
		if (raw == null) return null;
		var data:Dynamic = null;
		try data = Json.parse(raw)
		catch (e:Dynamic)
		{
			trace('[CNE] 谱面解析失败: $chartPath ($e)');
			return null;
		}
		if (data == null) return null;

		var meta = readMeta(mod, songFolder, diff);
		lastMeta = meta;
		lastInstSuffix = meta != null && field(meta, 'instSuffix') != null ? Std.string(field(meta, 'instSuffix')) : '';
		lastVocalsSuffix = meta != null && field(meta, 'vocalsSuffix') != null ? Std.string(field(meta, 'vocalsSuffix')) : '';

		var isCodename:Bool = false;
		if (Reflect.hasField(data, 'codenameChart'))
		{
			var cc:Dynamic = Reflect.field(data, 'codenameChart');
			isCodename = (cc == true || cc == 'true');
		}
		if (!isCodename && Reflect.hasField(data, 'strumLines') && Reflect.field(data, 'strumLines') != null
			&& (!Reflect.hasField(data, 'notes') || Reflect.field(data, 'notes') == null))
			isCodename = true;

		var swag:SwagSong = null;
		if (isCodename) swag = convertCodename(data, meta, mod, songFolder, raw, diff);
		else swag = convertGeneric(data, meta, mod, songFolder, raw, diff);

		if (swag == null) return null;
		swag.song = songFolder;
		lastChartPath = chartPath;
		return swag;
		#else
		return null;
		#end
	}

	// ------------------------------------------------------------------
	// CODENAME 谱面转换
	// ------------------------------------------------------------------

	static function makeSection(bpm:Float, beats:Float):SwagSection
	{
		return {
			sectionNotes: [],
			sectionBeats: beats,
			mustHitSection: false,
			bpm: bpm,
			changeBPM: false,
			altAnim: false
		};
	}

	/** 构建 CNE ChartData.meta 视图（脚本会访问 PlayState.SONG.meta.displayName 等） */
	public static function buildMetaView(meta:Dynamic, songFolder:String, bpm:Float, needsVoices:Bool, stage:String):Dynamic
	{
		var view:Dynamic = {};
		if (meta != null)
		{
			for (f in Reflect.fields(meta))
				Reflect.setField(view, f, Reflect.field(meta, f));
		}
		if (Reflect.field(view, 'name') == null) Reflect.setField(view, 'name', songFolder);
		if (Reflect.field(view, 'displayName') == null)
		{
			var dn:Dynamic = Reflect.field(view, 'name');
			Reflect.setField(view, 'displayName', dn != null ? Std.string(dn) : songFolder);
		}
		if (Reflect.field(view, 'bpm') == null) Reflect.setField(view, 'bpm', bpm);
		if (Reflect.field(view, 'needsVoices') == null) Reflect.setField(view, 'needsVoices', needsVoices);
		if (Reflect.field(view, 'beatsPerMeasure') == null) Reflect.setField(view, 'beatsPerMeasure', 4);
		if (Reflect.field(view, 'stepsPerBeat') == null) Reflect.setField(view, 'stepsPerBeat', 4);
		if (Reflect.field(view, 'icon') == null) Reflect.setField(view, 'icon', 'face');
		if (Reflect.field(view, 'instSuffix') == null) Reflect.setField(view, 'instSuffix', '');
		if (Reflect.field(view, 'vocalsSuffix') == null) Reflect.setField(view, 'vocalsSuffix', '');
		if (Reflect.field(view, 'variants') == null) Reflect.setField(view, 'variants', []);
		if (Reflect.field(view, 'difficulties') == null) Reflect.setField(view, 'difficulties', []);
		Reflect.setField(view, 'metas', new haxe.ds.StringMap());
		Reflect.setField(view, 'stage', stage);
		return view;
	}

	static function mapNoteType(rawName:Dynamic):String
	{
		if (rawName == null) return null;
		var name = Std.string(rawName).trim();
		if (name.length == 0) return null;
		switch (name)
		{
			case 'Alt Anim Note': return 'Alt Animation';
			case 'No Anim Note': return 'No Animation';
			default: return name;
		}
	}

	static function convertCodename(data:Dynamic, meta:Dynamic, mod:String, songFolder:String, rawChart:String, diff:String):SwagSong
	{
		var bpm:Float = fNum(meta, 'bpm', fNum(data, 'bpm', 100));
		if (bpm <= 0) bpm = 100;
		var beatsPerMeasure:Float = fNum(meta, 'beatsPerMeasure', 4);
		if (beatsPerMeasure <= 0) beatsPerMeasure = 4;
		var songSpeed:Float = fNum(data, 'scrollSpeed', 2.0);
		if (songSpeed <= 0) songSpeed = 1.0;
		var needsVoices:Bool = fBool(meta, 'needsVoices', true);
		var stage:String = '';
		var rawStage:Dynamic = field(data, 'stage', null);
		if (rawStage != null) stage = Std.string(rawStage);
		if (stage.length == 0) stage = 'stage';

		var noteTypesRaw:Array<Dynamic> = null;
		var ntField:Dynamic = field(data, 'noteTypes', null);
		if (ntField != null && Std.isOfType(ntField, Array)) noteTypesRaw = cast ntField;

		var strumLines:Array<Dynamic> = [];
		var slField:Dynamic = field(data, 'strumLines', null);
		if (slField != null && Std.isOfType(slField, Array)) strumLines = cast slField;

		var lineTypes:Array<Int> = [];
		var player1:String = 'bf';
		var player2:String = 'dad';
		var gfVersion:String = 'gf';
		for (line in strumLines)
		{
			var type:Int = 0;
			if (line != null) type = fInt(line, 'type', 0);
			lineTypes.push(type);
			if (line == null) continue;
			var chars:Dynamic = field(line, 'characters', null);
			var firstChar:String = null;
			if (chars != null && Std.isOfType(chars, Array) && chars.length > 0 && chars[0] != null)
				firstChar = Std.string(chars[0]);
			var vsField:Dynamic = field(line, 'vocalsSuffix', null);
			var vs = vsField != null ? Std.string(vsField) : '';
			if (type == 1 && lastPlayerVocalsSuffix.length == 0) lastPlayerVocalsSuffix = vs;
			if (type == 0 && lastOppVocalsSuffix.length == 0) lastOppVocalsSuffix = vs;
			if (type == 1)
			{
				if (firstChar != null && firstChar.length > 0) player1 = firstChar;
			}
			else if (type == 0)
			{
				if (firstChar != null && firstChar.length > 0) player2 = firstChar;
			}
			else if (type == 2)
			{
				if (firstChar != null && firstChar.length > 0) gfVersion = firstChar;
			}
		}

		// 事件收集（谱面内 events + songs/<song>/events.json）
		var rawEvents:Array<Dynamic> = [];
		var chartEvents:Dynamic = field(data, 'events', null);
		if (chartEvents != null && Std.isOfType(chartEvents, Array))
			for (e in cast(chartEvents, Array<Dynamic>)) if (e != null) rawEvents.push(e);
		var eventsJsonText = CNECompat.readModFile(mod, 'songs/$songFolder/events.json');
		if (eventsJsonText != null)
		{
			var ev = tryParse(eventsJsonText);
			if (ev != null)
			{
				var evList:Dynamic = field(ev, 'events', null);
				if (evList != null && Std.isOfType(evList, Array))
					for (e in cast(evList, Array<Dynamic>)) if (e != null) rawEvents.push(e);
			}
		}
		rawEvents.sort(function(a, b)
		{
			var ta = fNum(a, 'time', 0);
			var tb = fNum(b, 'time', 0);
			return ta < tb ? -1 : (ta > tb ? 1 : 0);
		});
		lastRawEvents = rawEvents;

		// 收集特殊事件（BPM/拍号/相机目标/Alt动画）
		var changes:Array<{time:Float, bpm:Null<Float>, beats:Null<Float>}> = [];
		var camEvents:Array<{time:Float, mustHit:Bool}> = [];
		var altEvents:Array<{time:Float, on:Bool}> = [];
		for (e in rawEvents)
		{
			var name:Dynamic = field(e, 'name', null);
			if (name == null) continue;
			var n = Std.string(name);
			var time = fNum(e, 'time', 0);
			var params:Dynamic = field(e, 'params', null);
			var arr:Array<Dynamic> = (params != null && Std.isOfType(params, Array)) ? cast params : [];
			switch (n)
			{
				case 'BPM Change':
					var nb = pNum(arr, 0, -1);
					if (nb > 0) changes.push({time: time, bpm: nb, beats: null});
				case 'Time Signature Change':
					var nbp = pNum(arr, 0, -1);
					if (nbp > 0) changes.push({time: time, bpm: null, beats: nbp});
				case 'Camera Movement':
					var idx = pInt(arr, 0, 0);
					var t = (idx >= 0 && idx < lineTypes.length) ? lineTypes[idx] : (idx == 1 ? 1 : 0);
					camEvents.push({time: time, mustHit: t == 1});
				case 'Alt Animation Toggle':
					var on = pBool(arr, 0, false);
					var lineIdx = pInt(arr, 2, 0);
					var t = (lineIdx >= 0 && lineIdx < lineTypes.length) ? lineTypes[lineIdx] : (lineIdx == 1 ? 1 : 0);
					if (t != 1) altEvents.push({time: time, on: on}); // 仅对手侧小节参与 Psych section.altAnim
			}
		}
		changes.sort(function(a, b) return a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

		// 计算总时长（音符 + 事件）
		var totalTime:Float = 0;
		for (line in strumLines)
		{
			if (line == null) continue;
			var notes:Dynamic = field(line, 'notes', null);
			if (notes == null || !Std.isOfType(notes, Array)) continue;
			for (n in cast(notes, Array<Dynamic>))
			{
				if (n == null) continue;
				var endT = fNum(n, 'time', 0) + fNum(n, 'sLen', 0);
				if (endT > totalTime) totalTime = endT;
			}
		}
		for (e in rawEvents)
		{
			var t = fNum(e, 'time', 0);
			if (t > totalTime) totalTime = t;
		}
		if (totalTime <= 0) totalTime = beatsPerMeasure * (60000.0 / bpm);

		// 按 BPM / 拍号变化切分小节
		var sections:Array<SwagSection> = [];
		var secStarts:Array<Float> = [];
		var curBpm = bpm;
		var curBeats = beatsPerMeasure;
		var curTime = 0.0;
		var changeIdx = 0;

		while (changeIdx < changes.length && changes[changeIdx].time <= 0.0001)
		{
			if (changes[changeIdx].bpm != null) curBpm = changes[changeIdx].bpm;
			if (changes[changeIdx].beats != null) curBeats = changes[changeIdx].beats;
			changeIdx++;
		}

		var curSection = makeSection(curBpm, curBeats);
		sections.push(curSection);
		secStarts.push(0);
		var guard = 0;
		while (guard++ < 100000)
		{
			var secDur = curBeats * (60000.0 / curBpm);
			if (secDur <= 0) secDur = 2000;
			var secEnd = curTime + secDur;

			// 小节内出现 BPM/拍号变化：在该时刻切分小节
			if (changeIdx < changes.length)
			{
				var ch = changes[changeIdx];
				if (ch.time > curTime + 0.5 && ch.time < secEnd - 1.0)
				{
					var partialBeats = (ch.time - curTime) * curBpm / 60000.0;
					if (partialBeats > 0) curSection.sectionBeats = partialBeats;
					curTime = ch.time;
					while (changeIdx < changes.length && changes[changeIdx].time <= curTime + 0.001)
					{
						if (changes[changeIdx].bpm != null) curBpm = changes[changeIdx].bpm;
						if (changes[changeIdx].beats != null) curBeats = changes[changeIdx].beats;
						changeIdx++;
					}
					if (curTime >= totalTime) break;
					curSection = makeSection(curBpm, curBeats);
					sections.push(curSection);
					secStarts.push(curTime);
					continue;
				}
			}

			if (secEnd >= totalTime) break;
			curTime = secEnd;
			while (changeIdx < changes.length && changes[changeIdx].time <= curTime + 1.0)
			{
				if (changes[changeIdx].bpm != null) curBpm = changes[changeIdx].bpm;
				if (changes[changeIdx].beats != null) curBeats = changes[changeIdx].beats;
				changeIdx++;
			}
			curSection = makeSection(curBpm, curBeats);
			sections.push(curSection);
			secStarts.push(curTime);
		}

		// changeBPM 标记
		for (i in 0...sections.length)
		{
			var sec = sections[i];
			var prevBpm = i == 0 ? bpm : (sections[i - 1].bpm != null ? sections[i - 1].bpm : bpm);
			sec.changeBPM = sec.bpm != null && Math.abs(sec.bpm - prevBpm) > 0.0001;
		}

		// 相机目标 → mustHitSection；Alt 动画 → section.altAnim
		for (i in 0...sections.length)
		{
			var sec = sections[i];
			var t = secStarts[i];
			var mustHit = false;
			for (ce in camEvents)
				if (ce.time <= t + 0.5) mustHit = ce.mustHit;
			sec.mustHitSection = mustHit;

			var alt = false;
			for (ae in altEvents)
				if (ae.time <= t + 0.5) alt = ae.on;
			sec.altAnim = alt;
		}

		// 查找音符所在小节（二分：最后一个 start <= time）
		var findSection = function(time:Float):Int
		{
			var lo = 0, hi = secStarts.length - 1;
			if (time < secStarts[0]) return 0;
			while (lo < hi)
			{
				var mid = (lo + hi + 1) >> 1;
				if (secStarts[mid] <= time) lo = mid; else hi = mid - 1;
			}
			return lo;
		};

		// 放置音符
		for (line in strumLines)
		{
			if (line == null) continue;
			var type = fInt(line, 'type', 0);
			var notes:Dynamic = field(line, 'notes', null);
			if (notes == null || !Std.isOfType(notes, Array)) continue;
			for (n in cast(notes, Array<Dynamic>))
			{
				if (n == null) continue;
				var time = fNum(n, 'time', 0);
				var id = fInt(n, 'id', 0) % 4;
				if (id < 0) id += 4;
				var sLen = fNum(n, 'sLen', 0);
				if (sLen < 0) sLen = 0;
				var psychId = type == 1 ? id : id + 4;
				var noteTypeName:String = null;
				var tIdx = fInt(n, 'type', 0);
				if (tIdx > 0 && noteTypesRaw != null && tIdx - 1 < noteTypesRaw.length)
					noteTypeName = mapNoteType(noteTypesRaw[tIdx - 1]);

				var secIdx = findSection(time);
				var sec = sections[secIdx];
				if (noteTypeName != null && noteTypeName.length > 0)
					sec.sectionNotes.push([time, psychId, sLen, noteTypeName]);
				else
					sec.sectionNotes.push([time, psychId, sLen]);
			}
		}

		// 事件转换 → Psych 事件
		var stageZoom = getStageZoom(mod, stage);
		var psychEvents:Array<Dynamic> = convertEvents(rawEvents, lineTypes, songSpeed, stageZoom, bpm, sections);

		var swag:SwagSong = {
			song: songFolder,
			notes: sections,
			events: psychEvents,
			bpm: bpm,
			needsVoices: needsVoices,
			speed: songSpeed,
			offset: 0,
			player1: player1,
			player2: player2,
			gfVersion: gfVersion,
			stage: stage,
			format: 'psych_v1'
		};
		// 供 CNE 脚本层使用的原始数据
		Reflect.setField(swag, 'cneChart', true);
		Reflect.setField(swag, 'cneRawEvents', rawEvents);
		Reflect.setField(swag, 'cneMeta', meta);
		Reflect.setField(swag, 'cneSongFolder', songFolder);
		Reflect.setField(swag, 'cneStage', stage);
		Reflect.setField(swag, 'cneRawChart', data);
		Reflect.setField(swag, 'meta', buildMetaView(meta, songFolder, bpm, needsVoices, stage));
		return swag;
	}

	/** 读取 CNE 舞台 XML 中的 zoom 值（用于 Camera Zoom 事件换算） */
	public static function getStageZoom(mod:String, stage:String):Float
	{
		#if sys
		if (stage == null || stage.length == 0) return 1.0;
		var path = CNECompat.modRoot(mod) + 'data/stages/' + stage + '.xml';
		if (!CNECompat.fsExists(path)) return 1.0;
		var text = CNECompat.fsRead(path);
		if (text == null) return 1.0;
		try
		{
			var xml = Xml.parse(text);
			var first = xml.firstElement();
			if (first != null && first.exists('zoom'))
			{
				var z:Null<Float> = Std.parseFloat(first.get('zoom'));
				if (z != null && !Math.isNaN(z) && z > 0) return z;
			}
		}
		catch (e:Dynamic) {}
		#end
		return 1.0;
	}

	// ------------------------------------------------------------------
	// 事件转换
	// ------------------------------------------------------------------

	static function lineTypeAt(lineTypes:Array<Int>, idx:Int):Int
	{
		if (lineTypes != null && idx >= 0 && idx < lineTypes.length) return lineTypes[idx];
		return idx == 1 ? 1 : 0;
	}

	static inline function lineTypeToChar(t:Int):String
		return t == 1 ? 'bf' : (t == 2 ? 'gf' : 'dad');

	/**
	 * CNE ChartEvent -> Psych 事件 [time, [[name, value1, value2]]]
	 * 返回可直接放进 SwagSong.events 的数组
	 */
	public static function convertEvents(rawEvents:Array<Dynamic>, lineTypes:Array<Int>, songSpeed:Float, stageZoom:Float, bpm:Float,
		?sections:Array<SwagSection>):Array<Dynamic>
	{
		var out:Array<Dynamic> = [];
		if (rawEvents == null) return out;

		// 建立时间 -> 小节 BPM（tweened Scroll Speed Change 换算用）
		var bpmAt = function(time:Float):Float
		{
			var cur = bpm;
			if (sections != null)
			{
				// 粗粒度：用总起点推算；不精确也无妨，仅用于 duration
			}
			return cur > 0 ? cur : 100;
		};

		for (e in rawEvents)
		{
			if (e == null) continue;
			var nameField:Dynamic = field(e, 'name', null);
			if (nameField == null) continue;
			var name = Std.string(nameField);
			var time = fNum(e, 'time', 0);
			var params:Dynamic = field(e, 'params', null);
			var p:Array<Dynamic> = (params != null && Std.isOfType(params, Array)) ? cast params : [];

			var mapped:Array<Array<String>> = [];
			switch (name)
			{
				case 'Add Camera Zoom':
					var zoom = pNum(p, 0, 0);
					var target = p.length > 1 && p[1] != null ? Std.string(p[1]) : 'camGame';
					if (target == 'camHUD')
						mapped.push(['Add Camera Zoom', '0', Std.string(zoom)]);
					else
						mapped.push(['Add Camera Zoom', Std.string(zoom), '0']);

				case 'Camera Position':
					var isOffset = pBool(p, 6, false);
					if (!isOffset)
					{
						var x = pNum(p, 0, 0);
						var y = pNum(p, 1, 0);
						mapped.push(['Camera Follow Pos', Std.string(x), Std.string(y)]);
					}

				case 'Scroll Speed Change':
					var tweened = pBool(p, 0, false);
					var speed = pNum(p, 1, songSpeed);
					var steps = pNum(p, 2, 0);
					var isMult = pBool(p, 5, false);
					var mult = isMult ? speed : (songSpeed != 0 ? speed / songSpeed : speed);
					var curBpm = bpmAt(time);
					var dur = tweened ? ((steps * (60000.0 / curBpm) / 4.0) / 1000.0) : 0.0;
					mapped.push(['Change Scroll Speed', Std.string(mult), Std.string(dur)]);

				case 'Alt Animation Toggle':
					var altIdle = pBool(p, 1, false);
					var lineIdx = pInt(p, 2, 0);
					var t = lineTypeAt(lineTypes, lineIdx);
					mapped.push(['Alt Idle Animation', lineTypeToChar(t), altIdle ? '-alt' : '']);

				case 'Play Animation':
					var lineIdx = pInt(p, 0, 0);
					var anim = p.length > 1 && p[1] != null ? Std.string(p[1]) : '';
					if (anim.length > 0)
					{
						var t = lineTypeAt(lineTypes, lineIdx);
						mapped.push(['Play Animation', anim, lineTypeToChar(t)]);
					}

				case 'Camera Zoom':
					var zoom = pNum(p, 1, 1);
					var target = p.length > 2 && p[2] != null ? Std.string(p[2]) : 'camGame';
					var mode = p.length > 6 && p[6] != null ? Std.string(p[6]) : 'direct';
					var relative = pBool(p, 7, false);
					if (!relative)
					{
						var finalZoom = zoom * (mode == 'direct' ? 1.0 : stageZoom);
						if (target == 'camHUD')
							mapped.push(['Set Property', 'camHUD.zoom', Std.string(finalZoom)]);
						else
							mapped.push(['Set Property', 'defaultCamZoom', Std.string(finalZoom)]);
					}

				case 'Camera Modulo Change':
					var interval = pNum(p, 0, 0);
					var strength = pNum(p, 1, 1);
					if (interval > 0)
						mapped.push(['Set Property', 'camZoomingFrequency', Std.string(Std.int(interval))]);
					if (strength != 0)
						mapped.push(['Set Property', 'camZoomingMult', Std.string(strength)]);

				// 已在 section 里消费 / Psych 无等价事件
				case 'BPM Change', 'Time Signature Change', 'Camera Movement', 'HScript Call', 'Camera Bop', 'Camera Flash', 'Unknown',
					'Continuous BPM Change':
					// 仅做占位；自定义 CNE 事件留给 CNE 脚本层
			}

			for (m in mapped)
				out.push([time, [m]]);
		}
		return out;
	}

	// ------------------------------------------------------------------
	// LEGACY / PSYCH_NEW 谱面转换
	// ------------------------------------------------------------------

	static function convertGeneric(data:Dynamic, meta:Dynamic, mod:String, songFolder:String, rawChart:String, diff:String):SwagSong
	{
		// 预处理：legacy 谱面的 noteTypes 索引 -> 字符串类型名
		var inner:Dynamic = data;
		if (Reflect.hasField(data, 'song'))
		{
			var sub:Dynamic = Reflect.field(data, 'song');
			if (sub != null && Type.typeof(sub) == TObject) inner = sub;
		}
		if (Reflect.hasField(inner, 'noteTypes') && Reflect.field(inner, 'noteTypes') != null && Std.isOfType(Reflect.field(inner, 'noteTypes'), Array))
		{
			var nts:Array<Dynamic> = cast Reflect.field(inner, 'noteTypes');
			var secs:Dynamic = Reflect.field(inner, 'notes');
			if (secs != null && Std.isOfType(secs, Array))
			{
				for (sec in cast(secs, Array<Dynamic>))
				{
					if (sec == null) continue;
					var snotes:Dynamic = Reflect.field(sec, 'sectionNotes');
					if (snotes == null || !Std.isOfType(snotes, Array)) continue;
					for (note in cast(snotes, Array<Dynamic>))
					{
						if (note == null || !Std.isOfType(note, Array) || note.length < 4) continue;
						if (note[3] != null && !Std.isOfType(note[3], String))
						{
							var idx:Int = Std.parseInt(Std.string(note[3]));
							if (!Math.isNaN(idx) && idx > 0 && idx - 1 < nts.length)
							{
								var mapped = mapNoteType(nts[idx - 1]);
								note[3] = mapped != null ? mapped : null;
							}
						}
					}
				}
			}
		}

		var preppedRaw = Json.stringify(data);
		var swag:SwagSong = null;
		try swag = Song.parseJSON(preppedRaw, songFolder)
		catch (e:Dynamic)
		{
			trace('[CNE] 通用谱面转换失败: $e');
			return null;
		}
		if (swag == null) return null;
		if (swag.notes == null) swag.notes = [];

		// meta 缺省合并（Json 反序列化出的字段可能为 null，用 Reflect 判定）
		if (Reflect.field(swag, 'bpm') == null || swag.bpm <= 0) swag.bpm = fNum(meta, 'bpm', 100);
		if (Reflect.field(swag, 'bpm') == null || swag.bpm <= 0) swag.bpm = 100;
		if (Reflect.field(swag, 'speed') == null || swag.speed <= 0) swag.speed = 2.0;
		if (Reflect.field(swag, 'offset') == null) swag.offset = 0;
		if (Reflect.field(swag, 'needsVoices') == null) swag.needsVoices = meta != null ? fBool(meta, 'needsVoices', true) : true;
		if (Reflect.field(swag, 'stage') == null || swag.stage.length == 0) swag.stage = 'stage';
		if (Reflect.field(swag, 'player1') == null || swag.player1.length == 0) swag.player1 = 'bf';
		if (Reflect.field(swag, 'player2') == null || swag.player2.length == 0) swag.player2 = 'dad';
		if (Reflect.field(swag, 'gfVersion') == null || swag.gfVersion.length == 0) swag.gfVersion = 'gf';
		if (Reflect.field(swag, 'format') == null) swag.format = 'psych_v1';
		if (Reflect.field(swag, 'events') == null) swag.events = [];

		// CNE 独立 events.json 转换（PSYCH_NEW/LEGACY 谱面内的 events 若已是 Psych 格式则原样保留）
		var rawEvents:Array<Dynamic> = [];
		var eventsJsonText = CNECompat.readModFile(mod, 'songs/$songFolder/events.json');
		if (eventsJsonText != null)
		{
			var ev = tryParse(eventsJsonText);
			if (ev != null)
			{
				var evList:Dynamic = field(ev, 'events', null);
				if (evList != null && Std.isOfType(evList, Array))
					for (e in cast(evList, Array<Dynamic>)) if (e != null) rawEvents.push(e);
			}
		}
		rawEvents.sort(function(a, b)
		{
			var ta = fNum(a, 'time', 0);
			var tb = fNum(b, 'time', 0);
			return ta < tb ? -1 : (ta > tb ? 1 : 0);
		});
		lastRawEvents = rawEvents;

		var lineTypes:Array<Int> = [0, 1, 2];
		var stageZoom = getStageZoom(mod, swag.stage);
		var converted = convertEvents(rawEvents, lineTypes, swag.speed, stageZoom, swag.bpm, swag.notes);
		for (e in converted) swag.events.push(e);

		Reflect.setField(swag, 'cneChart', true);
		Reflect.setField(swag, 'cneRawEvents', rawEvents);
		Reflect.setField(swag, 'cneMeta', meta);
		Reflect.setField(swag, 'cneSongFolder', songFolder);
		Reflect.setField(swag, 'cneRawChart', data);
		Reflect.setField(swag, 'meta', buildMetaView(meta, songFolder, swag.bpm, swag.needsVoices, swag.stage));
		return swag;
	}
}
