package backend;

import haxe.io.Bytes;
import sys.io.File;

/**
 * [RSlice] Parts 结构化 .mec 快路径扫描器
 *
 * 与 PackedScanner 的合并语义逐条一致（同轨 ±ghostRange 合并、每个 section 的
 * mustHitSection/gfSection 标志、lane/must 转换），但跳过 ChartCodec 的 JSON 字节重建
 * 和 PackedScanner 的 JSON 文本解析，直接消费 7 条结构化流：
 *   skeleton(带 NUL 占位) + times/rests/colDict 字典 + tdelta/cols/restidx varint。
 * 冷扫描 66 个 Part 从十几分钟级降到分钟级以内。
 */
class PartsFastScan
{
	public var out:Array<PackedChart> = [];
	public var rawCount:Float = 0;
	public var mergedAway:Float = 0;
	public var totalNotes:Float = 0;
	public var sawAnyNote:Bool = false;
	public var absoluteCols:Bool = false;
	public var ghostRange:Float = 15.0;

	var lastLane:Array<PackedChart> = [null, null, null, null];

	public function new() {}

	#if sys
	public static function isStructuredPacked(path:String):Bool
	{
		try
		{
			var f = File.read(path, true);
			var b = f.read(8);
			f.close();
			if (b == null || b.length < 8) return false;
			if (b.get(0) != 77 || b.get(1) != 69 || b.get(2) != 67 || b.get(3) != 49) return false;
			var ver:Int = b.get(4);
			var flags:Int = b.get(5);
			if (ver == 1) return false;
			return ((flags >> 1) & 3) == ChartCodec.CODEC_STRUCT;
		}
		catch (e:Dynamic) {}
		return false;
	}
	#else
	public static function isStructuredPacked(path:String):Bool return false;
	#end

	static inline function u32(b:Bytes, p:Int):Int
	{
		return (b.get(p) & 255) | ((b.get(p + 1) & 255) << 8) | ((b.get(p + 2) & 255) << 16) | ((b.get(p + 3) & 255) << 24);
	}

	/** 扫描一个 Part；成功返回 true。state(lastLane/out/计数) 跨 Part 保持。 */
	public function scanPart(path:String):Bool
	{
		#if sys
		try
		{
			var bytes:Bytes = File.getBytes(path);
			if (bytes == null || !ChartCodec.isPacked(bytes)) return false;
			var h:ChartHeader = ChartCodec.readHeader(bytes);
			if (h.codec != ChartCodec.CODEC_STRUCT) return false;
			if (ChartCodec.lzmaDecoder == null) return false;

			var pos:Int = h.dataOffset;
			var end:Int = h.dataOffset + Std.int(h.compSize);
			var streams:Array<Bytes> = [];
			for (k in 0...7)
			{
				if (pos + 4 > end) return false;
				var flen:Int = u32(bytes, pos);
				if (flen < 13 || pos + 4 + flen > end) return false;
				var frame:Bytes = bytes.sub(pos + 4, flen);
				var raw:Bytes = ChartCodec.lzmaDecoder(frame);
				if (raw == null) return false;
				streams.push(raw);
				pos += 4 + flen;
			}
			if (pos != end) return false;
			decodeStreams(streams);
			return true;
		}
		catch (e:Dynamic)
		{
			trace('[PARTS] fast scan error on ' + path + ': ' + e);
			return false;
		}
		#else
		return false;
		#end
	}

	static function splitFloats(b:Bytes):Array<Float>
	{
		var out:Array<Float> = [];
		var start:Int = 0;
		var len:Int = b.length;
		for (i in 0...len)
		{
			if (b.get(i) == 10)
			{
				if (i > start)
				{
					var v:Null<Float> = Std.parseFloat(b.sub(start, i - start).toString());
					out.push(v == null ? 0.0 : v);
				}
				else out.push(0.0);
				start = i + 1;
			}
		}
		return out;
	}

