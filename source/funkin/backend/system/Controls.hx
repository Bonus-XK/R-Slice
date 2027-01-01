package funkin.backend.system;

/**
 * CNE 兼容：Controls 代理（转发到 RSlice 的 backend.Controls）。
 */
class Controls
{
	public static var instance(get, never):Dynamic;

	static function get_instance():Dynamic
		return backend.Controls.instance;
}
