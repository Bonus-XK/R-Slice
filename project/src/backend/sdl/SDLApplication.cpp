#include "SDLApplication.h"
#include "SDLGamepad.h"
#include "SDLJoystick.h"
#include <system/System.h>

#ifdef HX_MACOS
#include <CoreFoundation/CoreFoundation.h>
#endif

#ifdef EMSCRIPTEN
#include "emscripten.h"
#endif

// SDL's public SDL_WaitEventTimeout() takes whole milliseconds, and rounds down.
// This is the nanosecond version it wraps (src/events/SDL_events.c), and is what
// lets the frame loop sleep until an exact deadline instead of polling. SDL is
// linked statically into this library, so the symbol is always local to the
// build. If a future SDL drops it, the link step fails loudly; replacing the call
// below with SDL_WaitEventTimeout(event, timeoutNS / SDL_NS_PER_MS) is the
// fallback, at the cost of going back to 1 ms frame pacing.
extern "C" bool SDL_WaitEventTimeoutNS (SDL_Event* event, Sint64 timeoutNS);

// While sleeping off a sub-millisecond remainder, wake up this often to check for events
const Uint64 kWaitSliceNS = 250000;


namespace lime {


	AutoGCRoot* Application::callback = 0;
	SDLApplication* SDLApplication::currentApplication = 0;

	const int analogAxisDeadZone = 1000;
	std::map<int, std::map<int, int> > gamepadsAxisMap;
	bool inBackground = false;

	// SDL3 identifies displays by an instance ID, lime's events by their index
	static int GetDisplayIndex (SDL_DisplayID displayID) {

		int count = 0;
		int index = 0;
		SDL_DisplayID* displays = SDL_GetDisplays (&count);

		if (displays) {

			for (int i = 0; i < count; i++) {

				if (displays[i] == displayID) {

					index = i;
					break;

				}

			}

			SDL_free (displays);

		}

		return index;

	}


	SDLApplication::SDLApplication () {

		// No SDL_INIT_TIMER: the frame loop waits on its own deadline, so SDL never
		// needs its timer thread. No SDL_INIT_AUDIO: sound goes through OpenAL
		// directly, SDL never opens an audio device.
		initFlags = SDL_INIT_VIDEO | SDL_INIT_GAMEPAD | SDL_INIT_JOYSTICK;

		if (!SDL_Init (initFlags)) {

			printf ("Could not initialize SDL: %s.\n", SDL_GetError ());

		}

		SDL_SetLogPriority (SDL_LOG_CATEGORY_APPLICATION, SDL_LOG_PRIORITY_WARN);

		currentApplication = this;

		framePeriodNS = SDL_NS_PER_SECOND / 60;
		currentUpdate = 0;

		lastUpdate = 0;
		nextUpdate = 0;

		lastEventWasResize = false;
		resizedWindowID = 0;

		SDL_SetEventEnabled (SDL_EVENT_DROP_FILE, true);
		SDLJoystick::Init ();

		#ifdef HX_MACOS
		CFURLRef resourcesURL = CFBundleCopyResourcesDirectoryURL (CFBundleGetMainBundle ());
		char path[PATH_MAX];

		if (resourcesURL && CFURLGetFileSystemRepresentation (resourcesURL, TRUE, (UInt8 *)path, PATH_MAX)) {

			chdir (path);

		}

		if (resourcesURL) {

			CFRelease (resourcesURL);

		}
		#endif

	}


	SDLApplication::~SDLApplication () {



	}


	int SDLApplication::Exec () {

		Init ();

		#ifdef EMSCRIPTEN
		emscripten_cancel_main_loop ();
		emscripten_set_main_loop (UpdateFrame, 0, 0);
		emscripten_set_main_loop_timing (EM_TIMING_RAF, 1);
		#endif

		#if defined(IPHONE) || defined(EMSCRIPTEN)

		return 0;

		#else

		while (active) {

			Update ();

		}

		return Quit ();

		#endif

	}


