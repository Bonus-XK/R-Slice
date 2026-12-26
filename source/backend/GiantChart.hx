package backend;

import haxe.io.Bytes;
import sys.io.File;
import sys.io.FileInput;
import backend.Song.SwagSong;
import backend.Song.SwagSection;
import objects.Note;

/**
 * [RSlice] 超大谱面流式加载器
 *
 * 某些恶搞/挂机谱面 JSON 体积可达 GB 级(例如 enslaved-coin normal: 2.12GB / 1.13 亿条 note 记录),
 * 直接 `Json.parse` 会构建上亿个 Dynamic 数组, 瞬间消耗几十 GB 内存并卡死。
 * 这里按字节流解析:
 *  - 除 `song.notes` 之外的元数据体积极小, 走常规递归解析;
 *  - `song.notes` 逐 section 流式扫描, 内部用可复用的 scratch 缓冲;
 *  - 解析过程中就按 PlayState.generateSong 的幽灵音符去重规则
 *    (同 Math.round(time*1000) + 轨道 + 侧 + 类型, 每个 section 第 0 条豁免)
 *    就地丢弃 99.9% 的重复记录, 只把真实音符写进 sectionNotes。
 * 结果与 `Json.parse` + `Song.convert()` + generateSong 最终得到的音符集合等价。
 */
class GiantChart
{
	/** 超过该大小的 JSON 谱面走流式加载(普通谱面保持原路径, 行为零变化)。 */
	public static inline var SIZE_THRESHOLD:Int = 64 * 1024 * 1024;

	public static function shouldUse(filePath:String):Bool
	{
		#if sys
		try
		{
			if (sys.FileSystem.exists(filePath))
				return sys.FileSystem.stat(filePath).size > SIZE_THRESHOLD;
		}
		catch (e:Dynamic) {}
		#end
		return false;
	}

	public static function load(filePath:String, ?nameForError:String = null):SwagSong
	{
		var startTime = Sys.cpuTime();
		var r:ChartReader = null;
		try
		{
			r = new ChartReader(filePath);
			r.skipWs();
			if (r.peek() != 123) // '{'
			{
				trace('[GiantChart] invalid root for $nameForError');
				r.close();
				return null;
			}
			r.adv();

			ghostBuckets = new Map<Int, Array<Int>>();
			typeNames = [];
			typeIds = new Map<String, Int>();
			scratchCount = 0;
			totalSections = 0;
			keptNotes = 0;
			skippedNotes = 0;

			var song:Dynamic = null;
			r.skipWs();
			if (r.peek() == 125)
				r.adv();
			else
			{
				while (true)
				{
					r.skipWs();
					var b = r.peek();
					if (b == 44) { r.adv(); continue; }
					if (b == 125) { r.adv(); break; }
					if (b == -1) break;
					var key:String = readString(r);
					r.skipWs();
					if (r.peek() == 58) r.adv();
					if (key == "song")
						song = parseSongObject(r);
					else
						parseValue(r, 1);
				}
			}
			r.close();
			if (song == null)
			{
				trace('[GiantChart] missing song object for $nameForError');
				return null;
			}
			// 与 Song.parseJSON 的转换标记保持一致(本加载器已完成 convert 等价转换)
			if (Reflect.field(song, 'format') == null || Reflect.field(song, 'format') == 'unknown')
				Reflect.setField(song, 'format', 'psych_v1_convert');
			else
				Reflect.setField(song, 'format', Reflect.field(song, 'format'));
			ghostBuckets = null;
			// [RSlice] 统计信息传给侧边栏: 原始记录数 = 保留 + 去重丢弃
			Reflect.setField(song, 'noteStatsRaw', keptNotes + skippedNotes);
			trace('[GiantChart] streamed $nameForError: sections=${totalSections} keptNotes=${keptNotes} skipped=${skippedNotes} in ' + (Math.round((Sys.cpuTime() - startTime) * 100) / 100) + 's');
			return cast song;
		}
		catch (e:Dynamic)
		{
			trace('[GiantChart] parse failed for $nameForError: ' + e);
			if (r != null) r.close();
			ghostBuckets = null;
			return null;
		}
	}

