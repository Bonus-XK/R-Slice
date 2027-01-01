package;

import backend.crash.CrashServer;
import debug.DebugDisplay.FunkinDebugDisplay;
import mobile.backend.MobileScaleMode;
import states.InitState;
import backend.crash.Logger;
#if HSCRIPT_ALLOWED
import psychlua.HScript;
import psychlua.HScript.HScriptInfos;
#end
import openfl.display.FPS;
import objects.GameBorder;
import flixel.graphics.FlxGraphic;
import flixel.FlxGame;
import flixel.FlxState;
import haxe.io.Path;
import openfl.Assets;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.display.StageScaleMode;
import lime.app.Application;
#if (linux || mac)
import lime.graphics.Image;
#end


#if (linux && !debug)
@:cppInclude('./external/gamemode_client.h')
@:cppFileCode('#define GAMEMODE_AUTO')
#end
class Main extends Sprite
{
	public static final game = {
		width: 1280, // WINDOW width
		height: 720, // WINDOW height
		initialState: InitState, // initial game state
		zoom: -1.0, // game state bounds
		framerate: 60, // default framerate
		skipSplash: true, // if the default flixel splash screen should be skipped
		startFullscreen: false // if the game should start at fullscreen mode
	};

	public static var debugDisplay:FunkinDebugDisplay;
	public static final platform:String = #if mobile "Phones" #else "PCs" #end;
	/** [RSlice] 性能剖析开关: 仅当环境变量 RSLICE_PROFILE=1 时启用, 正常游玩零开销。 */
	public static var profileEnabled:Bool = false;

	// Game pre-flixel init code
	// ? This runs before we attempt to precache things
	public static function loadGameEarly()
	{
		states.freeplay.DebugLaunch.init();

		CrashServer.init();

		#if (linux || mac) // fix the app icon not showing up on the Linux Panel
		var icon = lime.graphics.Image.fromFile("icon.png");
		Lib.current.stage.window.setIcon(icon);
		#end

		#if TITLE_SCREEN_EASTER_EGG
		if (Date.now().getMonth() == 0 && Date.now().getDate() == 14)
			Lib.current.stage.window.title = "Friday Night Funkin': RSlice";
		#end

		// This requests file access on android (otherwise we will crash later)
		#if android
		StorageUtil.requestPermissions();
		#end

		//? iOS seems to be crasing on this line... 
		#if android
		Sys.setCwd(StorageUtil.getStorageDirectory());
		#end

		#if mobile
		extension.haptics.Haptic.initialize();
		#end
		#if sys

		//cpp.vm.Gc.setTargetFreeSpacePercentage(30);
		Logger.startLogging();
		trace("CWD IS " + StorageUtil.getStorageDirectory());
		#end
		backend.CrashHandler.init();
		trace("Crash handler is up!");

		// This initialises mods
		try
		{
			trace("Pushing global mods");
			#if LUA_ALLOWED
			Mods.pushGlobalMods();
			#end
			trace("Pushing top mod");
			Mods.loadTopMod();
		}
		catch (x:Exception)
			trace("Something went wrong with mod code: " + x.message);

		#if hxvlc
		trace("Starting hxvlc..");
		// Passing custom args replaces hxvlc's defaultArgs(), which contain
		// --no-plugins-scan / --reset-plugins-cache. Let defaultArgs() handle it
		// (it already includes --no-lua) so a valid plugins.dat is reused instead
		// of rescanning ~230 dylibs with 224 'stale plugins cache' errors on every boot.
		hxvlc.util.Handle.init();
		#end
	}

	// You can pretty much ignore everything from here on - your code should go in your states.

	public static function main():Void
	{
		Lib.current.addChild(new Main());
	}

	public function new()
	{
		super();
		if (stage != null)
		{
			init();
		}
		else
		{
			addEventListener(Event.ADDED_TO_STAGE, init);
		}

		trace("Main done it's code");
	}

	private function init(?E:Event):Void
	{
		if (hasEventListener(Event.ADDED_TO_STAGE))
		{
			removeEventListener(Event.ADDED_TO_STAGE, init);
		}

		setupGame();
	}