	void SDLApplication::HandleEvent (SDL_Event* event) {

		#if defined(IPHONE) || defined(EMSCRIPTEN)

		int top = 0;
		gc_set_top_of_stack(&top,false);

		#endif

		switch (event->type) {

			case SDL_EVENT_USER:

				Step ();
				break;

			case SDL_EVENT_WILL_ENTER_BACKGROUND:

				inBackground = true;

				windowEvent.type = WINDOW_DEACTIVATE;
				WindowEvent::Dispatch (&windowEvent);
				break;

			case SDL_EVENT_WILL_ENTER_FOREGROUND:

				break;

			case SDL_EVENT_DID_ENTER_FOREGROUND:

				windowEvent.type = WINDOW_ACTIVATE;
				WindowEvent::Dispatch (&windowEvent);

				inBackground = false;
				// Nothing was scheduled while in the background, start counting from now
				nextUpdate = SDL_GetTicksNS ();
				break;

			case SDL_EVENT_CLIPBOARD_UPDATE:

				ProcessClipboardEvent (event);
				break;

			case SDL_EVENT_GAMEPAD_AXIS_MOTION:
			case SDL_EVENT_GAMEPAD_BUTTON_DOWN:
			case SDL_EVENT_GAMEPAD_BUTTON_UP:
			case SDL_EVENT_GAMEPAD_ADDED:
			case SDL_EVENT_GAMEPAD_REMOVED:

				ProcessGamepadEvent (event);
				break;

			case SDL_EVENT_DISPLAY_ORIENTATION:

				// this is the orientation of what is rendered, which
				// may not exactly match the orientation of the device,
				// if the app was locked to portrait or landscape.
				orientationEvent.type = DISPLAY_ORIENTATION_CHANGE;
				orientationEvent.orientation = event->display.data1;
				orientationEvent.display = GetDisplayIndex (event->display.displayID);
				OrientationEvent::Dispatch (&orientationEvent);
				break;

			case SDL_EVENT_DROP_FILE:

				ProcessDropEvent (event);
				break;

			case SDL_EVENT_FINGER_DOWN:
			case SDL_EVENT_FINGER_UP:
			case SDL_EVENT_FINGER_MOTION:

				ProcessTouchEvent (event);
				break;

			case SDL_EVENT_JOYSTICK_AXIS_MOTION:

				if (SDLJoystick::IsAccelerometer (event->jaxis.which)) {

					ProcessSensorEvent (event);

				} else {

					ProcessJoystickEvent (event);

				}

				break;

			case SDL_EVENT_JOYSTICK_BALL_MOTION:
			case SDL_EVENT_JOYSTICK_BUTTON_DOWN:
			case SDL_EVENT_JOYSTICK_BUTTON_UP:
			case SDL_EVENT_JOYSTICK_HAT_MOTION:
			case SDL_EVENT_JOYSTICK_ADDED:
			case SDL_EVENT_JOYSTICK_REMOVED:

				ProcessJoystickEvent (event);
				break;

			case SDL_EVENT_KEY_DOWN:
			case SDL_EVENT_KEY_UP:

				ProcessKeyEvent (event);
				break;

			case SDL_EVENT_MOUSE_MOTION:
			case SDL_EVENT_MOUSE_BUTTON_DOWN:
			case SDL_EVENT_MOUSE_BUTTON_UP:
			case SDL_EVENT_MOUSE_WHEEL:

				ProcessMouseEvent (event);
				break;

			#ifndef EMSCRIPTEN
			case SDL_EVENT_RENDER_DEVICE_RESET:

				renderEvent.type = RENDER_CONTEXT_LOST;
				RenderEvent::Dispatch (&renderEvent);

				renderEvent.type = RENDER_CONTEXT_RESTORED;
				RenderEvent::Dispatch (&renderEvent);

				renderEvent.type = RENDER;
				break;
			#endif

			case SDL_EVENT_TEXT_INPUT:
			case SDL_EVENT_TEXT_EDITING:

				ProcessTextEvent (event);
				break;

			case SDL_EVENT_WINDOW_SHOWN:
			case SDL_EVENT_WINDOW_HIDDEN:
			case SDL_EVENT_WINDOW_MOUSE_ENTER:
			case SDL_EVENT_WINDOW_MOUSE_LEAVE:
			case SDL_EVENT_WINDOW_FOCUS_GAINED:
			case SDL_EVENT_WINDOW_FOCUS_LOST:
			case SDL_EVENT_WINDOW_MAXIMIZED:
			case SDL_EVENT_WINDOW_MINIMIZED:
			case SDL_EVENT_WINDOW_MOVED:
			case SDL_EVENT_WINDOW_RESTORED:

				ProcessWindowEvent (event);
				break;

			case SDL_EVENT_WINDOW_EXPOSED:

				ProcessWindowEvent (event);

				if (!inBackground) {

					RenderEvent::Dispatch (&renderEvent);

				}

				break;

			case SDL_EVENT_WINDOW_RESIZED:

				ProcessWindowEvent (event);

				if (!inBackground) {

					RenderEvent::Dispatch (&renderEvent);

				}

				break;

			case SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED: {

				// The pixel size changed. Usually that just follows a RESIZED event
				// for the same window, which was handled already. When it doesn't,
				// the window kept its size but moved to a display with a different
				// scale factor, so ask the upper layers to re-read window.scale.

				if (lastEventWasResize && resizedWindowID == event->window.windowID) {

					break;

				}

				SDL_Window* window = SDL_GetWindowFromID (event->window.windowID);
				int width;
				int height;

				if (window && SDL_GetWindowSize (window, &width, &height)) {

					windowEvent.type = WINDOW_RESIZE;
					windowEvent.width = width;
					windowEvent.height = height;
					windowEvent.windowID = event->window.windowID;

					if (WindowEvent::callback) {

						WindowEvent::Dispatch (&windowEvent);

					}

					if (!inBackground) {

						RenderEvent::Dispatch (&renderEvent);

					}

				}

				break;

			}

			case SDL_EVENT_WINDOW_CLOSE_REQUESTED:

				ProcessWindowEvent (event);

				// Avoid handling SDL_QUIT if in response to window.close
				SDL_Event nextEvent;

				if (SDL_PollEvent (&nextEvent)) {

					if (nextEvent.type != SDL_EVENT_QUIT) {

						HandleEvent (&nextEvent);

					}

				}

				break;

			case SDL_EVENT_QUIT:

				active = false;
				break;

		}

		lastEventWasResize = (event->type == SDL_EVENT_WINDOW_RESIZED);

		if (lastEventWasResize) {

			resizedWindowID = event->window.windowID;

		}

	}


