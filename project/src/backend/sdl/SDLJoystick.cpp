#include "SDLJoystick.h"


namespace lime {


	static SDL_Joystick* accelerometer = 0;
	static SDL_JoystickID accelerometerID = (SDL_JoystickID) -1;
	std::map<int, int> joystickIDs = std::map<int, int> ();
	std::map<int, SDL_Joystick*> joysticks = std::map<int, SDL_Joystick*> ();


	bool SDLJoystick::Connect (int deviceID) {

		// SDL3 has no device index any more: the connect event already carries the instance ID, open with it.
		if ((SDL_JoystickID) deviceID != accelerometerID) {

			SDL_Joystick* joystick = SDL_OpenJoystick ((SDL_JoystickID) deviceID);

			if (joystick) {

				int id = (int) SDL_GetJoystickID (joystick);

				joysticks[id] = joystick;
				joystickIDs[deviceID] = id;

				return true;

			}

		}

		return false;

	}


	bool SDLJoystick::Disconnect (int id) {

		if (joysticks.find (id) != joysticks.end ()) {

			SDL_Joystick* joystick = joysticks[id];
			SDL_CloseJoystick (joystick);
			joysticks.erase (id);

			return true;

		}

		return false;

	}


	int SDLJoystick::GetInstanceID (int deviceID) {

		return joystickIDs[deviceID];

	}


	void SDLJoystick::Init () {

		#if defined(IPHONE) || defined(ANDROID) || defined(TVOS)

		// SDL3 returns every instance ID in one call to SDL_GetJoysticks (0-terminated, SDL_free afterwards).
		int count = 0;
		SDL_JoystickID* ids = SDL_GetJoysticks (&count);

		if (ids) {

			for (int i = 0; i < count; i++) {

				const char* name = SDL_GetJoystickNameForID (ids[i]);

				if (name && strstr (name, "Accelerometer")) {

					accelerometer = SDL_OpenJoystick (ids[i]);
					accelerometerID = SDL_GetJoystickID (accelerometer);

					break;

				}

			}

			SDL_free (ids);

		}

		#endif

	}


	bool SDLJoystick::IsAccelerometer (int id) {

		return ((SDL_JoystickID) id == accelerometerID);

	}


	const char* Joystick::GetDeviceGUID (int id) {

		if (joysticks.find (id) == joysticks.end ()) {

			return nullptr;

		}

		char* guid = new char[64];
		SDL_GUIDToString (SDL_GetJoystickGUID (joysticks[id]), guid, 64);

		return guid;

	}


	const char* Joystick::GetDeviceName (int id) {

		if (joysticks.find (id) == joysticks.end ()) {

			return nullptr;

		}

		return SDL_GetJoystickName (joysticks[id]);

	}


	int Joystick::GetNumAxes (int id) {

		if (joysticks.find (id) == joysticks.end ()) {

			return 0;

		}

		return SDL_GetNumJoystickAxes (joysticks[id]);

	}


	int Joystick::GetNumButtons (int id) {

		if (joysticks.find (id) == joysticks.end ()) {

			return 0;

		}

		return SDL_GetNumJoystickButtons (joysticks[id]);

	}


	int Joystick::GetNumHats (int id) {

		if (joysticks.find (id) == joysticks.end ()) {

			return 0;

		}

		return SDL_GetNumJoystickHats (joysticks[id]);

	}


}