	private function setupGame():Void
	{

		trace(backend.Native.buildSystemInfo());
		#if HXCPP_TRACY
		trace("Starting tracy");
		cpp.vm.tracy.TracyProfiler.messageAppInfo(backend.Native.buildSystemInfo());
		cpp.vm.tracy.TracyProfiler.setThreadName("main");
		#end

		trace("Starting game setup");
		#if (openfl <= "9.2.0")
		var stageWidth:Int = Lib.current.stage.stageWidth;
		var stageHeight:Int = Lib.current.stage.stageHeight;
		if (game.zoom == -1.0)
		{
			var ratioX:Float = stageWidth / game.width;
			var ratioY:Float = stageHeight / game.height;
			game.zoom = Math.min(ratioX, ratioY);
			game.width = Math.ceil(stageWidth / game.zoom);
			game.height = Math.ceil(stageHeight / game.zoom);
		}
		#else
		if (game.zoom == -1.0)
			game.zoom = 1.0;
		#end

		trace("Initializing save .sol");
		FlxG.save.bind('funkin', CoolUtil.getSavePath(), (rawSave, error) ->
		{
			#if sys
			trace("Couldn't load main save. Attempting to extract");
			try
			{
				var badSave = File.write(StorageUtil.getStorageDirectory() + "/funkin.sol.bad");
				badSave.writeString(rawSave);
				badSave.close();
				trace("Extracted bad save to funkin.sol.bad. Creating new save..");
			}
			catch (x)
			{
				trace(x);
				trace("Failed to backup. Discarding..");
			}
			return
			{
			};
			#end
		});

		CrashServer.setupInstanceId();

		trace("Loading scores..");
		Highscore.load();

		#if HSCRIPT_ALLOWED
		trace("Hooking up the Iris log functions");
		HScript.warn = function(x, ?pos:haxe.PosInfos)
		{
			HScript.logLevel("WARN", x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null)
				newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '') + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true)
			{
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true)
			{
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug('WARNING: $msgInfo', FlxColor.YELLOW);
		}
		HScript.error = function(x, ?pos:haxe.PosInfos)
		{
			HScript.logLevel("ERROR", x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null)
				newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '') + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true)
			{
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true)
			{
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug('ERROR: $msgInfo', FlxColor.RED);
		}
		HScript.fatal = function(x, ?pos:haxe.PosInfos)
		{
			HScript.logLevel("FATAL", x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null)
				newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '') + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true)
			{
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true)
			{
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug('FATAL: $msgInfo', 0xFFBB0000);
		}
		#end

		#if LUA_ALLOWED
		trace("Hooking up Lua");
		Lua.set_callbacks_function(cpp.Callable.fromStaticFunction(psychlua.CallbackHandler.call));
		#end

		trace("Loading controls");
		Controls.instance = new Controls();
		ClientPrefs.loadDefaultKeys();
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end


		trace("Loading game objest...");
		var gameObject = new FlxGame(game.width, game.height, game.initialState, #if (flixel < "5.0.0") game.zoom, #end game.framerate, game.framerate,
			game.skipSplash, game.startFullscreen);
		// FlxG.game._customSoundTray wants just the class, it calls new from
		// create() in there, which gets called when it's added to stage
		// which is why it needs to be added before addChild(game) here
		@:privateAccess
		gameObject._customSoundTray = objects.FunkinSoundTray;

		addChild(gameObject);

		trace("Finishing up..");
		debugDisplay = new FunkinDebugDisplay(10, 10, 0xFFFFFF);
		#if mobile
		FlxG.game.addChild(debugDisplay);
		#else
		#if !debug
		// var border = new GameBorder();
		// addChild(border);
		// Lib.current.stage.window.onResize.add(border.updateGameSize);
		#end
		addChild(debugDisplay);
		#end
		Lib.current.stage.align = "tl";
		Lib.current.stage.scaleMode = StageScaleMode.NO_SCALE;

		if (debugDisplay != null)
		{
			debugDisplay.visible = ClientPrefs.data.showFPSOpacity != 0;
			debugDisplay.backgroundOpacity = ClientPrefs.data.showFPSOpacity;
			debugDisplay.isAdvanced = ClientPrefs.data.fpsRework;
		}

		#if (debug)
		flixel.addons.studio.FlxStudio.create();
		#end

		#if html5
		FlxG.autoPause = false;
		FlxG.mouse.visible = false;
		#end

		FlxG.fixedTimestep = false;
		FlxG.game.focusLostFramerate = #if mobile 30 #else 60 #end;
		#if web
		FlxG.keys.preventDefaultKeys.push(TAB);
		#else
		FlxG.keys.preventDefaultKeys = [TAB];
		#end

		#if DISCORD_ALLOWED
		DiscordClient.prepare();
		#end

		#if mobile
		#if android FlxG.android.preventDefaultKeys = [BACK]; #end
		lime.system.System.allowScreenTimeout = ClientPrefs.data.screensaver;
		//Application.current.window.vsync = ClientPrefs.data.vsync;
		#end

		// shader coords fix
		FlxG.signals.gameResized.add(function(w, h)
		{
			if (FlxG.cameras != null)
			{
				for (cam in FlxG.cameras.list)
				{
					if (cam != null && cam.filters != null)
						resetSpriteCache(cam.flashSprite);
				}
			}

			if (FlxG.game != null)
				resetSpriteCache(FlxG.game);
		});

		#if sys
		if (Sys.getEnv("RSLICE_TEST_MAXIMIZED") == "1")
		{
			try
			{
				FlxG.stage.window.maximized = true;
			}
			catch (e:Dynamic) {}
		}
		if (Sys.getEnv("RSLICE_TEST_SHOT") != null && Sys.getEnv("RSLICE_TEST_SHOT") != "")
		{
			// 临时自检: 运行 N 秒后用游戏内 readPixels 截图(不依赖系统录屏权限)
			var shotDelay:Float = Std.parseFloat(Sys.getEnv("RSLICE_TEST_SHOT"));
			if (shotDelay > 0)
			{
				var shotStart:Float = backend.HRTime.seconds();
				var shotDone:Bool = false;
				FlxG.signals.postUpdate.add(function()
				{
					if (shotDone) return;
					if (backend.HRTime.seconds() - shotStart >= shotDelay)
					{
						shotDone = true;
						try
						{
							if (backend.ScreenshotPlugin.instance != null)
							{
								backend.ScreenshotPlugin.instance.capture();
								Sys.println("TEST_SHOT: captured");
							}
							else Sys.println("TEST_SHOT: no instance");
						}
						catch (e:Dynamic) Sys.println("TEST_SHOT err: " + e);
					}
				});
			}
		}
		// [RSlice uncap] 可选的真实逻辑帧率日志: 仅当环境变量 RSLICE_FPS_LOG=1 时启用。
		// 用墙钟统计 FlxG.signals.postUpdate 触发次数,不受 DebugDisplay 环形缓冲容量影响。
		if (Sys.getEnv("RSLICE_FPS_LOG") == "1")
		{
			var frames:Int = 0;
			var winStart:Float = backend.HRTime.seconds();
			var lastT:Float = winStart;
			var worst:Float = 0;
			FlxG.signals.postUpdate.add(function()
			{
				var now = backend.HRTime.seconds();
				var d = now - lastT;
				lastT = now;
				if (d > worst) worst = d;
				frames++;
				var elapsed = now - winStart;
				if (elapsed >= 2.0)
				{
					Sys.println("FPS_LOG: fps=" + Math.round(frames / elapsed) + " worst=" + Math.round(worst * 1000) + "ms");
					worst = 0;
					frames = 0;
					winStart = now;
				}
			});
		}
		// [RSlice] 可选帧耗时剖析: RSLICE_PROFILE=1 时每 2 秒输出 update/draw/渲染/等待耗时。
		if (Sys.getEnv("RSLICE_PROFILE") == "1")
		{
			profileEnabled = true;
			#if LUA_ALLOWED
			psychlua.CallbackHandler.profOn = true;
			#end
			var frames:Int = 0;
			var accUpd:Float = 0;
			var accDraw:Float = 0;
			var accRender:Float = 0;
			var accFlip:Float = 0;
			var accLimeUpd:Float = 0;
			var wUpd:Float = 0;
			var wDraw:Float = 0;
			var wRender:Float = 0;
			var wFlip:Float = 0;
			var wLimeUpd:Float = 0;
			var tUpd:Float = 0;
			var tDraw:Float = 0;
			var tPostDraw:Float = 0;
			var tPrevRenderEnd:Float = 0;
			var tLimeUpd:Float = 0;
			var winStart:Float = backend.HRTime.seconds();
			try
			{
				FlxG.stage.application.onUpdate.add(function(_)
				{
					var n = backend.HRTime.seconds();
					if (tPrevRenderEnd > 0)
					{
						var d = n - tPrevRenderEnd;
						accFlip += d;
						if (d > wFlip) wFlip = d;
					}
					tLimeUpd = n;
				});
			}
			catch (e:Dynamic) {}
			FlxG.signals.preUpdate.add(function()
			{
				tUpd = backend.HRTime.seconds();
				if (tLimeUpd > 0)
				{
					var d = tUpd - tLimeUpd;
					accLimeUpd += d;
					if (d > wLimeUpd) wLimeUpd = d;
				}
			});
			FlxG.signals.postUpdate.add(function()
			{
				var n = backend.HRTime.seconds();
				var d = n - tUpd;
				accUpd += d;
				if (d > wUpd) wUpd = d;
				tUpd = n;
			});
			FlxG.signals.preDraw.add(function()
			{
				tDraw = backend.HRTime.seconds();
			});
			FlxG.signals.postDraw.add(function()
			{
				var n = backend.HRTime.seconds();
				var d = n - tDraw;
				accDraw += d;
				if (d > wDraw) wDraw = d;
				tPostDraw = n;
			});
			// lime 窗口 onRender 在 OpenFL Stage 完成 ENTER_FRAME 与 GL 渲染/交换之后触发
			try
			{
				FlxG.stage.application.window.onRender.add(function(_)
				{
					var n = backend.HRTime.seconds();
					if (tPostDraw > 0)
					{
						var d = n - tPostDraw;
						accRender += d;
						if (d > wRender) wRender = d;
					}
					tPrevRenderEnd = n;
					frames++;
					var elapsed:Float = n - winStart;
					if (elapsed >= 2.0)
					{
						var w = FlxG.stage.window;
						Sys.println("PROF: fps=" + Math.round(frames / elapsed)
							+ " upd=" + (accUpd * 1000.0 / frames) + "ms draw=" + (accDraw * 1000.0 / frames)
							+ "ms render=" + (accRender * 1000.0 / frames)
							+ "ms flip=" + (accFlip * 1000.0 / frames) + "ms onupd=" + (accLimeUpd * 1000.0 / frames) + "ms"
							+ " | worst upd=" + (wUpd * 1000.0) + " draw=" + (wDraw * 1000.0) + " render=" + (wRender * 1000.0)
							+ " flip=" + (wFlip * 1000.0) + " onupd=" + (wLimeUpd * 1000.0) + "ms"
							+ " | win=" + w.width + "x" + w.height + "@" + w.scale + " stage=" + FlxG.stage.stageWidth + "x" + FlxG.stage.stageHeight
							+ " flx=" + FlxG.width + "x" + FlxG.height + " max=" + w.maximized + " fs=" + w.fullscreen);
						#if LUA_ALLOWED
						try
						{
							var f:Float = frames;
							var parts:Array<String> = [];
							for (k => v in psychlua.CallbackHandler.profByFunc)
							{
								parts.push(k + "=" + (Math.round(v * 1e6 / f) / 1000) + "ms x" + psychlua.CallbackHandler.profCountByFunc.get(k));
							}
							var pparts:Array<String> = [];
							for (k => v in psychlua.FunkinLua.profPcallByFunc)
							{
								pparts.push(k + "=" + (Math.round(v * 1e6 / f) / 1000) + "ms x" + psychlua.FunkinLua.profPcallCountByFunc.get(k));
							}
							var st = " set=" + psychlua.LuaUtils.fastSetHits + "/" + psychlua.LuaUtils.fastSetCalls
								+ " get=" + psychlua.LuaUtils.fastGetHits + "/" + psychlua.LuaUtils.fastGetCalls
								+ " objMiss=" + psychlua.LuaUtils.fastObjMisses + "/" + psychlua.LuaUtils.fastObjCalls
								+ " twnHit=" + psychlua.LuaUtils.tweenSigHits + "/" + psychlua.LuaUtils.tweenSigCalls;
							Sys.println("LUAPROF: cb=" + (psychlua.CallbackHandler.profTime * 1000.0 / f) + "ms/frame n=" + psychlua.CallbackHandler.profCalls
								+ " pcall=" + (psychlua.FunkinLua.profPcallTime * 1000.0 / f) + "ms/frame n=" + psychlua.FunkinLua.profPcallCalls
								+ " | cb[" + parts.join(", ") + "] pcall[" + pparts.join(", ") + "]" + st);
							psychlua.CallbackHandler.profTime = 0;
							psychlua.CallbackHandler.profCalls = 0;
							psychlua.CallbackHandler.profByFunc = new Map<String, Float>();
							psychlua.CallbackHandler.profCountByFunc = new Map<String, Int>();
							psychlua.FunkinLua.profPcallTime = 0;
							psychlua.FunkinLua.profPcallCalls = 0;
							psychlua.FunkinLua.profPcallByFunc = new Map<String, Float>();
							psychlua.FunkinLua.profPcallCountByFunc = new Map<String, Int>();
							psychlua.LuaUtils.fastSetCalls = 0;
							psychlua.LuaUtils.fastSetHits = 0;
							psychlua.LuaUtils.fastGetCalls = 0;
							psychlua.LuaUtils.fastGetHits = 0;
							psychlua.LuaUtils.fastObjCalls = 0;
							psychlua.LuaUtils.fastObjMisses = 0;
							psychlua.LuaUtils.tweenSigCalls = 0;
							psychlua.LuaUtils.tweenSigHits = 0;
						}
						catch (e:Dynamic) { Sys.println("LUAPROF ERR: " + e); }
						#end
						frames = 0; accUpd = 0; accDraw = 0; accRender = 0; accFlip = 0; accLimeUpd = 0;
						wUpd = 0; wDraw = 0; wRender = 0; wFlip = 0; wLimeUpd = 0; winStart = n;
					}
				});
			}
			catch (e:Dynamic)
			{
				Sys.println("PROF: onRender hook failed: " + e);
			}
		}
		#end
	}

	static function resetSpriteCache(sprite:Sprite):Void
	{
		@:privateAccess {
			sprite.__cacheBitmap = null;
			sprite.__cacheBitmapData = null;
		}
	}
}
