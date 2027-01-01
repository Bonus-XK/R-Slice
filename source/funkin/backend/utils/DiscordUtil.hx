package funkin.backend.utils;

/**
 * CNE 兼容：DiscordUtil（在 RSlice 中作为空实现，避免 CNE 脚本报错）。
 */
class DiscordUtil
{
	public static function changePresence(?details:String, ?state:String, ?largeImageKey:String, ?largeImageText:String, ?smallImageKey:String,
		?smallImageText:String):Void {}

	public static function changeSongPresence(?details:String, ?state:String, ?inst:Dynamic, ?icon:String):Void {}

	public static function changePresenceAdvanced(?data:Dynamic):Void {}
}
