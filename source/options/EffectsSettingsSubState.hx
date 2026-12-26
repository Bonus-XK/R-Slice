package options;

class EffectsSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Effects';
		rpcTitle = 'Effects Settings Menu';
		navDesc = 'Transitions, camera easing, beat bumps and updates';

		var option:Option = new Option('Transition Style',
			'\nbanner (default): classic slide wipe\nfade: black fade in/out\nmove: left/right panels slide in\nmeteor: diagonal comet trail + flash\nstar: expanding glow rings & rays',
			'CustomFade', STRING, [CustomFadeTransition.MODE_BANNER, CustomFadeTransition.MODE_FADE, CustomFadeTransition.MODE_MOVE, CustomFadeTransition.MODE_METEOR, CustomFadeTransition.MODE_STAR]);
		addOption(option);

		option = new Option('Transition Text',
			'Show RSlice version and loading/completed text on non-banner transitions.',
			'CustomFadeText', BOOL);
		addOption(option);

		option = new Option('Camera Smoothing',
			'How fast the camera glides to its target:\ndefault = RSlice classic (1.2s)\nfast = 0.3s\nnormal = 0.5s\nsmooth = 0.8s',
			'camSmooth', STRING, ['default', 'fast', 'normal', 'smooth']);
		option.displayLabels = ['Default (classic)', 'Fast (0.3s)', 'Normal (0.5s)', 'Smooth (0.8s)'];
		addOption(option);

		option = new Option('Menu Beat Bump',
			'Main menu, story menu and freeplay camera gently pulse on each beat of the menu music.',
			'menuBeatBump', BOOL);
		addOption(option);

		option = new Option('HUD Only',
			'Hide stage background and characters; render only strums, notes and HUD.\nUseful for low-end devices. Turn off for stage-script mods.',
			'hudOnly', BOOL);
		addOption(option);

		// 更新检测暂时关闭（Project.xml 的 CHECK_FOR_UPDATES define 已注释）；恢复 define 后这两项会一起回来
		#if CHECK_FOR_UPDATES
		option = new Option('Update Notify Popup',
			'Show the update prompt screen when a new version is found (still requires Check for Updates).',
			'updateNotify', BOOL);
		addOption(option);

		option = new Option('Check for Updates',
			'Check for engine updates on startup.',
			'checkForUpdates', BOOL);
		addOption(option);
		#end

		super();
	}

	function getOptionByVar(v:String):Option
	{
		for (o in optionsArray) if (o.variable == v) return o;
		return null;
	}
}