	// ---------------- 解析状态 ----------------
	static var ghostBuckets:Map<Int, Array<Int>> = null;
	static var typeNames:Array<String> = [];
	static var typeIds:Map<String, Int> = new Map<String, Int>();
	/** sectionNotes 暂存缓冲: 每条 4 个槽位 [time, laneRaw, hold, typeId]。 */
	static var scratch:Array<Float> = new Array<Float>();
	static var scratchCount:Int = 0;
	static var totalSections:Int = 0;
	static var keptNotes:Int = 0;
	static var skippedNotes:Int = 0;

	static inline function ensureScratch(slots:Int):Void
	{
		if (slots > scratch.length)
		{
			var newLen:Int = scratch.length;
			if (newLen < 4096) newLen = 4096;
			while (newLen < slots) newLen <<= 1;
			scratch.resize(newLen);
		}
	}

	static function internType(name:String):Int
	{
		if (name == null) return -1;
		var id:Null<Int> = typeIds.get(name);
		if (id != null) return id;
		var nid:Int = typeNames.length;
		typeNames.push(name);
		typeIds.set(name, nid);
		return nid;
	}

	static function parseSongObject(r:ChartReader):Dynamic
	{
		r.skipWs();
		if (r.peek() != 123) return null;
		r.adv();
		var song:Dynamic = {};
		var gotNotes:Bool = false;
		r.skipWs();
		if (r.peek() == 125)
		{
			r.adv();
			Reflect.setField(song, 'notes', []);
			return song;
		}
		while (true)
		{
			r.skipWs();
			var b = r.peek();
			if (b == 44) { r.adv(); continue; }
			if (b == 125) { r.adv(); break; }
			if (b == -1) break;
			var key:String = readString(r);
			r.skipWs();
			if (r.peek() == 58) r.adv();
			if (key == "notes")
			{
				var sections:Array<SwagSection> = parseNotesArray(r);
				Reflect.setField(song, 'notes', sections);
				gotNotes = true;
			}
			else
			{
				var v:Dynamic = parseValue(r, 2);
				Reflect.setField(song, key, v);
			}
		}
		if (!gotNotes) Reflect.setField(song, 'notes', []);
		return song;
	}

	static function parseNotesArray(r:ChartReader):Array<SwagSection>
	{
		var sections:Array<SwagSection> = [];
		r.skipWs();
		if (r.peek() != 91) return sections;
		r.adv();
		r.skipWs();
		if (r.peek() == 93)
		{
			r.adv();
			return sections;
		}
		while (true)
		{
			r.skipWs();
			var b = r.peek();
			if (b == 44) { r.adv(); continue; }
			if (b == 93) { r.adv(); break; }
			if (b == -1) break;
			if (b != 123) { r.adv(); continue; }
			parseSection(r, sections);
		}
		return sections;
	}

	static function parseSection(r:ChartReader, sections:Array<SwagSection>):Void
	{
		r.adv(); // '{'
		scratchCount = 0;
		var sec:Dynamic = {};
		var mustHit:Bool = false;
		var hasBeats:Bool = false;
		r.skipWs();
		if (r.peek() == 125)
		{
			r.adv();
			totalSections++;
			Reflect.setField(sec, 'sectionNotes', []);
			Reflect.setField(sec, 'mustHitSection', mustHit);
			Reflect.setField(sec, 'sectionBeats', 4.0);
			sections.push(cast sec);
			return;
		}
		while (true)
		{
			r.skipWs();
			var b = r.peek();
			if (b == 44) { r.adv(); continue; }
			if (b == 125) { r.adv(); break; }
			if (b == -1) break;
			var key:String = readString(r);
			r.skipWs();
			if (r.peek() == 58) r.adv();
			r.skipWs();
			if (key == "sectionNotes")
			{
				parseSectionNotes(r);
			}
			else if (key == "mustHitSection")
			{
				mustHit = (r.peek() == 116); // 't'
				skipToken(r);
				Reflect.setField(sec, key, mustHit);
			}
			else if (key == "sectionBeats")
			{
				var bv:Float = readNum(r);
				if (Math.isNaN(bv)) bv = 4.0;
				hasBeats = true;
				Reflect.setField(sec, key, bv);
			}
			else
			{
				var v:Dynamic = parseValue(r, 3);
				Reflect.setField(sec, key, v);
			}
		}
		if (!hasBeats) Reflect.setField(sec, 'sectionBeats', 4.0);
		Reflect.setField(sec, 'mustHitSection', mustHit);
		processSectionNotes(sec, mustHit);
		totalSections++;
		sections.push(cast sec);
	}

