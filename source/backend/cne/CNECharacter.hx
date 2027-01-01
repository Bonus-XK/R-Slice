package backend.cne;

import backend.Mods;
import backend.Paths;
import haxe.xml.Access;

using StringTools;

private typedef CNEAnim = {
	var name:String;
	var anim:String;
	var fps:Int;
	var loop:Bool;
	var offsets:Array<Dynamic>;
	var indices:Array<Int>;
}

/**
 * CNE (Codename Engine 1.0.1) 角色兼容层：
 *   data/characters/<name>.xml -> RSlice CharacterFile（JSON 等效结构）
 *
 * 参考：funkin.game.Character.buildCharacter / fixChar / playAnim
 */
class CNECharacter
{
	/** 在当前 CNE mod 中查找角色 XML，返回文件路径或 null */
	public static function findCharacterXml(character:String):Null<String>
	{
		#if sys
		if (character == null || character.length == 0) return null;
		if (!CNECompat.isCurrentModCNE()) return null;
		var mod = Mods.currentModDirectory;
		var base = CNECompat.modRoot(mod) + 'data/characters/';
		var direct = base + character + '.xml';
		if (CNECompat.fsExists(direct)) return direct;
		try
		{
			var lower = (character + '.xml').toLowerCase();
			for (f in sys.FileSystem.readDirectory(base))
				if (f.toLowerCase() == lower) return base + f;
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	/** 解析 CNE 的 indices 字符串（如 "2..12,0,1"） */
	public static function parseIndices(s:String):Array<Int>
	{
		var result:Array<Int> = [];
		if (s == null) return result;
		for (part in s.split(','))
		{
			part = part.trim();
			if (part.length == 0) continue;
			var dots = part.indexOf('..');
			if (dots > 0)
			{
				var a:Null<Int> = Std.parseInt(part.substr(0, dots));
				var b:Null<Int> = Std.parseInt(part.substr(dots + 2));
				if (a != null && b != null)
				{
					var inc = a <= b ? 1 : -1;
					var i = a;
					var guard = 0;
					while (guard++ < 100000)
					{
						result.push(i);
						if (i == b) break;
						i += inc;
					}
				}
			}
			else
			{
				var n:Null<Int> = Std.parseInt(part);
				if (n != null) result.push(n);
			}
		}
		return result;
	}

	static function parseFloatDef(s:String, def:Float):Float
	{
		if (s == null) return def;
		var n:Null<Float> = Std.parseFloat(s.trim());
		return (n == null || Math.isNaN(n)) ? def : n;
	}

	static function parseBoolDef(s:String, def:Bool):Bool
	{
		if (s == null) return def;
		s = s.trim().toLowerCase();
		if (s == 'true') return true;
		if (s == 'false') return false;
		return def;
	}

	/**
	 * 把 CNE 角色 XML 转为 RSlice CharacterFile 结构的 Dynamic。
	 * @param xmlPath 角色 XML 路径
	 * @param character 角色名（动画回调/默认 sprite/icon 兜底用）
	 * @param isPlayer 该角色在游戏中的阵营（决定是否交换左右动画）
	 */
	public static function toCharacterFile(xmlPath:String, character:String, isPlayer:Bool):Dynamic
	{
		#if sys
		var raw = CNECompat.fsRead(xmlPath);
		if (raw == null) return null;
		var xml:Access = null;
		try xml = new Access(Xml.parse(raw).firstElement())
		catch (e:Dynamic)
		{
			trace('[CNE] 无法解析角色 XML: $xmlPath ($e)');
			return null;
		}
		if (xml == null) return null;

		var sprite = xml.has.sprite ? xml.att.sprite : character;
		// 若该 sprite 图集不在 CNE mod 内（如引用了 CNE 自带的 bf/dad 图集），返回 null 让调用方回退到 RSlice 角色 json
		var modRoot = CNECompat.modRoot(Mods.currentModDirectory);
		var hasOwnSprite:Bool = false;
		for (ext in ['png', 'xml', 'txt', 'json'])
		{
			if (CNECompat.fsExists(modRoot + 'images/characters/' + sprite + '.' + ext))
			{
				hasOwnSprite = true;
				break;
			}
		}
		if (!hasOwnSprite && CNECompat.fsExists(modRoot + 'images/characters/' + sprite + '/Animation.json'))
			hasOwnSprite = true;
		if (!hasOwnSprite) return null;

		var scale = xml.has.scale ? parseFloatDef(xml.att.scale, 1) : 1.0;
		var flipX = xml.has.flipX ? parseBoolDef(xml.att.flipX, false) : false;
		var xmlIsPlayer = xml.has.isPlayer ? parseBoolDef(xml.att.isPlayer, false) : false;
		var icon = xml.has.icon ? xml.att.icon : character;
		var holdTime = xml.has.holdTime ? parseFloatDef(xml.att.holdTime, 4) : 4.0;
		var antialiasing = xml.has.antialiasing ? parseBoolDef(xml.att.antialiasing, true) : true;
		var defFps = xml.has.defFps ? parseFloatDef(xml.att.defFps, 24) : 24.0;

		var gx = xml.has.x ? parseFloatDef(xml.att.x, 0) : 0.0;
		var gy = xml.has.y ? parseFloatDef(xml.att.y, 0) : 0.0;
		var camx = xml.has.camx ? parseFloatDef(xml.att.camx, 0) : 0.0;
		var camy = xml.has.camy ? parseFloatDef(xml.att.camy, 0) : 0.0;

		var healthColors:Array<Int> = [161, 161, 161];
		if (xml.has.color) healthColors = CNEChart.colorStringToRGB(xml.att.color);

		// CNE playAnim: offset.set(globalOffset.x * (isPlayer != playerOffsets ? 1 : -1), -globalOffset.y)
		// RSlice: 绘制 x = x + position[0], 绘制 y = y + position[1]
		var sign = (isPlayer != xmlIsPlayer) ? 1 : -1;
		var posX = -gx * sign;
		var posY = gy;

		var animations:Array<Dynamic> = [];
		var rawAnims:Array<CNEAnim> = [];
		for (node in xml.elements)
		{
			if (node == null || node.name != 'anim') continue;
			if (!node.has.name) continue;
			var name = node.att.name.trim();
			if (name.length == 0) continue;
			var animPrefix = node.has.anim ? node.att.anim : name;
			var fpsF = node.has.fps ? parseFloatDef(node.att.fps, defFps) : defFps;
			var fps = Std.int(fpsF);
			if (fps <= 0) fps = 24;
			var loop = node.has.loop ? parseBoolDef(node.att.loop, false) : false;
			var ox = node.has.x ? parseFloatDef(node.att.x, 0) : 0.0;
			var oy = node.has.y ? parseFloatDef(node.att.y, 0) : 0.0;
			var indices:Array<Int> = node.has.indices ? parseIndices(node.att.indices) : null;
			rawAnims.push({
				name: name,
				anim: animPrefix,
				fps: fps,
				loop: loop,
				offsets: [ox, oy],
				indices: (indices != null && indices.length > 0) ? indices : null
			});
		}

		// CNE fixChar: when (isPlayer != playerOffsets) swaps singLEFT/singRIGHT anim frames & offsets
		if (isPlayer != xmlIsPlayer)
		{
			for (pair in [['singLEFT', 'singRIGHT'], ['singLEFTmiss', 'singRIGHTmiss']])
			{
				var a:CNEAnim = null;
				var b:CNEAnim = null;
				for (r in rawAnims)
				{
					if (r.name == pair[0]) a = r;
					if (r.name == pair[1]) b = r;
				}
				if (a != null && b != null)
				{
					var tmpAnim = a.anim; a.anim = b.anim; b.anim = tmpAnim;
					var tmpOff = a.offsets; a.offsets = b.offsets; b.offsets = tmpOff;
					var tmpIdx = a.indices; a.indices = b.indices; b.indices = tmpIdx;
				}
			}
		}

		for (r in rawAnims)
		{
			animations.push({
				anim: r.name,
				name: r.anim,
				fps: r.fps,
				loop: r.loop,
				indices: r.indices,
				offsets: r.offsets
			});
		}

		var file:Dynamic = {
			animations: animations,
			image: 'characters/' + sprite,
			scale: scale,
			sing_duration: holdTime,
			healthicon: icon,
			position: [posX, posY],
			camera_position: [gx + camx, gy + camy],
			flip_x: flipX,
			no_antialiasing: !antialiasing,
			healthbar_colors: healthColors,
			vocals_file: '',
			_editor_isPlayer: xmlIsPlayer
		};
		return file;
		#else
		return null;
		#end
	}
}