	static function splitInts(b:Bytes):Array<Int>
	{
		var out:Array<Int> = [];
		var start:Int = 0;
		var len:Int = b.length;
		for (i in 0...len)
		{
			if (b.get(i) == 10)
			{
				if (i > start)
				{
					var v:Null<Float> = Std.parseFloat(b.sub(start, i - start).toString());
					out.push(v == null ? 0 : Std.int(v));
				}
				else out.push(0);
				start = i + 1;
			}
		}
		return out;
	}

	static function parseRests(b:Bytes, outSus:Array<Float>, outType:Array<String>):Void
	{
		var start:Int = 0;
		var len:Int = b.length;
		for (i in 0...len)
		{
			if (b.get(i) == 10)
			{
				var k:Int = start;
				var e:Int = i;
				if (k < e && b.get(k) == 44) k++; // ','
				var s0:Int = k;
				while (k < e && b.get(k) != 44) k++;
				var v:Null<Float> = Std.parseFloat(b.sub(s0, k - s0).toString());
				outSus.push(v == null ? 0.0 : v);
				var ts:String = null;
				if (k < e && b.get(k) == 44)
				{
					k++;
					if (k < e && b.get(k) == 34) // 引号字符串类型
					{
						k++;
						var t0:Int = k;
						while (k < e && b.get(k) != 34) k++;
						ts = b.sub(t0, k - t0).toString();
					}
				}
				outType.push(ts);
				start = i + 1;
			}
		}
	}