	void SDLApplication::Init () {

		active = true;
		lastUpdate = SDL_GetTicks ();
		nextUpdate = SDL_GetTicksNS ();

	}


	void SDLApplication::ProcessClipboardEvent (SDL_Event* event) {

		if (ClipboardEvent::callback) {

			clipboardEvent.type = CLIPBOARD_UPDATE;

			ClipboardEvent::Dispatch (&clipboardEvent);

		}

	}


	void SDLApplication::ProcessDropEvent (SDL_Event* event) {

		dropEvent.type = DROP_FILE;

		// SDL owns the string, and recycles it once the event has been handled
		dropEvent.file = (vbyte*)event->drop.data;

		DropEvent::Dispatch (&dropEvent);

	}


	void SDLApplication::ProcessGamepadEvent (SDL_Event* event) {

		if (GamepadEvent::callback) {

			switch (event->type) {

				case SDL_EVENT_GAMEPAD_AXIS_MOTION:

					if (gamepadsAxisMap[event->gaxis.which].empty ()) {

						gamepadsAxisMap[event->gaxis.which][event->gaxis.axis] = event->gaxis.value;

					} else if (gamepadsAxisMap[event->gaxis.which][event->gaxis.axis] == event->gaxis.value) {

						break;

					}

					gamepadEvent.type = GAMEPAD_AXIS_MOVE;
					gamepadEvent.axis = event->gaxis.axis;
					gamepadEvent.id = event->gaxis.which;

					if (event->gaxis.value > -analogAxisDeadZone && event->gaxis.value < analogAxisDeadZone) {

						if (gamepadsAxisMap[event->gaxis.which][event->gaxis.axis] != 0) {

							gamepadsAxisMap[event->gaxis.which][event->gaxis.axis] = 0;
							gamepadEvent.axisValue = 0;
							GamepadEvent::Dispatch (&gamepadEvent);

						}

						break;

					}

					gamepadsAxisMap[event->gaxis.which][event->gaxis.axis] = event->gaxis.value;
					gamepadEvent.axisValue = event->gaxis.value / (event->gaxis.value > 0 ? 32767.0 : 32768.0);

					GamepadEvent::Dispatch (&gamepadEvent);
					break;

				case SDL_EVENT_GAMEPAD_BUTTON_DOWN:

					gamepadEvent.type = GAMEPAD_BUTTON_DOWN;
					gamepadEvent.button = event->gbutton.button;
					gamepadEvent.id = event->gbutton.which;

					GamepadEvent::Dispatch (&gamepadEvent);
					break;

				case SDL_EVENT_GAMEPAD_BUTTON_UP:

					gamepadEvent.type = GAMEPAD_BUTTON_UP;
					gamepadEvent.button = event->gbutton.button;
					gamepadEvent.id = event->gbutton.which;

					GamepadEvent::Dispatch (&gamepadEvent);
					break;

				case SDL_EVENT_GAMEPAD_ADDED:

					if (SDLGamepad::Connect (event->gdevice.which)) {

						gamepadEvent.type = GAMEPAD_CONNECT;
						gamepadEvent.id = SDLGamepad::GetInstanceID (event->gdevice.which);

						GamepadEvent::Dispatch (&gamepadEvent);

					}

					break;

				case SDL_EVENT_GAMEPAD_REMOVED: {

					gamepadEvent.type = GAMEPAD_DISCONNECT;
					gamepadEvent.id = event->gdevice.which;

					GamepadEvent::Dispatch (&gamepadEvent);
					SDLGamepad::Disconnect (event->gdevice.which);
					break;

				}

			}

		}

	}


