#include <SDL3/SDL.h>
#include <ui/KeyCode.h>


namespace lime {


	int32_t KeyCode::FromScanCode (int32_t scanCode) {

		// SDL3's SDL_GetKeyFromScancode takes the modifier state: passing "no modifiers" gives
		// the same keycodes SDL2 did (letters come out lowercase). key_event=false means this
		// is not translating a real key press.
		return SDL_GetKeyFromScancode ((SDL_Scancode) scanCode, SDL_KMOD_NONE, false);

	}


	int32_t KeyCode::ToScanCode (int32_t keyCode) {

		return SDL_GetScancodeFromKey ((SDL_Keycode) keyCode, NULL);

	}


}
