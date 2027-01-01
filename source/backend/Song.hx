package backend;

import haxe.Json;
import haxe.io.Bytes;
import lime.utils.Assets;

import objects.Note;

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	var speed:Float;
	var offset:Float;

	var player1:String;
	var player2:String;
	var gfVersion:String;
	var stage:String;
	var format:String;

	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;
	
	@:optional var disableNoteRGB:Bool;

	@:optional var arrowSkin:String;
	@:optional var splashSkin:String;
}

typedef SwagSection =
{
	var sectionNotes:Array<Dynamic>;
	var sectionBeats:Float;
	var mustHitSection:Bool;
	@:optional var altAnim:Bool;
	@:optional var gfSection:Bool;
	@:optional var bpm:Float;
	@:optional var changeBPM:Bool;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var arrowSkin:String;
	public var splashSkin:String;
	public var gameOverChar:String;
	public var gameOverSound:String;
	public var gameOverLoop:String;
	public var gameOverEnd:String;
	public var disableNoteRGB:Bool = false;
	public var speed:Float = 1;
	public var stage:String;
	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var gfVersion:String = 'gf';
	public var format:String = 'psych_v1';

	public static function convert(songJson:Dynamic) // Convert old charts to psych_v1 format
	{
		if(songJson.gfVersion == null)
		{
			songJson.gfVersion = songJson.player3;
			if(Reflect.hasField(songJson, 'player3')) Reflect.deleteField(songJson, 'player3');
		}

		if(songJson.events == null)
		{
			songJson.events = [];
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];

				var i:Int = 0;
				var notes:Array<Dynamic> = sec.sectionNotes;
				var len:Int = notes.length;
				while(i < len)
				{
					var note:Array<Dynamic> = notes[i];
					if(note[1] < 0)
					{
						songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
						notes.remove(note);
						len = notes.length;
					}
					else i++;
				}
			}
		}

		var sectionsData:Array<SwagSection> = songJson.notes;
		if(sectionsData == null) return;

		for (section in sectionsData)
		{
			var beats:Null<Float> = cast section.sectionBeats;
			if (beats == null || Math.isNaN(beats))
			{
				section.sectionBeats = 4;
				if(Reflect.hasField(section, 'lengthInSteps')) Reflect.deleteField(section, 'lengthInSteps');
			}

			for (note in section.sectionNotes)
			{
				var gottaHitNote:Bool = (note[1] < 4) ? section.mustHitSection : !section.mustHitSection;
				note[1] = (note[1] % 4) + (gottaHitNote ? 0 : 4);

				if(note[3] != null && !Std.isOfType(note[3], String))
					note[3] = Note.defaultNoteTypes[note[3]]; //compatibility with Week 7 and 0.1-0.3 psych charts
			}
		}
	}

	public static var chartPath:String;
	public static var loadedSongName:String;
	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		if(folder == null) folder = jsonInput;
		PlayState.SONG = getChart(jsonInput, folder);
		loadedSongName = folder;
		chartPath = _lastPath;
		#if windows
		// prevent any saving errors by fixing the path on Windows (being the only OS to ever use backslashes instead of forward slashes for paths)
		chartPath = chartPath.replace('/', '\\');
		#end
		StageData.loadDirectory(PlayState.SONG);
		return PlayState.SONG;
	}

	static var _lastPath:String;
	static var codecReady:Bool = false;

	/** Inject Lime's native LZMA1 decoder once; ChartCodec stays pure Haxe. */
	public static function ensureCodec():Void
	{
		if (codecReady) return;
		codecReady = true;
		ChartCodec.lzmaDecoder = function(b:Bytes):Bytes
		{
			return lime.utils.Bytes.fromBytes(b).decompress(lime.utils.CompressionAlgorithm.LZMA);
		};
	}

	/** Read chart bytes from disk or embedded assets, decoding .mec to JSON bytes. */
	public static function readChartBytes(filePath:String):Bytes
	{
		ensureCodec();
		// Paths.getPath() returns a relative 'mods/...' or 'assets/...' path on disk;
		// Lime Assets.getBytes() needs an asset key without the 'assets/' prefix.
		var assetKey:String = filePath;
		if (assetKey.startsWith('assets/')) assetKey = assetKey.substr('assets/'.length);
		var bytes:Bytes = null;
		#if sys
		if (NativeFileSystem.exists(filePath)) bytes = sys.io.File.getBytes(filePath);
		#end
		if (bytes == null) bytes = Assets.getBytes(assetKey);
		if (bytes == null) return null;
		return ChartCodec.isPacked(bytes) ? Bytes.ofString(ChartCodec.inflateToString(bytes)) : bytes;
	}

	/** Resolve .mec before .json at the same mod/asset location, matching Meteoric. */
	public static function resolveChartPath(jsonInput:String, ?folder:String):String
	{
		// [RSlice] Parts 组合难度（song-parts / song-1+2+3）：本体谱面不存在, 用第一个 Part 作为存在性凭证
		if (PartsChart.isCombo(jsonInput))
			return PartsChart.resolveChartPath(jsonInput, folder);
		var formattedFolder:String = Paths.formatToSongPath(folder == null ? jsonInput : folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		var key:String = '$formattedFolder/$formattedSong';
		var jsonPath:String = Paths.json(key);
		var mecPath:String = jsonPath.substr(0, jsonPath.length - 5) + '.mec';
		#if MODS_ALLOWED
		if (NativeFileSystem.exists(mecPath)) return mecPath;
		#end
		if (Assets.exists(mecPath)) return mecPath;
		return jsonPath;
	}

	public static function getChart(jsonInput:String, ?folder:String):SwagSong
	{
		if(folder == null) folder = jsonInput;
		var rawData:String = null;

		// [RSlice] Parts 组合难度：流式扫描全部 Part 并合并成普通 SwagSong
		if (PartsChart.isCombo(jsonInput))
		{
			_lastPath = PartsChart.resolveChartPath(jsonInput, folder);
			return PartsChart.loadCombo(jsonInput, folder);
		}

		#if sys
		// [RSlice] CNE 模组兼容：CNE 谱面事件已在 tryLoadSong 内合并，避免误读 RSlice 的 events.json
		if (jsonInput == 'events' && backend.cne.CNECompat.isCurrentModCNE()
			&& backend.cne.CNEChart.findSongFolder(Mods.currentModDirectory, folder) != null)
		{
			_lastPath = '';
			return null;
		}

		// [RSlice] CNE 模组兼容：优先尝试 CNE 布局 songs/<song>/charts/<diff>.json (+ meta.json/events.json)
		var cneSwag:SwagSong = backend.cne.CNEChart.tryLoadSong(jsonInput, folder);
		if (cneSwag != null)
		{
			_lastPath = backend.cne.CNEChart.lastChartPath;
			return cneSwag;
		}
		#end

		_lastPath = resolveChartPath(jsonInput, folder);

		if (ChartCodec.isPackedPath(_lastPath))
		{
			var packed:Bytes = readChartBytes(_lastPath);
			if (packed == null) return null;
			return parseJSON(packed.toString(), jsonInput);
		}

		// [RSlice] 超大谱面(GB 级 JSON)走流式解析, 避免 Json.parse 构建上亿 Dynamic 导致 OOM/卡死
		#if sys
		if (GiantChart.shouldUse(_lastPath))
		{
			var giant:SwagSong = GiantChart.load(_lastPath, jsonInput);
			if (giant != null) return giant;
		}
		#end

		if(NativeFileSystem.exists(_lastPath))
			rawData = NativeFileSystem.getContent(_lastPath);


		return rawData != null ? parseJSON(rawData, jsonInput) : null;
	}

	public static function parseJSON(rawData:String, ?nameForError:String = null, ?convertTo:String = 'psych_v1'):SwagSong
	{
		var songJson:SwagSong = cast Json.parse(rawData);
		if(Reflect.hasField(songJson, 'song'))
		{
			var subSong:SwagSong = Reflect.field(songJson, 'song');
			if(subSong != null && Type.typeof(subSong) == TObject)
				songJson = subSong;
		}

		if(convertTo != null && convertTo.length > 0)
		{
			var fmt:String = songJson.format;
			if(fmt == null) fmt = songJson.format = 'unknown';

			switch(convertTo)
			{
				case 'psych_v1':
					if(!fmt.startsWith('psych_v1')) //Convert to Psych 1.0 format
					{
						trace('converting chart $nameForError with format $fmt to psych_v1 format...');
						songJson.format = 'psych_v1_convert';
						convert(songJson);
					}
			}
		}
		return songJson;
	}
}