	void SDLApplication::ProcessJoystickEvent (SDL_Event* event) {

		if (JoystickEvent::callback) {

			switch (event->type) {

				case SDL_EVENT_JOYSTICK_AXIS_MOTION:

					if (!SDLJoystick::IsAccelerometer (event->jaxis.which)) {

						joystickEvent.type = JOYSTICK_AXIS_MOVE;
						joystickEvent.index = event->jaxis.axis;
						joystickEvent.x = event->jaxis.value / (event->jaxis.value > 0 ? 32767.0 : 32768.0);
						joystickEvent.id = event->jaxis.which;

						JoystickEvent::Dispatch (&joystickEvent);

					}
					break;


				case SDL_EVENT_JOYSTICK_BUTTON_DOWN:

					if (!SDLJoystick::IsAccelerometer (event->jbutton.which)) {

						joystickEvent.type = JOYSTICK_BUTTON_DOWN;
						joystickEvent.index = event->jbutton.button;
						joystickEvent.id = event->jbutton.which;

						JoystickEvent::Dispatch (&joystickEvent);

					}
					break;

				case SDL_EVENT_JOYSTICK_BUTTON_UP:

					if (!SDLJoystick::IsAccelerometer (event->jbutton.which)) {

						joystickEvent.type = JOYSTICK_BUTTON_UP;
						joystickEvent.index = event->jbutton.button;
						joystickEvent.id = event->jbutton.which;

						JoystickEvent::Dispatch (&joystickEvent);

					}
					break;

				case SDL_EVENT_JOYSTICK_HAT_MOTION:

					if (!SDLJoystick::IsAccelerometer (event->jhat.which)) {

						joystickEvent.type = JOYSTICK_HAT_MOVE;
						joystickEvent.index = event->jhat.hat;
						joystickEvent.eventValue = event->jhat.value;
						joystickEvent.id = event->jhat.which;

						JoystickEvent::Dispatch (&joystickEvent);

					}
					break;

				case SDL_EVENT_JOYSTICK_ADDED:

					if (SDLJoystick::Connect (event->jdevice.which)) {

						joystickEvent.type = JOYSTICK_CONNECT;
						joystickEvent.id = SDLJoystick::GetInstanceID (event->jdevice.which);

						JoystickEvent::Dispatch (&joystickEvent);

					}
					break;

				case SDL_EVENT_JOYSTICK_REMOVED:

					if (!SDLJoystick::IsAccelerometer (event->jdevice.which)) {

						joystickEvent.type = JOYSTICK_DISCONNECT;
						joystickEvent.id = event->jdevice.which;

						JoystickEvent::Dispatch (&joystickEvent);
						SDLJoystick::Disconnect (event->jdevice.which);

					}
					break;

			}

		}

	}


