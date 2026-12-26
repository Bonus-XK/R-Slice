package options;

import flixel.util.FlxColor;
import states.freeplay.DesignTokens;

class InterfaceSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Interface';
		rpcTitle = 'Interface Settings Menu';
		navDesc = 'Theme, score bar format, watermarks, FPS and popups';

		var themeOption:Option = new Option('Theme Color',
			'UI accent color palette used by menus, selection highlights and title themes. Applies immediately.',
			'themeIndex', INT);
		themeOption.minValue = 0;
		themeOption.maxValue = DesignTokens.THEME_COUNT - 1;
		themeOption.displayLabels = ['Cyan (default)', 'Blue', 'Purple', 'Magenta', 'Orange', 'Gold', 'Green', 'Teal', 'Red', 'Pink'];
		themeOption.changeValue = 1;
		themeOption.onChange = function() {
			var idx:Int = Std.int(themeOption.getValue());
			DesignTokens.applyTheme(idx, false, true);
			themeOption.setValue(idx);
			updateTextFrom(themeOption);
			if (bg != null) bg.color = DesignTokens.primary;
			if (navAccent != null) navAccent.color = DesignTokens.primary;
		};
		addOption(themeOption);

		var option:Option = new Option('Score Bar Format',
			'Custom Score text template. Variables: {score} {misses} {rank} {accuracy} {nps} {maxnps} {fc} {combo} {health}\nSwitch to Custom Format below to activate.',
			'scoreTxtFormat', STRING, [ClientPrefs.data.scoreTxtFormat,
				'Score: {score} | Misses: {misses} | {accuracy}% | {fc}',
				'Score: {score} | {fc} | {accuracy}% | NPS {nps}',
				'{score} | Miss {misses} | Combo {combo} | HP {health}']);
		option.onChange = function() {
			if (ClientPrefs.data.scoreBarStyle != 'Custom')
			{
				ClientPrefs.data.scoreBarStyle = 'Custom';
				var sb = getOptionByVar('scoreBarStyle');
				if (sb != null) { sb.curOption = sb.options.indexOf('Custom'); updateTextFrom(sb); }
			}
		};
		addOption(option);

		option = new Option('Score Bar Style',
			'Default: classic single line from engine language file.\nCustom: uses Score Bar Format template above with live variables.',
			'scoreBarStyle', STRING, ['Default', 'Custom']);
		addOption(option);

		option = new Option('Show NPS',
			'Show notes per second (rolling 1s window, non-sustain hits) and session peak next to score text.',
			'showNPS', BOOL);
		addOption(option);

		option = new Option('Judgement Counter',
			'Show a live tally on the right side (Sick / Good / Bad / Shit / Misses).',
			'showJudgementCounter', BOOL);
		addOption(option);

		option = new Option('Time Bar Color Mode',
			'Default: engine time bar color. Opponent: tint the time bar fill with the opponent icon color.',
			'timeBarColorMode', STRING, ['Default', 'Opponent']);
		option.onChange = function() {
			if (ClientPrefs.data.timeBarColorMode == 'Opponent') ClientPrefs.data.newTimeBarStyle = false;
		};
		addOption(option);

		option = new Option('New Time Bar Style',
			'Use a dark rounded backing box behind the time bar (works best with Default Time Bar Color).',
			'newTimeBarStyle', BOOL);
		option.onChange = function() {
			if (ClientPrefs.data.newTimeBarStyle) ClientPrefs.data.timeBarColorMode = 'Default';
		};
		addOption(option);

		option = new Option('Icon Bop Style',
			'Health icon beat motion style:\nDefault = classic 1.2x pulse; none = still; pulse / alternate / nod / hop / squash / ke.',
			'iconBopStyle', STRING, ['default', 'none', 'pulse', 'alternate', 'nod', 'hop', 'squash', 'ke']);
		addOption(option);

		option = new Option('Popup Style',
			'Rating & combo popup motion:\nclassic = throw upward with gravity (default)\npop = elastic pop\nslide = slide up\nfade = fade in/out in place',
			'popupStyle', STRING, backend.PopupAnim.CHOICES);
		addOption(option);

		option = new Option('Popup Duration',
			'Popup duration multiplier for non-classic popup styles (1.0 = standard ~0.35s).',
			'popupDuration', FLOAT);
		option.scrollSpeed = 1.2;
		option.decimals = 2;
		option.changeValue = 0.05;
		option.minValue = 0.5;
		option.maxValue = 2.0;
		addOption(option);

		option = new Option('Time Text Inline',
			'Place the time text inside the right end of the time bar (14px).',
			'timeTxtInline', BOOL);
		addOption(option);

		option = new Option('Botplay Pill',
			'Display a compact non-breathing AUTOPILOT badge instead of the pulsing Botplay label.',
			'botplayPill', BOOL);
		addOption(option);

		option = new Option('Icon Drop Shadow',
			'Add a static drop shadow behind the health bar icons for readability.',
			'iconShadow', BOOL);
		option.onChange = applyIconShadow;
		addOption(option);

		option = new Option('FPS In Title Bar',
			'Show live FPS and memory in the OS window title bar instead of on screen. Applies immediately.',
			'fpsInTitleBar', BOOL);
		option.onChange = applyFpsTitleMode;
		addOption(option);

		option = new Option('FPS Counter Color',
			'Color of the FPS counter text (and window title FPS text stays white).',
			'fpsColor', STRING, ['default', 'white', 'green', 'cyan', 'blue', 'red', 'yellow', 'rainbow']);
		option.onChange = applyFpsColor;
		addOption(option);

		option = new Option('Show Scroll Speed in FPS',
			'Append current song scroll speed to the FPS counter overlay (or window title).',
			'showScrollSpeed', BOOL);
		addOption(option);

		option = new Option('Rating Popups',
			'Show the rating sprite (Sick/Good...) on hit. Scoring is unaffected.',
			'ratingPopups', BOOL);
		addOption(option);

		option = new Option('Combo Popups',
			'Show combo numbers and the Combo word on hit. Combo counting is unaffected.',
			'comboPopups', BOOL);
		addOption(option);

		option = new Option('Hide Watermark',
			'Hide the bottom-left song/engine watermark text in-game.',
			'hideWatermark', BOOL);
		addOption(option);

		option = new Option('Watermark Dim',
			'Reduce watermark opacity to 55% so it distracts less.',
			'watermarkDim', BOOL);
		addOption(option);

		super();
		themeOption.curOption = Std.int(Math.max(0, Math.min(DesignTokens.THEME_COUNT - 1, ClientPrefs.data.themeIndex)));
	}

	function applyFpsTitleMode()
	{
		if (Main.debugDisplay != null)
			Main.debugDisplay.visible = !ClientPrefs.data.fpsInTitleBar && ClientPrefs.data.showFPSOpacity != 0;
		if (ClientPrefs.data.fpsInTitleBar)
			FlxG.stage.application.window.title = "RSlice — A Friday Night Funkin' Engine";
	}

	function applyFpsColor()
	{
		if (Main.debugDisplay != null)
			Main.debugDisplay.refreshTextColor();
	}

	function applyIconShadow()
	{
		// Applied next time PlayState builds its HUD.
	}

	function getOptionByVar(v:String):Option
	{
		for (o in optionsArray) if (o.variable == v) return o;
		return null;
	}
}
