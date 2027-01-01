package backend.cne.script;

import backend.cne.CNEChart;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.math.FlxPoint;
import flixel.group.FlxSpriteGroup;
import objects.Character;
import objects.StrumNote;

/**
 * CNE 兼容：CNE 脚本看到的 strumLine 对象（含 characters / members）。
 */
class CNEStrumLine
{
	public var characters:Array<Character> = [];
	public var members:Array<StrumNote> = [];
	public var type:Int = 0;
	public var position:String = 'dad';
	public var visible:Bool = true;
	public var data:Dynamic = null;
	public var altAnim:Bool = false;
	public var vocalsSuffix:String = '';
	public var vocals:Dynamic = null;
	public var index:Int = 0;
	public var cpu:Bool = false;

	public function new() {}

	public function iterator():Iterator<StrumNote>
		return members.iterator();
}

class CNECharacterGroup
{
	public var members:Array<Character> = [];
	public function new() {}

	public function iterator():Iterator<Character>
		return members.iterator();
}

class CNEStrumLineGroup
{
	public var members:Array<CNEStrumLine> = [];
	public function new() {}

	public function iterator():Iterator<CNEStrumLine>
		return members.iterator();
}

class CNEStageWorld
{
	public var characterPoses:haxe.ds.StringMap<Dynamic> = new haxe.ds.StringMap();
	public var stageSprites:Dynamic = {};
	public var stageName:String = '';

	public function new()
	{
		characterPoses.set('dad', {camxoffset: 0, camyoffset: 0});
		characterPoses.set('boyfriend', {camxoffset: 0, camyoffset: 0});
		characterPoses.set('girlfriend', {camxoffset: 0, camyoffset: 0});
	}

	/** CNE Stage.getSprite：按名字取舞台精灵（RSlice 中从 PlayState.variables 取） */
	public function getSprite(name:String):Dynamic
	{
		try
		{
			var ps = states.PlayState.instance;
			if (ps != null) return ps.getLuaObject(name);
		}
		catch (e:Dynamic) {}
		return null;
	}
}

/**
 * CNE 兼容：PlayState facade（CNE 脚本父实例 & 全局变量绑定对象）。
 * 所有 CNE 脚本直接访问的字段在这里暴露，并同步自 RSlice 的真实 PlayState。
 */
class CNEPlayStateWorld
{
	public var real:states.PlayState;
	public var strumLines:CNEStrumLineGroup = new CNEStrumLineGroup();
	public var events:Array<Dynamic> = [];
	public var stage:CNEStageWorld = new CNEStageWorld();

	// CNE 脚本可读/可写的字段（每次 sync 从真实 PlayState 更新）
	public var boyfriend:Character = null;
	public var dad:Character = null;
	public var gf:Character = null;
	public var camHUD:FlxCamera = null;
	public var camGame:FlxCamera = null;
	public var camOther:FlxCamera = null;
	public var camFollow:Dynamic = null;
	public var scoreTxt:FlxText = null;
	public var comboGroup:FlxSpriteGroup = null;
	public var healthBar:Dynamic = null;
	public var healthBarBG:Dynamic = {visible: false};
	public var iconP1:Dynamic = null;
	public var iconP2:Dynamic = null;
	public var inst:Dynamic = null;
	public var vocals:Dynamic = null;
	public var defaultCamZoom:Float = 1.05;
	public var defaultStageZoom:Float = 1.05;
	public var songScore:Int = 0;
	public var songHits:Float = 0;
	public var misses:Float = 0;
	public var accuracy:Float = 0;
	public var ratingNum:Float = 0;
	public var comboBreaks:Float = 0;
	public var curSong:String = '';
	public var defaultDisplayCombo:Bool = true;
	public var coopMode:Bool = false;
	public var opponentMode:Bool = false;
	public var downscroll:Bool = false;
	public var paused:Bool = false;
	public var startedCountdown:Bool = false;
	public var endingSong:Bool = false;

	// 脚本可自行赋值而 PlayState 没有对应物的变量
	public var missesTxt:FlxText = null;
	public var accuracyTxt:FlxText = null;
	public var offsetTxt:FlxText = null;

	// 额外角色（CNE strumLine 多角色）
	public var extraCharacters:Array<Character> = [];
	// FlxState.members（CNE 脚本常直接遍历 members/调用 add/insert）
	public var members:Array<Dynamic> = [];

	// CNE 脚本包 facade：scripts.call(name, args) / scripts.event(name, event)
	public var scripts:Dynamic = {
		call: function(name:String, ?args:Array<Dynamic>):Dynamic return backend.cne.script.CNEScriptHost.firePlay(name, args),
		event: function(name:String, ev:Dynamic):Dynamic
		{
			backend.cne.script.CNEScriptHost.firePlay(name, [ev]);
			return ev;
		}
	};

	public function new(?real:states.PlayState)
	{
		this.real = real;
		sync();
	}

