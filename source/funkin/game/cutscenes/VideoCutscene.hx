package funkin.game.cutscenes;

import flixel.FlxSubState;
import objects.VideoSprite;

/**
 * CNE 兼容：VideoCutscene —— 全屏视频过场子状态。
 * 参考：CodenameEngine 1.0.1 funkin.game.cutscenes.VideoCutscene
 */
class VideoCutscene extends FlxSubState
{
	var videoPath:String;
	var onFinish:Dynamic;
	var finishCalled:Bool = false;
	var video:VideoSprite = null;

	public function new(videoPath:String, ?onFinish:Dynamic)
	{
		super();
		this.videoPath = videoPath;
		this.onFinish = onFinish;
	}

	override function create():Void
	{
		super.create();
		bgColor = 0xFF000000;
		if (videoPath != null && NativeFileSystem.exists(videoPath))
		{
			try
			{
				video = new VideoSprite(videoPath, true, true, false);
				video.finishCallback = function() finish();
				video.onSkip = function() finish();
				add(video);
				video.play();
			}
			catch (e:Dynamic)
			{
				trace('[CNE] VideoCutscene 播放失败: $videoPath ($e)');
				finish();
			}
		}
		else
		{
			finish();
		}
	}

	function finish():Void
	{
		if (finishCalled) return;
		finishCalled = true;
		// 先关闭自己再回调（回调里可能 endSong() 并打开新的子状态，如结算界面）
		try close() catch (e:Dynamic) {}
		if (onFinish != null)
		{
			try onFinish() catch (e:Dynamic) trace('[CNE] VideoCutscene 回调异常: ' + e);
		}
	}
}