	void SDLApplication::ProcessKeyEvent (SDL_Event* event) {

		if (KeyEvent::callback) {

			switch (event->type) {

				case SDL_EVENT_KEY_DOWN: keyEvent.type = KEY_DOWN; break;
				case SDL_EVENT_KEY_UP: keyEvent.type = KEY_UP; break;

			}

			keyEvent.keyCode = event->key.key;
			keyEvent.modifier = event->key.mod;
			keyEvent.windowID = event->key.windowID;

			if (keyEvent.type == KEY_DOWN) {

				if (keyEvent.keyCode == SDLK_CAPSLOCK) keyEvent.modifier |= SDL_KMOD_CAPS;
				if (keyEvent.keyCode == SDLK_LALT) keyEvent.modifier |= SDL_KMOD_LALT;
				if (keyEvent.keyCode == SDLK_LCTRL) keyEvent.modifier |= SDL_KMOD_LCTRL;
				if (keyEvent.keyCode == SDLK_LGUI) keyEvent.modifier |= SDL_KMOD_LGUI;
				if (keyEvent.keyCode == SDLK_LSHIFT) keyEvent.modifier |= SDL_KMOD_LSHIFT;
				if (keyEvent.keyCode == SDLK_MODE) keyEvent.modifier |= SDL_KMOD_MODE;
				if (keyEvent.keyCode == SDLK_NUMLOCKCLEAR) keyEvent.modifier |= SDL_KMOD_NUM;
				if (keyEvent.keyCode == SDLK_RALT) keyEvent.modifier |= SDL_KMOD_RALT;
				if (keyEvent.keyCode == SDLK_RCTRL) keyEvent.modifier |= SDL_KMOD_RCTRL;
				if (keyEvent.keyCode == SDLK_RGUI) keyEvent.modifier |= SDL_KMOD_RGUI;
				if (keyEvent.keyCode == SDLK_RSHIFT) keyEvent.modifier |= SDL_KMOD_RSHIFT;

			}

			KeyEvent::Dispatch (&keyEvent);

		}

	}


	void SDLApplication::ProcessMouseEvent (SDL_Event* event) {

		if (MouseEvent::callback) {

			switch (event->type) {

				case SDL_EVENT_MOUSE_MOTION:

					mouseEvent.type = MOUSE_MOVE;
					mouseEvent.x = event->motion.x;
					mouseEvent.y = event->motion.y;
					mouseEvent.movementX = event->motion.xrel;
					mouseEvent.movementY = event->motion.yrel;
					mouseEvent.windowID = event->motion.windowID;
					break;

				case SDL_EVENT_MOUSE_BUTTON_DOWN:

					SDL_CaptureMouse (true);

					mouseEvent.type = MOUSE_DOWN;
					mouseEvent.button = event->button.button - 1;
					mouseEvent.x = event->button.x;
					mouseEvent.y = event->button.y;
					mouseEvent.clickCount = event->button.clicks;
					mouseEvent.windowID = event->button.windowID;
					break;

				case SDL_EVENT_MOUSE_BUTTON_UP:

					SDL_CaptureMouse (false);

					mouseEvent.type = MOUSE_UP;
					mouseEvent.button = event->button.button - 1;
					mouseEvent.x = event->button.x;
					mouseEvent.y = event->button.y;
					mouseEvent.clickCount = event->button.clicks;
					mouseEvent.windowID = event->button.windowID;
					break;

				case SDL_EVENT_MOUSE_WHEEL:

					mouseEvent.type = MOUSE_WHEEL;

					// SDL3 reports scrolling as floats; integer_x/y accumulate them
					// into whole ticks, which is what SDL2 reported for every wheel event
					if (event->wheel.direction == SDL_MOUSEWHEEL_FLIPPED) {

						mouseEvent.x = -event->wheel.integer_x;
						mouseEvent.y = -event->wheel.integer_y;

					} else {

						mouseEvent.x = event->wheel.integer_x;
						mouseEvent.y = event->wheel.integer_y;

					}

					mouseEvent.windowID = event->wheel.windowID;
					break;

			}

			MouseEvent::Dispatch (&mouseEvent);

		}

	}


