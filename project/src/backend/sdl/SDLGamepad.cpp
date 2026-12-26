#include "SDLGamepad.h"


namespace lime {


	std::map<int, SDL_Gamepad*> gameControllers;
	std::map<int, int> gameControllerIDs;


	bool SDLGamepad::Connect (int deviceID) {

		// SDL3 has no device index any more: the connect event already carries the instance ID, open with it.
		SDL_JoystickID instanceID = (SDL_JoystickID) deviceID;

		if (!SDL_IsGamepad (instanceID)) {

			return false;

		}

		SDL_Gamepad *gamepad = SDL_OpenGamepad (instanceID);

		if (gamepad == NULL) {

			return false;

		}

		int id = (int) SDL_GetGamepadID (gamepad);

		gameControllers[id] = gamepad;
		gameControllerIDs[deviceID] = id;

		return true;

	}


	bool SDLGamepad::Disconnect (int id) {

		auto it = gameControllers.find (id);

		if (it == gameControllers.end ()) {

			return false;

		}

		SDL_CloseGamepad (it->second);
		gameControllers.erase (it);

		return true;

	}


	int SDLGamepad::GetInstanceID (int deviceID) {

		return gameControllerIDs[deviceID];

	}


	void Gamepad::AddMapping (const char* content) {

		SDL_AddGamepadMapping (content);

	}


	const char* Gamepad::GetDeviceGUID (int id) {

		auto it = gameControllers.find (id);

		if (it == gameControllers.end ()) {

			return nullptr;

		}

		SDL_Joystick* joystick = SDL_GetGamepadJoystick (it->second);

		if (joystick == NULL) {

			return nullptr;

		}

		char* guid = new char[64];
		SDL_GUIDToString (SDL_GetJoystickGUID (joystick), guid, 64);

		return guid;

	}


	const char* Gamepad::GetDeviceName (int id) {

		auto it = gameControllers.find (id);

		if (it == gameControllers.end ()) {

			return nullptr;

		}

		return SDL_GetGamepadName (it->second);

	}


	void Gamepad::Rumble (int id, double lowFrequencyRumble, double highFrequencyRumble, int duration) {

		auto it = gameControllers.find (id);

		if (it == gameControllers.end ()) {

			return;

		}

		if (highFrequencyRumble < 0.0f)
			highFrequencyRumble = 0.0f;
		else if (highFrequencyRumble > 1.0f)
			highFrequencyRumble = 1.0f;

		if (lowFrequencyRumble < 0.0f)
			lowFrequencyRumble = 0.0f;
		else if (lowFrequencyRumble > 1.0f)
			lowFrequencyRumble = 1.0f;

		SDL_RumbleGamepad (it->second, (Uint16) (lowFrequencyRumble * 0xFFFF), (Uint16) (highFrequencyRumble * 0xFFFF), duration);

	}


}