	static inline function addScratch(t:Float, lane:Float, hold:Float, typeId:Int):Void
	{
		var idx:Int = scratchCount * 4;
		ensureScratch(idx + 4);
		scratch[idx] = t;
		scratch[idx + 1] = lane;
		scratch[idx + 2] = hold;
		scratch[idx + 3] = typeId;
		scratchCount++;
	}

	static function parseSectionNotes(r:ChartReader):Void
	{
		r.skipWs();
		if (r.peek() != 91)
		{
			skipToken(r);
			return;
		}
		r.adv();
		r.skipWs();
		if (r.peek() == 93)
		{
			r.adv();
			return;
		}
		while (true)
		{
			r.skipWs();
			var c:Int = r.peek();
			if (c == 44) { r.adv(); continue; }
			if (c == 93) { r.adv(); break; }
			if (c == -1) break;
			if (c != 91) { r.adv(); continue; }
			r.adv(); // '['
			var t:Float = readNum(r);
			r.skipWs();
			if (r.peek() == 44) r.adv();
			var lane:Float = readNum(r);
			r.skipWs();
			var hold:Float = 0.0;
			if (r.peek() == 44)
			{
				r.adv();
				hold = readNum(r);
			}
			r.skipWs();
			var typeId:Int = -1;
			if (r.peek() == 44)
			{
				r.adv();
				r.skipWs();
				var tb:Int = r.peek();
				if (tb == 34) // 字符串类型
				{
					typeId = internType(readString(r));
				}
				else if (tb == 110) // null
				{
					skipN(r, 4);
				}
				else if (tb == 91 || tb == 123)
				{
					parseValue(r, 4);
				}
				else
				{
					var tv:Float = readNum(r);
					var idx:Int = Std.int(tv);
					if (idx >= 0 && idx < Note.defaultNoteTypes.length)
						typeId = internType(Note.defaultNoteTypes[idx]);
				}
				// 跳过额外字段直到条目结束
				while (true)
				{
					r.skipWs();
					var e:Int = r.peek();
					if (e == 93 || e == -1) break;
					r.adv();
				}
			}
			r.skipWs();
			if (r.peek() == 93) r.adv(); // ']'
			addScratch(t, lane, hold, typeId);
		}
	}

	static function processSectionNotes(sec:Dynamic, mustHit:Bool):Void
	{
		var kept:Array<Dynamic> = [];
		var buckets:Map<Int, Array<Int>> = ghostBuckets;
		if (buckets != null && scratchCount > 0)
		{
			var cnt:Int = scratchCount;
			for (j in 0...cnt)
			{
				var idx:Int = j * 4;
				var t:Float = scratch[idx];
				var laneRaw:Int = Std.int(scratch[idx + 1]);
				var hold:Float = scratch[idx + 2];
				var typeId:Int = Std.int(scratch[idx + 3]);
				// Song.convert(): 先按原始 lane 判断玩家/对手侧, 再重排成 0..3(玩家) / 4..7(对手)
				var col:Int = laneRaw % 4;
				if (col < 0) col += 4;
				var gottaHit:Bool = (laneRaw < 4) ? mustHit : !mustHit;
				var laneConv:Int = col + (gottaHit ? 0 : 4);
				var code:Int = col | (gottaHit ? 4 : 0) | ((typeId + 1) << 3);
				var key:Int = Math.round(t * 1000.0);
				if (j != 0)
				{
					var bucket:Array<Int> = buckets.get(key);
					if (bucket != null)
					{
						var isGhost:Bool = false;
						for (c in bucket)
						{
							if (c == code)
							{
								isGhost = true;
								break;
							}
						}
						if (isGhost)
						{
							skippedNotes++;
							continue;
						}
					}
				}
				var entry:Array<Dynamic> = typeId < 0 ? [t, laneConv, hold] : [t, laneConv, hold, typeNames[typeId]];
				kept.push(entry);
				keptNotes++;
				var b2:Array<Int> = buckets.get(key);
				if (b2 == null)
				{
					b2 = [];
					buckets.set(key, b2);
				}
				b2.push(code);
			}
		}
		Reflect.setField(sec, 'sectionNotes', kept);
	}