	void SDLApplication::ProcessSensorEvent (SDL_Event* event) {

		if (SensorEvent::callback) {

			double value = event->jaxis.value / 32767.0f;

			switch (event->jaxis.axis) {

				case 0: sensorEvent.x = value; break;
				case 1: sensorEvent.y = value; break;
				case 2: sensorEvent.z = value; break;
				default: break;

			}

			SensorEvent::Dispatch (&sensorEvent);

		}

	}


	void SDLApplication::ProcessTextEvent (SDL_Event* event) {

		if (TextEvent::callback) {

			const char* text = "";

			switch (event->type) {

				case SDL_EVENT_TEXT_INPUT:

					textEvent.type = TEXT_INPUT;
					text = event->text.text;
					break;

				case SDL_EVENT_TEXT_EDITING:

					textEvent.type = TEXT_EDIT;
					textEvent.start = event->edit.start;
					textEvent.length = event->edit.length;
					text = event->edit.text;
					break;

			}

			// SDL owns the string, and recycles it once the event has been handled
			if (textEvent.text) {

				free (textEvent.text);

			}

			textEvent.text = (vbyte*)malloc (strlen (text) + 1);
			strcpy ((char*)textEvent.text, text);

			textEvent.windowID = event->text.windowID;
			TextEvent::Dispatch (&textEvent);

		}

	}


	void SDLApplication::ProcessTouchEvent (SDL_Event* event) {

		if (TouchEvent::callback) {

			switch (event->type) {

				case SDL_EVENT_FINGER_MOTION:

					touchEvent.type = TOUCH_MOVE;
					break;

				case SDL_EVENT_FINGER_DOWN:

					touchEvent.type = TOUCH_START;
					break;

				case SDL_EVENT_FINGER_UP:

					touchEvent.type = TOUCH_END;
					break;

			}

			touchEvent.x = event->tfinger.x;
			touchEvent.y = event->tfinger.y;
			touchEvent.id = event->tfinger.fingerID;
			touchEvent.dx = event->tfinger.dx;
			touchEvent.dy = event->tfinger.dy;
			touchEvent.pressure = event->tfinger.pressure;
			touchEvent.device = event->tfinger.touchID;

			TouchEvent::Dispatch (&touchEvent);

		}

	}


	void SDLApplication::ProcessWindowEvent (SDL_Event* event) {

		if (!WindowEvent::callback) {

			return;

		}

		// SDL3 gives every window event its own type, so only the ones lime knows
		// about are dispatched; anything else would repeat the previous event
		switch (event->type) {

			case SDL_EVENT_WINDOW_SHOWN: windowEvent.type = WINDOW_SHOW; break;
			case SDL_EVENT_WINDOW_CLOSE_REQUESTED: windowEvent.type = WINDOW_CLOSE; break;
			case SDL_EVENT_WINDOW_HIDDEN: windowEvent.type = WINDOW_HIDE; break;
			case SDL_EVENT_WINDOW_MOUSE_ENTER: windowEvent.type = WINDOW_ENTER; break;
			case SDL_EVENT_WINDOW_FOCUS_GAINED: windowEvent.type = WINDOW_FOCUS_IN; break;
			case SDL_EVENT_WINDOW_FOCUS_LOST: windowEvent.type = WINDOW_FOCUS_OUT; break;
			case SDL_EVENT_WINDOW_MOUSE_LEAVE: windowEvent.type = WINDOW_LEAVE; break;
			case SDL_EVENT_WINDOW_MAXIMIZED: windowEvent.type = WINDOW_MAXIMIZE; break;
			case SDL_EVENT_WINDOW_MINIMIZED: windowEvent.type = WINDOW_MINIMIZE; break;
			case SDL_EVENT_WINDOW_EXPOSED: windowEvent.type = WINDOW_EXPOSE; break;

			case SDL_EVENT_WINDOW_MOVED:

				windowEvent.type = WINDOW_MOVE;
				windowEvent.x = event->window.data1;
				windowEvent.y = event->window.data2;
				break;

			case SDL_EVENT_WINDOW_RESIZED:

				windowEvent.type = WINDOW_RESIZE;
				windowEvent.width = event->window.data1;
				windowEvent.height = event->window.data2;
				break;

			case SDL_EVENT_WINDOW_RESTORED: windowEvent.type = WINDOW_RESTORE; break;

			default: return;

		}

		windowEvent.windowID = event->window.windowID;
		WindowEvent::Dispatch (&windowEvent);

	}


