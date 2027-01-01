package options;

import flixel.system.scaleModes.RatioScaleMode;
import mobile.backend.MobileScaleMode;
import objects.Character;
import options.Option;

class GraphicsSettingsSubState extends BaseOptionsMenu
{
	var antialiasingOption:Int;
	var boyfriend:Character = null;
	public function new()
	{
		title = Language.getPhrase('graphics_menu', 'Graphics Settings');
		rpcTitle = 'Graphics Settings Menu'; //for Discord Rich Presence
		navDesc = Language.getPhrase('navdesc_GraphicsSettingsSubState', 'Resolution, framerate and performance options');

		boyfriend = new Character(840, 170, 'bf', true);
		boyfriend.setGraphicSize(Std.int(boyfriend.width * 0.75));
		boyfriend.updateHitbox();
		boyfriend.dance();
		boyfriend.animation.finishCallback = function (name:String) boyfriend.dance();
		boyfriend.visible = false;

		//I'd suggest using "Low Quality" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Low Quality', //Name
			'If checked, disables some background details,\ndecreases loading times and improves performance.', //Description
			'lowQuality', //Save data variable name
			BOOL); //Variable type
		addOption(option);

		var option:Option = new Option('Anti-Aliasing',
			'If unchecked, disables anti-aliasing, increases performance\nat the cost of sharper visuals.',
			'antialiasing',
			BOOL);
		option.onChange = onChangeAntiAliasing; //Changing onChange is only needed if you want to make a special interaction after it changes the value
		addOption(option);
		antialiasingOption = optionsArray.length-1;

		var option:Option = new Option('Shaders', //Name
			"If unchecked, disables shaders.\nIt's used for some visual effects, and also CPU intensive for weaker " + Main.platform + ").", //Description
			'shaders',
			BOOL);
		addOption(option);

		var option:Option = new Option('GPU Caching', //Name
			"If checked, allows the GPU to be used for caching textures, decreasing RAM usage.\nDon't turn this on if you have a shitty Graphics Card.", //Description
			'cacheOnGPU',
			BOOL);
		addOption(option);

		option = new Option('Wide Screen Mode',
			'If checked, The game will stetch to fill your whole screen. (WARNING: Can result in bad visuals & break some mods that resizes the game/cameras)',
			'wideScreen', BOOL);
		option.onChange = () -> MobileScaleMode.enabled = ClientPrefs.data.wideScreen;
		addOption(option);

		var option:Option = new Option('Pre-Render Notes',
			'Warm note arrow atlases into cache before countdown so dense bursts do not decode textures on first hit.',
			'preRenderNotes', BOOL);
		addOption(option);

		option = new Option('Background Scale',
			'Downscale very large background images (>= 2048px) by this factor to reduce VRAM. 100% = original.',
			'backgroundScale', FLOAT);
		option.minValue = 0.25;
		option.maxValue = 1.0;
		option.changeValue = 0.05;
		option.decimals = 2;
		option.displayFormat = '%v';
		addOption(option);

		#if !html5 //Apparently other framerates isn't correctly supported on Browser? Probably it has some V-Sync shit enabled by default, idk
		var option:Option = new Option('Framerate',
			"Maximum FPS when the framerate cap is on. Turn on 'Uncap Framerate' to remove the limit entirely.",
			'framerate',
			INT);
		addOption(option);

		final refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
		option.minValue = 30;
		option.maxValue = 100000;
		option.defaultValue = Std.int(FlxMath.bound(refreshRate, option.minValue, option.maxValue));
		option.displayFormat = '%v FPS';
		option.onChange = onChangeFramerate;
		#end

		#if desktop
		var option:Option = new Option('Uncap Framerate',
			"If checked, removes the FPS limit and runs as fast as your hardware allows.\nHigher FPS = more CPU/GPU usage and heat.",
			'uncapFramerate',
			BOOL);
		option.onChange = onChangeUncapFramerate;
		addOption(option);

		var option:Option = new Option('High-DPI Render',
			"If checked, renders at native Retina/HiDPI resolution (sharper, but ~4x heavier fill/present cost).\nUncheck for 1x performance mode: slightly softer image, much higher FPS, especially when the window is maximized or while recording.\nRequires a restart.",
			'highDPIRender',
			BOOL);
		option.onChange = ClientPrefs.applyHighDPIRenderMode;
		addOption(option);
		#end

		super();
		insert(1, boyfriend);
	}

	function onChangeAntiAliasing()
	{
		for (sprite in members)
		{
			var sprite:FlxSprite = cast sprite;
			if(sprite != null && (sprite is FlxSprite) && !(sprite is FlxText)) {
				sprite.antialiasing = ClientPrefs.data.antialiasing;
			}
		}
	}

	function onChangeFramerate()
	{
		ClientPrefs.applyFramerate();
	}

	#if desktop
	function onChangeUncapFramerate()
	{
		ClientPrefs.applyFramerate();
		updateTextFrom(getOptionByVariable('framerate'));
	}

	function getOptionByVariable(variable:String):Option
	{
		for (option in optionsArray)
			if (option.variable == variable)
				return option;
		return null;
	}
	#end

	override function changeSelection(change:Float,usePrecision:Bool = false) 
	{
		super.changeSelection(change,usePrecision);
		boyfriend.visible = (antialiasingOption == curSelected);
	}
}
