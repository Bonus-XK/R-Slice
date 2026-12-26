package backend.crash;

import backend.crash.UserErrorSubstate.CrashData;
import backend.VsliceOptions;
import backend.ModsHelper;
import flixel.FlxState;
import states.ui.title.TitleState;
import openfl.events.ErrorEvent;
import openfl.display.BitmapData;
// crash handler stuff
import openfl.events.UncaughtErrorEvent;
import haxe.CallStack;
import haxe.io.Path;



class CrashState extends FlxState
{
	var screenBelow:BitmapData;
	var stateCrash:CrashData;

	public function new(crash:CrashData)
	{
		this.stateCrash = crash;
		super();
	}

	override function create()
	{
		if (Main.debugDisplay != null)
			Main.debugDisplay.visible = false;

		super.create();
		#if DISCORD_ALLOWED
		DiscordClient.shutdown();
		#end
		var previousScreen = new FlxSprite(0, 0, BitmapData.fromImage(FlxG.stage.window.readPixels()));
		previousScreen.setGraphicSize(FlxG.width,FlxG.height);
		previousScreen.updateHitbox();
		add(previousScreen);
		openSubState(new UserErrorSubstate(stateCrash,true));
		
	}
	#if sys
        static function saveError(error:backend.crash.UserErrorSubstate.CrashData)
        {
            var errMsg = "";
            var dateNow:String = error.date;
            var star = #if CHECK_FOR_UPDATES "" #else "*" #end;
            dateNow = dateNow.replace(' ', '_');
            dateNow = dateNow.replace(':', "'");
            errMsg += '${MainMenuState.engineTitle}$star\n';
            errMsg += '\nUncaught Error: ' + error.message + "\n";
            for (x in error.extendedTrace)
            {
                errMsg += x + "\n";
            }
            errMsg += '----------\n';
            errMsg += 'Active mod: ${error.activeMod}\n';
            errMsg += 'Platform: ${error.systemName}\n';
            errMsg += '\n';
            errMsg += '\nPlease report this error to the GitHub page: https://github.com/Bonus-XK/R-Slice\n\n> Crash Handler written by: sqirra-rng';
    
            var path = './crash/' + 'RSlice_' + dateNow + '.txt';
            File.saveContent(path, errMsg + '\n');
            Sys.println(errMsg);
        }
    #end
	override function update(elapsed:Float)
	{
		super.update(elapsed);
	}

}