	// ---------------- 通用值解析(元数据体积小, 递归解析即可) ----------------
	static function parseValue(r:ChartReader, depth:Int):Dynamic
	{
		r.skipWs();
		var b:Int = r.peek();
		if (b == 34)
			return readString(r);
		if (b == 123)
		{
			r.adv();
			var obj:Dynamic = {};
			r.skipWs();
			if (r.peek() == 125)
			{
				r.adv();
				return obj;
			}
			while (true)
			{
				r.skipWs();
				var c = r.peek();
				if (c == 44) { r.adv(); continue; }
				if (c == 125) { r.adv(); break; }
				if (c == -1) break;
				var k:String = readString(r);
				r.skipWs();
				if (r.peek() == 58) r.adv();
				var v:Dynamic = parseValue(r, depth + 1);
				Reflect.setField(obj, k, v);
			}
			return obj;
		}
		if (b == 91)
		{
			r.adv();
			var arr:Array<Dynamic> = [];
			r.skipWs();
			if (r.peek() == 93)
			{
				r.adv();
				return arr;
			}
			while (true)
			{
				r.skipWs();
				var c2 = r.peek();
				if (c2 == 44) { r.adv(); continue; }
				if (c2 == 93) { r.adv(); break; }
				if (c2 == -1) break;
				arr.push(parseValue(r, depth + 1));
			}
			return arr;
		}
		if (b == 116) { skipN(r, 4); return true; }
		if (b == 102) { skipN(r, 5); return false; }
		if (b == 110) { skipN(r, 4); return null; }
		return readNumberAny(r);
	}

	static inline function skipN(r:ChartReader, n:Int):Void
	{
		for (i in 0...n) r.next();
	}

	static function skipToken(r:ChartReader):Void
	{
		r.skipWs();
		var c:Int = r.peek();
		if (c == 34) { readString(r); return; }
		while (true)
		{
			var b:Int = r.peek();
			if (b == -1 || b == 44 || b == 125 || b == 93 || b == 32 || b == 10 || b == 13 || b == 9) break;
			r.adv();
		}
	}

	/** 元数据数字: 无小数点/指数时返回 Int, 否则返回 Float(与 Json.parse 行为一致)。 */
	static function readNumberAny(r:ChartReader):Dynamic
	{
		r.skipWs();
		var b:Int = r.peek();
		var neg:Bool = false;
		if (b == 45) { r.adv(); neg = true; b = r.peek(); }
		var v:Float = 0.0;
		var isFloat:Bool = false;
		while (b >= 48 && b <= 57)
		{
			v = v * 10.0 + (b - 48);
			r.adv();
			b = r.peek();
		}
		if (b == 46)
		{
			isFloat = true;
			r.adv();
			b = r.peek();
			var frac:Int = 0;
			var digits:Int = 0;
			while (b >= 48 && b <= 57)
			{
				frac = frac * 10 + (b - 48);
				digits++;
				r.adv();
				b = r.peek();
			}
			if (digits > 0)
			{
				if (digits <= 9) v += frac / POW10[digits];
				else v += frac * Math.pow(10, -digits);
			}
		}
		if (b == 101 || b == 69)
		{
			isFloat = true;
			r.adv();
			b = r.peek();
			var eneg:Bool = false;
			if (b == 43 || b == 45)
			{
				if (b == 45) eneg = true;
				r.adv();
				b = r.peek();
			}
			var exp:Int = 0;
			while (b >= 48 && b <= 57)
			{
				exp = exp * 10 + (b - 48);
				r.adv();
				b = r.peek();
			}
			v *= Math.pow(10, eneg ? -exp : exp);
		}
		if (neg) v = -v;
		if (!isFloat)
		{
			var iv:Int = Std.int(v);
			return neg ? -iv : iv;
		}
		return v;
	}

	static var POW10:Array<Float> = [1.0, 10.0, 100.0, 1000.0, 10000.0, 100000.0, 1000000.0, 10000000.0, 100000000.0, 1000000000.0];

