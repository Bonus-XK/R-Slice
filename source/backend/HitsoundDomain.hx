package backend;

import openfl.media.Sound;

/** Local punch sounds. Explicit per-note sounds stay on their original path. */
class HitsoundDomain
{
	public static inline var DEFAULT_KEY:String = 'hitsound';
	static var cache:Map<String, Sound> = [];

	/** Standard save root, not the application's working directory. */
	public static function directory():String
	{
		#if sys
		return lime.system.System.applicationStorageDirectory + CoolUtil.getSavePath() + '/hitsounds';
		#else
		return '';
		#end
	}

	public static function isCustom(key:String):Bool
	{
		return key != null && key.length > 0 && key != DEFAULT_KEY;
	}

	/** Take basenames, not UI text, and never accept an extension or path. */
	static function safeKey(name:String):Bool
	{
		if (name == null || name.length == 0 || name == DEFAULT_KEY) return false;
		if (name == '.' || name == '..') return false;
		for (i in 0...name.length)
		{
			var code = name.charCodeAt(i);
			if (code < 32 || '/\\:*?"<>|'.indexOf(name.charAt(i)) >= 0) return false;
		}
		return true;
	}

	/** Native build advertises WAV/Ogg via its audio loader. Keep MP3 for decoders that support it. */
	static inline function supported(ext:String):Bool
	{
		return ext == 'ogg' || ext == 'wav' || ext == 'mp3';
	}

	/** Discover real local audio; only the selected key is decoded. */
	public static function discover():Array<String>
	{
		#if sys
		var root = directory();
		try {
			if (!sys.FileSystem.isDirectory(root)) return [];
			// Leave extension interpretation to the resource loader; never read full audio here.
			var result = [];
			for (file in sys.FileSystem.readDirectory(root))
			{
				var dot = file.lastIndexOf('.');
				if (dot < 1) continue;
				var ext = file.substr(dot + 1).toLowerCase();
				if (!supported(ext)) continue;
				var key = file.substr(0, dot);
				if (!safeKey(key) || result.indexOf(key) >= 0) continue;
				if (!isReadableFile(root + '/' + file)) continue;
				// A key chooses the first supported format, so list it only if it would resolve.
				if (file == key + '.' + ext && fileFor(key, root) != root + '/' + file) continue;
				result.push(key);
			}
			result.sort(function(a, b) return a < b ? -1 : a > b ? 1 : 0);
			return result;
		} catch (_:Dynamic) {} // unreadable directory or entry: retain previously valid choices
		#end
		return [];
	}

	static function isReadableFile(path:String):Bool
	{
		#if !sys
		return false;
		#else
		try {
			if (!sys.FileSystem.isDirectory(path) && sys.FileSystem.exists(path))
			{
				if (sys.FileSystem.stat(path).size <= 0) return false;
				var input = sys.io.File.read(path);
				var magic = input.read(1);
				input.close();
				// Unsupported extensions are not offered, even if a decoder could parse them.
				return magic.length > 0;
			}
		} catch (_:Dynamic) {} // a directory/entry can disappear while being discovered
		return false;
		#end
	}

	/** Prefer one stable file if both .ogg and .wav exist for a key. */
	static function fileFor(key:String, root:String):String
	{
		if (!safeKey(key)) return null;
		for (ext in ['ogg', 'wav', 'mp3'])
		{
			var file = root + '/' + key + '.' + ext;
			if (isReadableFile(file)) return file;
		}
		return null;
	}

	/** Only called by the volume setting and its preview; keep zero-volume previews silent. */
	public static function preview(volume:Float):Void
	{
		if (volume <= 0) return;
		var key = ClientPrefs.data.hitsoundName;
		var clip = soundFor(key);
		// A removed clip should sound like the default, not break the volume slider.
		FlxG.sound.play(clip != null ? clip : Paths.sound(DEFAULT_KEY), volume);
	}

	/** Decode once per clip; failed/missing files silently leave the default enabled. */
	public static function soundForDefault(key:String):Sound
	{
		var fallback = Paths.sound(DEFAULT_KEY);
		if (!isCustom(key)) return fallback;
		#if sys
		var selected = soundFor(key);
		if (selected != null) return selected;
		#end
		return fallback;
	}

	public static function soundFor(key:String):Sound
	{
		#if sys
		if (isCustom(key) && cache.exists(key)) return cache.get(key);
		var file = fileFor(key, directory());
		if (file == null) return null;
		try {
			// Some compiled decoders return a shell Sound for an unsupported suffix. Require decoded audio.
			var decoded = Sound.fromFile(file);
			// Keep the comparison in Float: 0x80000000 becomes Int32_MIN in hxcpp and would always fail.
			if (decoded != null && decoded.length > 0 && decoded.length <= 2147483000) {
				cache.set(key, decoded);
				return decoded;
			}
		} catch (_:Dynamic) {} // file may have become unreadable since discovery
		#end
		return null;
	}

	/** The dispatcher checks volume and disabled state before reaching this. */
	public static function soundForNote(key:String):Sound
	{
		if (key == DEFAULT_KEY) return soundForDefault(ClientPrefs.data.hitsoundName);
		return Paths.sound(key);
	}

	public static function clearCache():Void
{
		cache = [];
	}
}
