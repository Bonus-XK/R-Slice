package backend.cne.script;

/**
 * CNE 脚本默认全局变量（对应 Script.getDefaultVariables）。
 */
class CNEDefaultVars
{
	/** 引用所有 funkin.* shim 类，防止 hxcpp DCE 裁剪导致脚本 import/静态访问得到 null */
	public static var shimRefs:Array<Dynamic> = [
		funkin.backend.utils.DiscordUtil, funkin.backend.utils.WindowUtils, funkin.backend.utils.NativeAPI,
		funkin.backend.system.framerate.Framerate, funkin.backend.system.modules.FunkinCache,
		funkin.backend.system.Controls, funkin.backend.scripting.ModState, funkin.backend.scripting.ModSubState,
		funkin.backend.chart.Chart, funkin.game.cutscenes.VideoCutscene, funkin.backend.shaders.CustomShader,
		funkin.menus.TitleState, funkin.menus.MainMenuState, funkin.menus.FreeplayState, funkin.menus.StoryMenuState,
		funkin.menus.PauseSubState, funkin.menus.ModSwitchMenu,
		funkin.backend.scripting.events.CancellableEvent, funkin.backend.scripting.events.EventGameEvent,
		funkin.backend.scripting.events.NoteCreationEvent, funkin.backend.scripting.events.StrumCreationEvent,
		funkin.backend.scripting.events.NoteHitEvent, funkin.backend.scripting.events.NoteMissEvent,
		funkin.backend.scripting.events.CountdownEvent, funkin.backend.scripting.events.StateEvent
		#if !linux
		, hxvlc.flixel.FlxVideo, hxvlc.flixel.FlxVideoSprite
		#end
	];

	public static function apply(s:CNEScript, ?parent:Dynamic):Void
	{
		if (parent != null) s.setParent(parent);
		var v:Dynamic = s.interp.variables;
		function set(n:String, val:Dynamic) v.set(n, val);

		set('Std', Std);
		set('Math', Math);
		set('Reflect', Reflect);
		set('StringTools', Type.resolveClass('StringTools'));
		set('Json', haxe.Json);
		set('Assets', openfl.utils.Assets);
		set('Application', lime.app.Application);
		set('Main', Main);
		set('window', lime.app.Application.current != null ? lime.app.Application.current.window : null);
		set('state', FlxG.state);

		// Flixel
		set('FlxG', flixel.FlxG);
		set('FlxSprite', flixel.FlxSprite);
		set('FlxBasic', flixel.FlxBasic);
		set('FlxCamera', flixel.FlxCamera);
		set('FlxEase', flixel.tweens.FlxEase);
		set('FlxTween', flixel.tweens.FlxTween);
		set('FlxSound', flixel.sound.FlxSound);
		set('FlxAssets', flixel.system.FlxAssets);
		set('FlxMath', flixel.math.FlxMath);
		set('FlxGroup', flixel.group.FlxGroup);
		set('FlxTypedGroup', flixel.group.FlxGroup.FlxTypedGroup);
		set('FlxSpriteGroup', flixel.group.FlxSpriteGroup);
		set('FlxTypeText', flixel.addons.text.FlxTypeText);
		set('FlxText', flixel.text.FlxText);
		set('FlxTimer', flixel.util.FlxTimer);
		set('FlxPoint', hscript.Tools.getClass('flixel.math.FlxPoint'));
		set('FlxAxes', hscript.Tools.getClass('flixel.util.FlxAxes'));
		set('FlxColor', hscript.Tools.getClass('flixel.util.FlxColor'));

		// CNE 引擎相关变量
		set('engine', {commit: '', hash: '', build: 2675, name: 'Codename Engine'});
		set('ModState', funkin.backend.scripting.ModState);
		set('ModSubState', funkin.backend.scripting.ModSubState);
		set('PlayState', CNEPlayStateShim);
		set('GameOverSubstate', substates.GameOverSubstate);
		set('HealthIcon', objects.HealthIcon);
		set('HudCamera', backend.PsychCamera);
		set('Note', objects.Note);
		set('Strum', objects.StrumNote);
		set('StrumLine', backend.cne.script.CNEWorld.CNEStrumLine);
		set('Character', objects.Character);
		set('Boyfriend', objects.Character);
		set('PauseSubstate', substates.PauseSubState);
		set('PauseSubState', substates.PauseSubState);
		set('FreeplayState', states.FreeplayState);
		set('MainMenuState', states.ui.MainMenuState);
		set('StoryMenuState', states.ui.StoryMenuState);
		set('TitleState', states.ui.title.TitleState);
		set('Options', CNEOptions);
		set('Paths', backend.Paths);
		set('Conductor', backend.Conductor);
		set('FunkinShader', funkin.backend.shaders.CustomShader);
		set('CustomShader', funkin.backend.shaders.CustomShader);
		set('FunkinText', flixel.text.FlxText);
		set('FunkinSprite', objects.FunkinSprite);
		set('Alphabet', objects.Alphabet);
		set('CoolUtil', backend.CoolUtil);
		set('Framerate', funkin.backend.system.framerate.Framerate);
		set('Options_colorHealthBar_unused', null);
		set('__cneResolveGroup', backend.cne.script.CNEScriptHost.resolveGroup);
		set('__cneAddShader', backend.cne.script.CNEScriptHost.addShader);
		set('__cneRemoveShader', backend.cne.script.CNEScriptHost.removeShader);
		set('songList', {songs: []});
		set('disableScript', function() s.active = false);
		set('__script__', s);
		set('Functions', null);
	}
}
