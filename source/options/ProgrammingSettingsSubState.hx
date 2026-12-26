package options;

class ProgrammingSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Programming';
		rpcTitle = 'Programming Settings Menu';
		navDesc = 'Lua/HScript compatibility and scripting controls';

		var option:Option = new Option('Lua 0.6.3 Sentinels',
			'Psych 0.6.3 numeric Lua return sentinels: Function_Continue=0, Function_Stop=1, Function_StopLua=2.\nEnable for legacy 0.6.3 Lua mods that return numbers instead of strings. Default Off.',
			'luaUse063Compat', BOOL);
		addOption(option);

		option = new Option('Psych 0.6.3 Mode',
			'Disable note RGB shaders and custom arrow skins (use classic NOTE_assets) to support 0.6.3 arrow textures.\nDefault Off.',
			'psych063Mode', BOOL);
		addOption(option);

		option = new Option('Scripting Layer Enabled',
			'Master switch for Meteoric-style scripting controls.\nOff = load RSlice global scripts/ as usual.\nOn = use the per-scope switches below.',
			'scriptingEnabled', BOOL);
		addOption(option);

		option = new Option('Global Scripts',
			'Load mod scripts/ folder scripts when Scripting Layer is enabled. Default On.',
			'scriptingGlobalScripts', BOOL);
		addOption(option);

		option = new Option('Song Scripts (data/<song>/scripts/)',
			'When Scripting Layer is enabled, load .lua/.hx scripts from the song data/<song>/scripts/ folder. Default Off.',
			'scriptingSongScripts', BOOL);
		addOption(option);

		option = new Option('Script Hot Reload (F5)',
			'When Scripting Layer is enabled, pressing F5 during a song reloads global scripts/ .hx scripts live. Default Off.',
			'scriptingHotReload', BOOL);
		addOption(option);

		option = new Option('Botplay Toggle in Pause Menu',
			'Add a Toggle Botplay item to the regular pause menu (originally charting-mode only). Default Off.',
			'botplayInPauseMenu', BOOL);
		addOption(option);

		super();
	}
}
