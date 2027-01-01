package backend.cne;

import backend.Paths;
import backend.WeekData.WeekFile;
import haxe.xml.Access;

/**
 * CNE (Codename Engine 1.0.1) 周数据兼容层：
 *   data/weeks/weeks/<id>.xml (+ data/weeks/weeks.txt)
 *   data/config/freeplaySonglist.txt
 * -> 转换为 RSlice 的 WeekFile / WeekData
 *
 * 参考：funkin.backend.week.Week / WeekData
 */
class CNEWeek
{
	public static var lastLoadedWeeks:Array<{id:String, weekFile:WeekFile, mod:String, rawXml:String}> = [];

	/** 列出某个 CNE mod 里所有周 id（按 weeks.txt 顺序，其余按目录顺序追加） */
	public static function listWeekIds(mod:String):Array<String>
	{
		var ids:Array<String> = [];
		#if sys
		var base = CNECompat.modRoot(mod);
		var weeksDir = base + 'data/weeks/weeks/';
		if (!CNECompat.fsIsDir(weeksDir)) return ids;
		var txtPath = base + 'data/weeks/weeks.txt';
		var txt = CNECompat.fsRead(txtPath);
		if (txt != null)
		{
			for (line in txt.split('\n'))
			{
				line = line.trim();
				if (line.length == 0 || line.startsWith('#')) continue;
				if (CNECompat.fsExists(weeksDir + line + '.xml') && !ids.contains(line)) ids.push(line);
			}
		}
		try
		{
			var files:Array<String> = sys.FileSystem.readDirectory(weeksDir);
			files.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));
			for (f in files)
			{
				if (!f.toLowerCase().endsWith('.xml')) continue;
				var id = f.substr(0, f.length - 4);
				if (!ids.contains(id)) ids.push(id);
			}
		}
		catch (e:Dynamic) {}
		#end
		return ids;
	}

	/** 解析单个 CNE 周 XML，返回 RSlice WeekFile */
	public static function loadWeekXml(mod:String, id:String, rawXml:String):WeekFile
	{
		#if sys
		if (rawXml == null) return null;
		var xml:Access = null;
		try xml = new Access(Xml.parse(rawXml).firstElement())
		catch (e:Dynamic)
		{
			trace('[CNE] 无法解析周 XML: $id.xml ($e)');
			return null;
		}
		if (xml == null || !xml.has.name) return null;

		var weekName = xml.att.name;
		var sprite = xml.has.sprite ? xml.att.sprite : id;

		// CNE chars 顺序：[dad, bf, gf] -> RSlice weekCharacters
		var chars:Array<String> = ['', 'bf', 'gf'];
		if (xml.has.chars)
		{
			var split = xml.att.chars.split(',');
			for (i in 0...3)
			{
				var c = i < split.length ? split[i].trim() : '';
				if (c.length == 0 || c == 'none' || c == 'null')
					chars[i] = '';
				else
					chars[i] = c;
			}
		}

		// 歌曲列表：从歌曲 meta 取 icon 与颜色
		var songs:Array<Dynamic> = [];
		var songNames:Array<String> = [];
		for (songNode in xml.nodes.song)
		{
			if (songNode == null) continue;
			var name = songNode.innerData.trim();
			if (name.length == 0) continue;
			var meta = CNEChart.readMeta(mod, name);
			var icon = 'dad';
			var rgb:Array<Int> = [146, 113, 253];
			if (meta != null)
			{
				var iconField:Dynamic = Reflect.field(meta, 'icon');
				if (iconField != null && Std.string(iconField).length > 0) icon = Std.string(iconField);
				var colorField:Dynamic = Reflect.field(meta, 'color');
				if (colorField != null) rgb = CNEChart.colorStringToRGB(Std.string(colorField));
			}
			songs.push([name, icon, rgb]);
			songNames.push(name);
		}
		if (songs.length <= 0) return null;

		// 难度：XML 中 <difficulty name="..."/> 优先，否则用该周歌曲实际存在的谱面难度
		var diffs:Array<String> = [];
		for (d in xml.nodes.difficulty)
		{
			if (d.has.name && d.att.name.trim().length > 0)
			{
				var dn = CNEChart.difficultyDisplay(d.att.name.trim());
				if (!diffs.contains(dn)) diffs.push(dn);
			}
		}
		if (diffs.length == 0)
			diffs = CNEChart.collectWeekDifficulties(mod, songNames);

		var weekFile:WeekFile = {
			songs: songs,
			weekCharacters: chars,
			weekBackground: sprite,
			weekBefore: '',
			storyName: weekName,
			weekName: weekName,
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			// CNE 周的剧情菜单背景/角色资源在 RSlice 里并不存在，默认只在 Freeplay 显示
			hideStoryMode: true,
			hideFreeplay: false,
			difficulties: diffs.join(',')
		};
		return weekFile;
		#else
		return null;
		#end
	}

	/**
	 * 从 CNE freeplaySonglist.txt 构建虚拟周（当 mod 没有任何 week XML 时兜底）
	 * CNE 的 freeplay 列表：每行一个歌名，空行分隔
	 */
	public static function loadFreeplayListWeek(mod:String, id:String):WeekFile
	{
		#if sys
		var base = CNECompat.modRoot(mod);
		var txt = CNECompat.fsRead(base + 'data/config/freeplaySonglist.txt');
		if (txt == null) txt = CNECompat.fsRead(base + 'data/freeplaySonglist.txt');
		if (txt == null) return null;
		var songs:Array<Dynamic> = [];
		var songNames:Array<String> = [];
		for (line in txt.split('\n'))
		{
			line = line.trim();
			if (line.length == 0) continue;
			var folder = CNEChart.findSongFolder(mod, line);
			if (folder == null) continue;
			var meta = CNEChart.readMeta(mod, folder);
			var icon = 'dad';
			var rgb:Array<Int> = [146, 113, 253];
			if (meta != null)
			{
				var iconField:Dynamic = Reflect.field(meta, 'icon');
				if (iconField != null && Std.string(iconField).length > 0) icon = Std.string(iconField);
				var colorField:Dynamic = Reflect.field(meta, 'color');
				if (colorField != null) rgb = CNEChart.colorStringToRGB(Std.string(colorField));
			}
			// 用 CNE 中的原始歌名（保持显示）
			if (!songNames.contains(line))
			{
				songs.push([line, icon, rgb]);
				songNames.push(line);
			}
		}
		if (songs.length <= 0) return null;
		var diffs = CNEChart.collectWeekDifficulties(mod, songNames);
		var weekFile:WeekFile = {
			songs: songs,
			weekCharacters: ['', 'bf', 'gf'],
			weekBackground: '',
			weekBefore: '',
			storyName: mod,
			weekName: mod,
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: true,
			hideFreeplay: false,
			difficulties: diffs.join(',')
		};
		return weekFile;
		#else
		return null;
		#end
	}

	/** 加载某个 CNE mod 的全部周（含 freeplaySonglist 兜底虚拟周） */
	public static function loadModWeeks(mod:String):Array<{id:String, weekFile:WeekFile}>
	{
		var result:Array<{id:String, weekFile:WeekFile}> = [];
		#if sys
		var ids = listWeekIds(mod);
		for (id in ids)
		{
			var path = CNECompat.modRoot(mod) + 'data/weeks/weeks/' + id + '.xml';
			var raw = CNECompat.fsRead(path);
			var wf = loadWeekXml(mod, id, raw);
			if (wf != null)
			{
				result.push({id: id, weekFile: wf});
				lastLoadedWeeks.push({id: id, weekFile: wf, mod: mod, rawXml: raw});
			}
		}
		// 没有任何 week XML 时：用 freeplaySonglist.txt 生成虚拟周，保证歌曲可在 Freeplay 出现
		if (result.length == 0)
		{
			var virtualId = 'cne-' + mod;
			var wf = loadFreeplayListWeek(mod, virtualId);
			if (wf != null) result.push({id: virtualId, weekFile: wf});
		}

		// CNE Freeplay 解锁曲目：执行 mod 的 data/states/FreeplayState.hx 探测 songList.songs.push(...)
		var unlocked = backend.cne.script.CNEScriptHost.probeFreeplayUnlocks(mod);
		if (unlocked.length > 0)
		{
			if (result.length == 0)
			{
				var virtualId = 'cne-' + mod;
				var wf:WeekFile = {
					songs: [],
					weekCharacters: ['', 'bf', 'gf'],
					weekBackground: '',
					weekBefore: '',
					storyName: mod,
					weekName: mod,
					startUnlocked: true,
					hiddenUntilUnlocked: false,
					hideStoryMode: true,
					hideFreeplay: false,
					difficulties: 'Normal'
				};
				result.push({id: virtualId, weekFile: wf});
			}
			var target = result[0].weekFile;
			var curDiffs:Array<String> = target.difficulties == null ? [] : target.difficulties.split(',');
			for (m in unlocked)
			{
				var songName:String = m.name;
				var fmt = Paths.formatToSongPath(songName);
				var exists = false;
				for (song in target.songs)
				{
					if (song == null || song[0] == null) continue;
					if (Paths.formatToSongPath(Std.string(song[0])) == fmt)
					{
						exists = true;
						break;
					}
				}
				if (exists) continue;
				target.songs.push([songName, m.icon, m.rgb]);
				for (d in (m.difficulties : Array<String>))
				{
					var disp = CNEChart.difficultyDisplay(d);
					if (!curDiffs.contains(disp)) curDiffs.push(disp);
				}
				trace('[CNE] Freeplay 已解锁曲目: ' + songName + ' (' + mod + ')');
			}
			target.difficulties = curDiffs.join(',');
		}
		#end
		return result;
	}
}