	int SDLApplication::Quit () {

		applicationEvent.type = EXIT;
		ApplicationEvent::Dispatch (&applicationEvent);

		SDL_QuitSubSystem (initFlags);

		SDL_Quit ();

		return 0;

	}


	void SDLApplication::RegisterWindow (SDLWindow *window) {

		#ifdef IPHONE
		SDL_SetiOSAnimationCallback (window->sdlWindow, 1, UpdateFrame, NULL);
		#endif

	}


	void SDLApplication::SetFrameRate (double frameRate) {

		if (frameRate > 0) {

			framePeriodNS = (Uint64) (SDL_NS_PER_SECOND / frameRate);

		} else {

			framePeriodNS = SDL_NS_PER_SECOND;

		}

	}


	void SDLApplication::Step () {

		// Deadlines are absolute, so rounding never accumulates. When a frame
		// finishes late, the missed frames are skipped rather than caught up.
		Uint64 now = SDL_GetTicksNS ();

		nextUpdate += framePeriodNS;

		if ((Sint64) (nextUpdate - now) <= 0) {

			nextUpdate = now + framePeriodNS;

		}

		if (inBackground) {

			return;

		}

		currentUpdate = SDL_GetTicks ();
		applicationEvent.type = UPDATE;
		applicationEvent.deltaTime = currentUpdate - lastUpdate;
		lastUpdate = currentUpdate;

		ApplicationEvent::Dispatch (&applicationEvent);
		RenderEvent::Dispatch (&renderEvent);

	}


	bool SDLApplication::Update () {

		SDL_Event event;

		#if defined(IPHONE) || defined(EMSCRIPTEN)

		// The system drives the frames (display link / requestAnimationFrame)
		while (SDL_PollEvent (&event)) {

			HandleEvent (&event);

			if (!active) {

				return active;

			}

		}

		if ((Sint64) (SDL_GetTicksNS () - nextUpdate) >= 0) {

			Step ();

		}

		#else

		if (inBackground) {

			// Nothing to render and no deadline to wait for, so sleep until something happens
			if (WaitEvent (&event, -1)) {

				HandleEvent (&event);

			}

			return active;

		}

		Sint64 remaining = (Sint64) (nextUpdate - SDL_GetTicksNS ());

		if (remaining > 0) {

			if (WaitEvent (&event, remaining)) {

				HandleEvent (&event);
				return active;

			}

			// Backends that can only wait whole milliseconds come back early.
			// Sleep the rest in short slices, so an event that arrives meanwhile
			// is never more than one slice late.
			remaining = (Sint64) (nextUpdate - SDL_GetTicksNS ());

			if (remaining > 0) {

				SDL_DelayNS ((Uint64) remaining < kWaitSliceNS ? (Uint64) remaining : kWaitSliceNS);
				return active;

			}

		} else {

			// Past the deadline: handle what is already queued before rendering
			while (SDL_PollEvent (&event)) {

				HandleEvent (&event);

				if (!active) {

					return active;

				}

			}

		}

		Step ();

		#endif

		return active;

	}


	void SDLApplication::UpdateFrame () {

		#ifdef EMSCRIPTEN
		System::GCTryExitBlocking ();
		#endif

		currentApplication->Update ();

		#ifdef EMSCRIPTEN
		System::GCTryEnterBlocking ();
		#endif

	}


	void SDLApplication::UpdateFrame (void*) {

		UpdateFrame ();

	}


	bool SDLApplication::WaitEvent (SDL_Event* event, Sint64 timeoutNS) {

		System::GCEnterBlocking ();
		bool result = SDL_WaitEventTimeoutNS (event, timeoutNS);
		System::GCExitBlocking ();

		return result;

	}


	Application* CreateApplication () {

		return new SDLApplication ();

	}


}


#ifdef ANDROID
int SDL_main (int argc, char *argv[]) { return 0; }
#endif
