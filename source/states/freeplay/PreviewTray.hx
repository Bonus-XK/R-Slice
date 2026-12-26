package states.freeplay;

import flixel.system.ui.FlxSoundTray as HostTray;

/** RSlice's base Flixel tray lacks the optional audio-preview drawer API. */
class PreviewTray extends HostTray
{
	public var previewActive(get, never):Bool;
	public var onSeek:Float->Void;
	public var onTogglePlay:Void->Void;
	public var onStopPreview:Void->Void;
	inline function get_previewActive():Bool return false;
	public function openPreview(title:String):Void {}
	public function closePreview():Void {}
	public inline function isOverPanel():Bool return false;
}
