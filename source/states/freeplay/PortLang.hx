package states.freeplay;

import backend.Language as HostLanguage;

/** Small adapter for Meteoric Freeplay. Host translations (RSlice) remain authoritative. */
class Lang
{
	public static inline function tOr(key:String, ?fallback:String):String
	{
		return HostLanguage.getPhrase(key, fallback);
	}
}
