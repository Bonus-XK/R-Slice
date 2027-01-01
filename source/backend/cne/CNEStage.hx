package backend.cne;

import backend.Mods;
import backend.Paths;
import backend.StageData.StageFile;
import haxe.xml.Access;

using StringTools;

/**
 * CNE (Codename Engine 1.0.1) 舞台兼容层：
 *   data/stages/<stage>.xml -> RSlice StageFile（objects 列表）
 *
 * 参考：funkin.game.Stage / funkin.backend.utils.XMLUtil
 */
class CNEStage
{
	/** 在当前 CNE mod 中查找舞台 XML */
	public static function findStageXml(stage:String):Null<String>
	{
		#if sys
		if (stage == null || stage.length == 0) return null;
		if (!CNECompat.isCurrentModCNE()) return null;
		var mod = Mods.currentModDirectory;
		var base = CNECompat.modRoot(mod) + 'data/stages/';
		var direct = base + stage + '.xml';
		if (CNECompat.fsExists(direct)) return direct;
		try
		{
			var lower = (stage + '.xml').toLowerCase();
			for (f in sys.FileSystem.readDirectory(base))
				if (f.toLowerCase() == lower) return base + f;
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	static function has(a:Access, name:String):Bool
	{
		return a.x.exists(name);
	}

	static function get(a:Access, name:String, def:String = null):String
	{
		return a.x.exists(name) ? a.att.resolve(name) : def;
	}

	static function parseF(s:String, def:Float = 0):Float
	{
		if (s == null) return def;
		var n:Null<Float> = Std.parseFloat(s.trim());
		return (n == null || Math.isNaN(n)) ? def : n;
	}

	static function normalizeColor(s:String):String
	{
		if (s == null) return '#FFFFFFFF';
		s = s.trim();
		if (s.length == 0 || s == '-1') return '#FFFFFFFF';
		if (s.indexOf('0x') == 0) s = s.substr(2);
		if (s.charAt(0) != '#') s = '#' + s;
		return s;
	}

	/** 检查 mod 内 images/<key>.(xml|txt|json) 是否存在（图集） */
	static function hasAtlas(mod:String, imageKey:String):String
	{
		#if sys
		var imgs = CNECompat.modRoot(mod) + 'images/';
		for (ext in ['xml', 'txt', 'json'])
		{
			var p = imgs + imageKey + '.' + ext;
			if (CNECompat.fsExists(p)) return ext;
		}
		// 大小写不敏感查找（目录逐级）
		var parts = imageKey.split('/');
		var fileName = parts.pop();
		var dir = imgs;
		for (p in parts) dir += p + '/';
		if (!CNECompat.fsIsDir(dir)) return null;
		try
		{
			var lower = fileName.toLowerCase();
			var files = sys.FileSystem.readDirectory(dir);
			for (ext in ['xml', 'txt', 'json'])
			{
				var want = lower + '.' + ext;
				for (f in files)
					if (f.toLowerCase() == want) return ext;
			}
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	/** 统计图集帧数（无 anim 节点时生成全帧 idle 动画用） */
	static function countFrames(mod:String, imageKey:String, ext:String):Int
	{
		#if sys
		var path = CNECompat.modRoot(mod) + 'images/' + imageKey + '.' + ext;
		var raw = CNECompat.fsRead(path);
		if (raw == null) return 0;
		switch (ext)
		{
			case 'xml':
				return countOccurrences(raw, '<SubTexture');
			case 'txt':
				var n = 0;
				for (line in raw.split('\n'))
				{
					line = line.trim();
					if (line.length > 0 && line.indexOf('=') >= 0) n++;
				}
				return n;
			default:
				return 0;
		}
		#else
		return 0;
		#end
	}

	static function countOccurrences(s:String, sub:String):Int
	{
		var count = 0;
		var pos = 0;
		while (true)
		{
			var i = s.indexOf(sub, pos);
			if (i < 0) break;
			count++;
			pos = i + sub.length;
		}
		return count;
	}

	/** 把 CNE 舞台 XML 转为 RSlice StageFile */
	public static function toStageFile(xmlPath:String, stage:String):StageFile
	{
		#if sys
		var raw = CNECompat.fsRead(xmlPath);
		if (raw == null) return null;
		var xml:Access = null;
		try xml = new Access(Xml.parse(raw).firstElement())
		catch (e:Dynamic)
		{
			trace('[CNE] 无法解析舞台 XML: $xmlPath ($e)');
			return null;
		}
		if (xml == null) return null;

		var mod = Mods.currentModDirectory;
		var zoom = has(xml, 'zoom') ? parseF(get(xml, 'zoom'), 1.05) : 1.05;
		var folder = has(xml, 'folder') ? get(xml, 'folder', '') : '';
		if (folder.length > 0 && !folder.endsWith('/')) folder += '/';

		// 角色位置默认值（CNE Stage.getDefaultPos）
		var bfPos:Array<Dynamic> = [770.0, 100.0];
		var gfPos:Array<Dynamic> = [400.0, 130.0];
		var dadPos:Array<Dynamic> = [100.0, 100.0];
		var bfCam:Array<Float> = [0.0, 0.0];
		var gfCam:Array<Float> = [0.0, 0.0];
		var dadCam:Array<Float> = [0.0, 0.0];
		var seenBf = false, seenGf = false, seenDad = false;

		var objects:Array<Dynamic> = [];

		// 拍平 high-memory / low-memory 包装节点
		var flat:Array<Access> = [];
		for (node in xml.elements)
		{
			if (node == null) continue;
			if (node.name == 'high-memory' || node.name == 'low-memory')
			{
				for (e in node.elements) if (e != null) flat.push(e);
			}
			else flat.push(node);
		}

		for (node in flat)
		{
			switch (node.name)
			{
				case 'sprite', 'spr', 'sparrow':
					if (!has(node, 'sprite') && !has(node, 'name')) continue;
					var sprName = has(node, 'name') ? get(node, 'name', '') : get(node, 'sprite', '');
					var sprImage = has(node, 'sprite') ? get(node, 'sprite', sprName) : sprName;
					if (sprName.length == 0) sprName = sprImage;
					if (sprImage.length == 0) continue;
					var imageKey = folder + sprImage;
					var atlasExt = hasAtlas(mod, imageKey);

					var x = has(node, 'x') ? parseF(get(node, 'x'), 0) : 0.0;
					var y = has(node, 'y') ? parseF(get(node, 'y'), 0) : 0.0;
					var scroll = has(node, 'scroll') ? parseF(get(node, 'scroll'), 1) : 1.0;
					var scrollX = has(node, 'scrollx') ? parseF(get(node, 'scrollx'), scroll) : scroll;
					var scrollY = has(node, 'scrolly') ? parseF(get(node, 'scrolly'), scroll) : scroll;
					var scaleVal = has(node, 'scale') ? parseF(get(node, 'scale'), 1) : 1.0;
					var scaleX = has(node, 'scalex') ? parseF(get(node, 'scalex'), scaleVal) : scaleVal;
					var scaleY = has(node, 'scaley') ? parseF(get(node, 'scaley'), scaleVal) : scaleVal;
					var alpha = has(node, 'alpha') ? parseF(get(node, 'alpha'), 1) : 1.0;
					var angle = has(node, 'angle') ? parseF(get(node, 'angle'), 0) : 0.0;
					var antialiasing = has(node, 'antialiasing') ? (get(node, 'antialiasing') == 'true') : true;
					var flipX = has(node, 'flipX') && get(node, 'flipX') == 'true';
					var flipY = has(node, 'flipY') && get(node, 'flipY') == 'true';
					var color = normalizeColor(has(node, 'color') ? get(node, 'color') : null);
					var updateHitbox = has(node, 'updateHitbox') && get(node, 'updateHitbox') == 'true';

					var obj:Dynamic = {
						type: atlasExt != null ? 'animatedSprite' : 'sprite',
						name: sprName,
						x: x,
						y: y,
						image: imageKey,
						scroll: [scrollX, scrollY],
						scale: [scaleX, scaleY],
						alpha: alpha,
						angle: angle,
						color: color,
						filters: 3,
						antialiasing: antialiasing,
						flipX: flipX,
						flipY: flipY,
						cneNoHitbox: !updateHitbox
					};

					if (atlasExt != null)
					{
						var anims:Array<Dynamic> = [];
						var defFps = 24.0;
						for (an in node.elements)
						{
							if (an == null || an.name != 'anim' || !has(an, 'name')) continue;
							var aName = get(an, 'name', '').trim();
							if (aName.length == 0) continue;
							var aPrefix = has(an, 'anim') ? get(an, 'anim') : aName;
							var fps = has(an, 'fps') ? parseF(get(an, 'fps'), defFps) : defFps;
							var fpsInt = Std.int(fps);
							if (fpsInt <= 0) fpsInt = 24;
							var loop = has(an, 'loop') && get(an, 'loop') == 'true';
							var ox = has(an, 'x') ? parseF(get(an, 'x'), 0) : 0.0;
							var oy = has(an, 'y') ? parseF(get(an, 'y'), 0) : 0.0;
							var indices:Array<Int> = has(an, 'indices') ? CNECharacter.parseIndices(get(an, 'indices')) : null;
							if (indices != null && indices.length == 0) indices = null;
							anims.push({
								anim: aName,
								name: aPrefix,
								fps: fpsInt,
								loop: loop,
								indices: indices,
								offsets: [ox, oy]
							});
						}
						if (anims.length == 0)
						{
							// 无 anim 节点：CNE 会播放覆盖全部帧的 idle 动画
							var frameCount = countFrames(mod, imageKey, atlasExt);
							var indices:Array<Int> = [];
							if (frameCount > 0)
								for (i in 0...frameCount) indices.push(i);
							anims.push({
								anim: 'idle',
								name: '',
								fps: 24,
								loop: true,
								indices: indices,
								offsets: [0, 0]
							});
						}
						obj.animations = anims;
						obj.firstAnimation = anims[0].anim;
					}
					objects.push(obj);

				case 'box', 'solid':
					if (!has(node, 'name') || !has(node, 'width') || !has(node, 'height')) continue;
					var w = parseF(get(node, 'width'), 1);
					var h = parseF(get(node, 'height'), 1);
					var x = has(node, 'x') ? parseF(get(node, 'x'), 0) : 0.0;
					var y = has(node, 'y') ? parseF(get(node, 'y'), 0) : 0.0;
					var scroll = has(node, 'scroll') ? parseF(get(node, 'scroll'), 1) : 1.0;
					var scrollX = has(node, 'scrollx') ? parseF(get(node, 'scrollx'), scroll) : scroll;
					var scrollY = has(node, 'scrolly') ? parseF(get(node, 'scrolly'), scroll) : scroll;
					var alpha = has(node, 'alpha') ? parseF(get(node, 'alpha'), 1) : 1.0;
					var angle = has(node, 'angle') ? parseF(get(node, 'angle'), 0) : 0.0;
					var color = normalizeColor(has(node, 'color') ? get(node, 'color') : null);
					objects.push({
						type: 'square',
						name: get(node, 'name', 'box'),
						x: x,
						y: y,
						scale: [w, h],
						scroll: [scrollX, scrollY],
						alpha: alpha,
						angle: angle,
						color: color,
						filters: 3
					});

				case 'boyfriend', 'bf', 'player':
					seenBf = true;
					if (has(node, 'x')) bfPos[0] = parseF(get(node, 'x'), bfPos[0]);
					if (has(node, 'y')) bfPos[1] = parseF(get(node, 'y'), bfPos[1]);
					if (has(node, 'camxoffset')) bfCam[0] = parseF(get(node, 'camxoffset'), 0);
					if (has(node, 'camyoffset')) bfCam[1] = parseF(get(node, 'camyoffset'), 0);
					objects.push({type: 'boyfriend'});

				case 'girlfriend', 'gf':
					seenGf = true;
					if (has(node, 'x')) gfPos[0] = parseF(get(node, 'x'), gfPos[0]);
					if (has(node, 'y')) gfPos[1] = parseF(get(node, 'y'), gfPos[1]);
					if (has(node, 'camxoffset')) gfCam[0] = parseF(get(node, 'camxoffset'), 0);
					if (has(node, 'camyoffset')) gfCam[1] = parseF(get(node, 'camyoffset'), 0);
					objects.push({type: 'gf'});

				case 'dad', 'opponent':
					seenDad = true;
					if (has(node, 'x')) dadPos[0] = parseF(get(node, 'x'), dadPos[0]);
					if (has(node, 'y')) dadPos[1] = parseF(get(node, 'y'), dadPos[1]);
					if (has(node, 'camxoffset')) dadCam[0] = parseF(get(node, 'camxoffset'), 0);
					if (has(node, 'camyoffset')) dadCam[1] = parseF(get(node, 'camyoffset'), 0);
					objects.push({type: 'dad'});

				default:
					// ratings / combo / character / property / extension 等跳过
			}
		}

		// CNE 对缺失的角色位会按 girlfriend -> dad -> boyfriend 顺序补在末尾
		if (!seenGf) objects.push({type: 'gf'});
		if (!seenDad) objects.push({type: 'dad'});
		if (!seenBf) objects.push({type: 'boyfriend'});

		var file:StageFile = {
			directory: '',
			defaultZoom: zoom,
			stageUI: 'normal',
			boyfriend: bfPos,
			girlfriend: gfPos,
			opponent: dadPos,
			hide_girlfriend: false,
			camera_boyfriend: bfCam,
			camera_opponent: dadCam,
			camera_girlfriend: gfCam,
			camera_speed: 1,
			objects: objects
		};
		return file;
		#else
		return null;
		#end
	}
}