	function decodeStreams(streams:Array<Bytes>):Void
	{
		var sk:Bytes = streams[0];
		var td:Bytes = streams[4];
		var cols:Bytes = streams[5];
		var ridx:Bytes = streams[6];

		var tVals:Array<Float> = splitFloats(streams[1]);
		var cVals:Array<Int> = splitInts(streams[3]);
		var rSus:Array<Float> = [];
		var rType:Array<String> = [];
		parseRests(streams[2], rSus, rType);

		var skLen:Int = sk.length;
		var tdP:Int = 0;
		var ckP:Int = 0;
		var rkP:Int = 0;
		var prevT:Int = 0;
		var mustHit:Bool = true;
		var gfSection:Bool = false;
		var out:Array<PackedChart> = this.out;
		var lastLane:Array<PackedChart> = this.lastLane;
		var range:Float = ghostRange;
		var absCols:Bool = absoluteCols;
		var tLen:Int = tVals.length;
		var cLen:Int = cVals.length;
		var rLen:Int = rSus.length;
		var rawC:Float = rawCount;
		var mergedC:Float = mergedAway;
		var totalC:Float = totalNotes;
		var saw:Bool = sawAnyNote;

		var i:Int = 0;
		while (i < skLen)
		{
			var c:Int = sk.get(i);
			if (c == 0)
			{
				var v:Int = td.get(tdP++);
				if ((v & 128) != 0)
				{
					var sh:Int = 7;
					v = v & 127;
					while (true)
					{
						var cc:Int = td.get(tdP++);
						v |= (cc & 127) << sh;
						if ((cc & 128) == 0) break;
						sh += 7;
					}
				}
				prevT += ((v & 1) == 0) ? (v >> 1) : -((v + 1) >> 1);
				var ci:Int = cols.get(ckP++);
				if ((ci & 128) != 0)
				{
					var sh2:Int = 7;
					ci = ci & 127;
					while (true)
					{
						var cc2:Int = cols.get(ckP++);
						ci |= (cc2 & 127) << sh2;
						if ((cc2 & 128) == 0) break;
						sh2 += 7;
					}
				}
				var ri:Int = ridx.get(rkP++);
				if ((ri & 128) != 0)
				{
					var sh3:Int = 7;
					ri = ri & 127;
					while (true)
					{
						var cc3:Int = ridx.get(rkP++);
						ri |= (cc3 & 127) << sh3;
						if ((cc3 & 128) == 0) break;
						sh3 += 7;
					}
				}
				i++;
				if (i < skLen && sk.get(i) == 44) i++;

				if (prevT < 0 || prevT >= tLen || ci < 0 || ci >= cLen || ri < 0 || ri >= rLen) continue;
				var t:Float = tVals[prevT];
				var col:Int = cVals[ci];
				var sus:Float = rSus[ri];
				if (sus != sus) sus = 0.0;
				var lane:Int = col % 4;
				if (lane < 0) lane += 4;
				var must:Bool;
				if (absCols) must = (col >= 0 && col < 4);
				else must = (col < 4) ? mustHit : !mustHit;

				rawC++;
				var m:PackedChart = lastLane[lane];
				if (m != null && m.mustHit == must)
				{
					var d:Float = t - m.t;
					if (d <= range && d >= -range)
					{
						if (sus > m.holdLength) m.holdLength = sus;
						// 簇内堆叠颗数（与 PackedScanner ghostDensity 口径一致）：计分/统计按密度加权
						m.density += 1;
						mergedC++;
						if (must) totalC++;
						continue;
					}
				}
				var n:PackedChart = new PackedChart();
				n.t = t;
				n.lane = lane;
				n.mustHit = must;
				n.holdLength = sus;
				n.gfNote = gfSection && (must == mustHit);
				var ts:String = (ri < rType.length) ? rType[ri] : null;
				if (ts != null && ts.length > 0) n.noteType = ts;
				out.push(n);
				lastLane[lane] = n;
				if (must) totalC++;
				saw = true;
			}
			else if (c == 44)
			{
				i++;
			}
			else if (c == 123)
			{
				// 新 section 对象: PackedScanner 每个 section 重置 mustHit=true
				mustHit = true;
				i++;
			}
			else if (c == 34)
			{
				// 只在引号处匹配 section 标志键(整份 skeleton 里出现次数极少)
				if (i + 17 <= skLen && sk.get(i + 1) == 109 && sk.get(i + 2) == 117 && sk.get(i + 3) == 115
					&& sk.get(i + 4) == 116 && sk.get(i + 5) == 72 && sk.get(i + 6) == 105 && sk.get(i + 7) == 116
					&& sk.get(i + 8) == 83 && sk.get(i + 9) == 101 && sk.get(i + 10) == 99 && sk.get(i + 11) == 116
					&& sk.get(i + 12) == 105 && sk.get(i + 13) == 111 && sk.get(i + 14) == 110 && sk.get(i + 15) == 34
					&& sk.get(i + 16) == 58)
				{
					var j:Int = i + 17;
					while (j < skLen)
					{
						var w:Int = sk.get(j);
						if (w == 32 || w == 10 || w == 13 || w == 9) j++;
						else break;
					}
					mustHit = (j < skLen && sk.get(j) == 116);
					i = j;
				}
				else if (i + 12 <= skLen && sk.get(i + 1) == 103 && sk.get(i + 2) == 102 && sk.get(i + 3) == 83
					&& sk.get(i + 4) == 101 && sk.get(i + 5) == 99 && sk.get(i + 6) == 116 && sk.get(i + 7) == 105
					&& sk.get(i + 8) == 111 && sk.get(i + 9) == 110 && sk.get(i + 10) == 34 && sk.get(i + 11) == 58)
				{
					var j2:Int = i + 12;
					while (j2 < skLen)
					{
						var w2:Int = sk.get(j2);
						if (w2 == 32 || w2 == 10 || w2 == 13 || w2 == 9) j2++;
						else break;
					}
					gfSection = (j2 < skLen && sk.get(j2) == 116);
					i = j2;
				}
				else i++;
			}
			else i++;
		}

		this.rawCount = rawC;
		this.mergedAway = mergedC;
		this.totalNotes = totalC;
		this.sawAnyNote = saw;
	}
}