	static inline function readNum(r:ChartReader):Float
	{
		r.skipWs();
		var b:Int = r.peek();
		var neg:Bool = false;
		if (b == 45) { r.adv(); neg = true; b = r.peek(); }
		var v:Float = 0.0;
		while (b >= 48 && b <= 57)
		{
			v = v * 10.0 + (b - 48);
			r.adv();
			b = r.peek();
		}
		if (b == 46)
		{
			r.adv();
			b = r.peek();
			var frac:Int = 0;
			var digits:Int = 0;
			while (b >= 48 && b <= 57)
			{
				frac = frac * 10 + (b - 48);
				digits++;
				r.adv();
				b = r.peek();
			}
			if (digits > 0)
			{
				if (digits <= 9) v += frac / POW10[digits];
				else v += frac * Math.pow(10, -digits);
			}
		}
		if (b == 101 || b == 69)
		{
			r.adv();
			b = r.peek();
			var eneg:Bool = false;
			if (b == 43 || b == 45)
			{
				if (b == 45) eneg = true;
				r.adv();
				b = r.peek();
			}
			var exp:Int = 0;
			while (b >= 48 && b <= 57)
			{
				exp = exp * 10 + (b - 48);
				r.adv();
				b = r.peek();
			}
			v *= Math.pow(10, eneg ? -exp : exp);
		}
		return neg ? -v : v;
	}

	static function hexVal(b:Int):Int
	{
		if (b >= 48 && b <= 57) return b - 48;
		if (b >= 65 && b <= 70) return b - 55;
		if (b >= 97 && b <= 102) return b - 87;
		return 0;
	}

	static function readString(r:ChartReader):String
	{
		r.skipWs();
		if (r.peek() != 34)
		{
			var sb0 = new StringBuf();
			while (true)
			{
				var b0:Int = r.peek();
				if (b0 == -1 || b0 == 44 || b0 == 125 || b0 == 93 || b0 == 32 || b0 == 10 || b0 == 13 || b0 == 9) break;
				sb0.addChar(b0);
				r.adv();
			}
			return sb0.toString();
		}
		r.adv();
		var sb = new StringBuf();
		while (true)
		{
			var b:Int = r.next();
			if (b == -1 || b == 34) break;
			if (b == 92)
			{
				var e:Int = r.next();
				switch (e)
				{
					case 110: sb.addChar(10);
					case 114: sb.addChar(13);
					case 116: sb.addChar(9);
					case 98: sb.addChar(8);
					case 102: sb.addChar(12);
					case 117:
						var code:Int = 0;
						for (i in 0...4) code = code * 16 + hexVal(r.next());
						sb.addChar(code);
					default: sb.addChar(e);
				}
			}
			else
			{
				sb.addChar(b);
			}
		}
		return sb.toString();
	}
}

/**
 * 带 1MB 缓冲的字节读取器, 只做顺序读取(peek/adv/next)。
 */
private class ChartReader
{
	static inline var BUF_SIZE:Int = 1 << 20;
	var f:FileInput;
	var buf:Bytes;
	var pos:Int = 0;
	var len:Int = 0;

	public function new(path:String)
	{
		f = File.read(path, true);
		buf = Bytes.alloc(BUF_SIZE);
		refill();
	}

	inline function refill():Void
	{
		pos = 0;
		try
		{
			len = f.readBytes(buf, 0, BUF_SIZE);
		}
		catch (e:Dynamic)
		{
			len = 0;
		}
		if (len < 0) len = 0;
	}

	public inline function peek():Int
	{
		if (pos >= len)
			refill();
		return (pos < len) ? buf.get(pos) : -1;
	}

	public inline function adv():Void
	{
		pos++;
	}

	public inline function next():Int
	{
		if (pos >= len)
			refill();
		var r:Int = -1;
		if (pos < len)
		{
			r = buf.get(pos);
			pos++;
		}
		return r;
	}

	public inline function skipWs():Void
	{
		while (true)
		{
			var b:Int = peek();
			if (b == 32 || b == 10 || b == 13 || b == 9) adv();
			else break;
		}
	}

	public function close():Void
	{
		try
		{
			f.close();
		}
		catch (e:Dynamic) {}
	}
}