	/** 从真实 PlayState 同步字段（在每次脚本调用前/每帧调用） */
	public function sync():Void
	{
		if (real == null) return;
		boyfriend = real.boyfriend;
		dad = real.dad;
		gf = real.gf;
		camHUD = real.camHUD;
		camGame = real.camGame;
		camOther = real.camOther;
		camFollow = real.camFollow;
		scoreTxt = real.scoreTxt;
		comboGroup = real.comboGroup;
		healthBar = real.healthBar;
		iconP1 = real.iconP1;
		iconP2 = real.iconP2;
		inst = real.inst;
		vocals = real.vocals;
		defaultCamZoom = real.defaultCamZoom;
		defaultStageZoom = real.defaultStageZoom;
		songScore = real.songScore;
		songHits = real.songHits;
		misses = real.songMisses;
		comboBreaks = real.songMisses;
		accuracy = real.ratingPercent;
		ratingNum = real.songHits;
		curSong = real.songName;
		downscroll = ClientPrefs.data.downScroll;
		paused = real.paused;
		startedCountdown = @:privateAccess real.startedCountdown;
		endingSong = real.endingSong;
		members = real.members;
		// 同步相机目标（CamPosData 在 sync 时不分配）
		// 刷新 strum members（RSlice 的 strum 在 startCountdown 才生成，晚于脚本加载）
		if (strumLines != null)
		{
			for (line in strumLines.members)
			{
				if (line == null) continue;
				var src = line.type == 1 ? real.playerStrums : real.opponentStrums;
				if (src != null && src.members != null && line.members.length != src.members.length)
				{
					line.members = [];
					for (m in src.members) if (m != null) line.members.push(m);
				}
				// CNE StrumLine.vocals：每侧人声轨
				var vox:Dynamic = null;
				if (line.type == 1) vox = real.vocals != null ? real.vocals : real.opponentVocals;
				else if (line.type == 0) vox = real.opponentVocals != null ? real.opponentVocals : real.vocals;
				else vox = real.vocals != null ? real.vocals : real.opponentVocals;
				if (vox == null) vox = FlxG.sound.music;
				line.vocals = vox;
			}
		}
		// 让 CNE 脚本对 strumLine.characters 的替换（Change Character）持久同步到 RSlice 的 dad/boyfriend/gf
		if (strumLines != null)
		{
			for (line in strumLines.members)
			{
				if (line == null || line.characters == null || line.characters.length == 0) continue;
				var prim = line.characters[0];
				if (prim == null) continue;
				if (line.type == 0)
				{
					if (real.dad != prim) real.dad = prim;
				}
				else if (line.type == 1)
				{
					if (real.boyfriend != prim) real.boyfriend = prim;
				}
				else if (line.type == 2)
				{
					if (real.gf != prim) real.gf = prim;
				}
			}
			boyfriend = real.boyfriend;
			dad = real.dad;
			gf = real.gf;
		}
	}

	public function add(obj:Dynamic):Dynamic
	{
		if (real != null) return real.add(obj);
		return obj;
	}

	public function insert(pos:Int, obj:Dynamic):Dynamic
	{
		if (real != null) return real.insert(pos, obj);
		return obj;
	}

	public function remove(obj:Dynamic, ?splice:Bool = false):Dynamic
	{
		if (real != null) return real.remove(obj, splice);
		return obj;
	}

	public function openSubState(sub:Dynamic):Void
	{
		if (real != null) real.openSubState(sub);
	}

	public function closeSubState():Void
	{
		if (real != null) real.closeSubState();
	}

	public function startCountdown():Void
	{
		if (real != null) real.startCountdown();
	}

	/** CNE 脚本回调里直接传 endSong（如 VideoCutscene 结束回调）：真正结束歌曲 */
	public function endSong():Void
	{
		if (real != null)
		{
			try
			{
				backend.cne.script.CNEScriptHost.markExplicitEndSong();
				real.endSong();
			}
			catch (e:Dynamic) trace('[CNE] world.endSong 失败: ' + e);
		}
	}

	public function startSong():Void
	{
		if (real != null)
		{
			try real.cneStartSong()
			catch (e:Dynamic) trace('[CNE] world.startSong 失败: ' + e);
		}
	}

	public function getCharactersCamPos(chars:Array<Dynamic>, ?pos:FlxPoint, ignoreInvisible:Bool = true):FlxPoint
	{
		if (pos == null) pos = FlxPoint.get();
		var amount = 0;
		var sx = 0.0, sy = 0.0;
		for (c in chars)
		{
			if (c == null) continue;
			try
			{
				if (ignoreInvisible && !c.visible) continue;
				var p:Dynamic = c.getCameraPosition != null ? c.getCameraPosition() : null;
				if (p != null)
				{
					sx += p.x;
					sy += p.y;
					amount++;
				}
			}
			catch (e:Dynamic) {}
		}
		if (amount > 0)
		{
			pos.x = sx / amount;
			pos.y = sy / amount;
		}
		return pos;
	}

	public function getStrumlineCamPos(strumLine:Int, ?pos:FlxPoint, ignoreInvisible:Bool = true):FlxPoint
	{
		if (strumLines != null && strumLine >= 0 && strumLine < strumLines.members.length)
			return getCharactersCamPos(cast strumLines.members[strumLine].characters, pos, ignoreInvisible);
		return pos != null ? pos : FlxPoint.get();
	}
}
