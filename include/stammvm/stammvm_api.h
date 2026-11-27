/* ScummVM - Graphic Adventure Engine
 *
 * ScummVM is the legal property of its developers, whose names
 * are too numerous to list here. Please refer to the COPYRIGHT
 * file distributed with this source distribution.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 */

#ifndef STAMMVM_API_H
#define STAMMVM_API_H

#include <stdbool.h>
#include <stdint.h>

#if defined(_WIN32) || defined(__CYGWIN__)
#if defined(STAMMVM_CORE_EXPORTS)
#define STAMMVM_API __declspec(dllexport)
#elif defined(STAMMVM_CORE_STATIC)
#define STAMMVM_API
#else
#define STAMMVM_API
#endif
#elif defined(__GNUC__) && __GNUC__ >= 4
#define STAMMVM_API __attribute__((visibility("default")))
#else
#define STAMMVM_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Global StammVM Engine Core Configuration.
 */
typedef struct StammVM_Config {
	const char *configPath; /**< Path to config directory or stammvm.ini file. If NULL, defaults to "stammvm.ini". */
	const char *savePath;   /**< Path to savegame directory. If NULL, defaults to default save path. */
	const char *extraPath;  /**< Path to additional game data/plugins. If NULL, defaults to current dir. */
} StammVM_Config;

/**
 * Detected Game Descriptor returned from headless directory scanning.
 */
typedef struct StammVM_DetectedGame {
	char gameId[64];
	char engineId[64];
	char description[256];
	char path[1024];
	char platform[64];
	char extra[128];
	char language[16];
	char guiOptions[256];
} StammVM_DetectedGame;

/**
 * Game Launch Configuration for starting a session.
 */
typedef struct StammVM_LaunchConfig {
	const char *gameId;
	const char *engineId;
	const char *gamePath;
	const char *platform;
	const char *extra;
	const char *configPath;      /**< Optional path to stammvm.ini */
	bool loadInitialSaveSlot;    /**< True if initialSaveSlot should be loaded on boot */
	int initialSaveSlot;         /**< Save slot to load on startup when loadInitialSaveSlot is true */
} StammVM_LaunchConfig;

/**
 * Runtime Audio, Video & Gameplay Settings for live session synchronization.
 */
typedef struct StammVM_RuntimeSettings {
	int masterVolume;            /**< 0..256 */
	int musicVolume;             /**< 0..256 */
	int sfxVolume;               /**< 0..256 */
	int speechVolume;            /**< 0..256 */
	bool muteAll;
	bool subtitles;
	bool speechMute;
	int talkspeed;               /**< 0..255 */
	bool aspectRatioCorrection;
	bool fullscreen;
	bool filtering;              /**< false = nearest/pixel, true = linear/CRT */
	int stretchMode;             /**< 0 = 4:3 pixel, 1 = 4:3 CRT, 2 = stretch */
	const char *musicDriver;     /**< "auto", "mt32", "adlib", "gm", etc. */
} StammVM_RuntimeSettings;

/**
 * Save Slot Descriptor returned by stammvm_list_saves.
 */
typedef struct StammVM_SaveSlotInfo {
	int slot;
	char description[256];
	char thumbnailPath[1024];
} StammVM_SaveSlotInfo;

/**
 * Per-game engine-specific boolean GUI option returned by stammvm_get_extra_gui_options.
 */
typedef struct StammVM_ExtraGuiOption {
	char configKey[64];
	char label[256];
	char tooltip[512];
	bool defaultState;
	bool currentValue;
	bool isOverridden;
	uint8_t groupId;
	uint8_t groupLeaderId;
} StammVM_ExtraGuiOption;

/**
 * Modal Dialog Request Types initiated by the running engine (e.g. F5 / MainMenuDialog / SaveLoadChooser).
 */
typedef enum StammVM_ModalRequestType {
	STAMMVM_MODAL_NONE = 0,
	STAMMVM_MODAL_MAIN_MENU = 1,
	STAMMVM_MODAL_SAVE = 2,
	STAMMVM_MODAL_LOAD = 3
} StammVM_ModalRequestType;

/**
 * Video Frame Dimensions and Pitch.
 */
typedef struct StammVM_FrameDimensions {
	int width;
	int height;
	int pitch;
} StammVM_FrameDimensions;

/**
 * Video Frame Callback: Invoked when a new frame is rendered by the engine.
 * @param pixels   32-bit RGBA pixel buffer (width * height uint32_t values).
 * @param dim      Dimensions and byte pitch of the frame buffer.
 * @param userData User context pointer.
 */
typedef void (*StammVM_FrameCallback)(const uint32_t *pixels, StammVM_FrameDimensions dim, void *userData);

/**
 * Audio Stream Callback: Invoked to fetch mixed 44.1kHz 16-bit stereo PCM audio.
 * @param samples  Interleaved 16-bit signed stereo PCM samples.
 * @param numBytes Number of bytes requested (must be a multiple of 4).
 * @param userData User context pointer.
 */
typedef void (*StammVM_AudioCallback)(int16_t *samples, uint32_t numBytes, void *userData);

/**
 * Log message callback.
 * @param level    0 = info, 1 = warning, 2 = error.
 * @param message  Null-terminated log string.
 * @param userData User context pointer.
 */
typedef void (*StammVM_LogCallback)(int level, const char *message, void *userData);

/**
 * Input Event Types for session interaction.
 */
#if defined(__cplusplus)
typedef enum StammVM_InputEventType : uint8_t {
	STAMMVM_EVENT_NONE = 0,
	STAMMVM_EVENT_MOUSE_MOVE,
	STAMMVM_EVENT_MOUSE_DOWN,
	STAMMVM_EVENT_MOUSE_UP,
	STAMMVM_EVENT_KEY_DOWN,
	STAMMVM_EVENT_KEY_UP,
	STAMMVM_EVENT_MOUSE_WHEEL,
	STAMMVM_EVENT_JOYBUTTON_DOWN,
	STAMMVM_EVENT_JOYBUTTON_UP,
	STAMMVM_EVENT_JOYAXIS_MOTION
} StammVM_InputEventType;
#else
typedef enum StammVM_InputEventType {
	STAMMVM_EVENT_NONE = 0,
	STAMMVM_EVENT_MOUSE_MOVE,
	STAMMVM_EVENT_MOUSE_DOWN,
	STAMMVM_EVENT_MOUSE_UP,
	STAMMVM_EVENT_KEY_DOWN,
	STAMMVM_EVENT_KEY_UP,
	STAMMVM_EVENT_MOUSE_WHEEL,
	STAMMVM_EVENT_JOYBUTTON_DOWN,
	STAMMVM_EVENT_JOYBUTTON_UP,
	STAMMVM_EVENT_JOYAXIS_MOTION
} StammVM_InputEventType;
#endif

typedef struct StammVM_InputEvent {
	int type;      /**< StammVM_InputEventType */
	int x;         /**< Mouse X in virtual game coordinates, or axis value (-32768..32767) for JOYAXIS_MOTION */
	int y;         /**< Mouse Y in virtual game coordinates */
	int button;    /**< 1 = Left, 2 = Right, 4 = Middle, wheel delta, Common::JoystickButton, or axis id (0=X, 1=Y) */
	int keycode;   /**< ScummVM keycode */
	int ascii;     /**< ASCII character */
	int modifiers; /**< Bitmask: 1 = Shift, 2 = Ctrl, 4 = Alt */
} StammVM_InputEvent;

/** Opaque handle to an active game session runner. */
typedef struct StammVM_Session StammVM_Session;

/* ========================================================================= */
/* Lifecycle & Subsystem Initialization                                      */
/* ========================================================================= */

/**
 * Initialize the core StammVM runtime, logging, and plugin registries.
 * @param config Optional base directory configuration.
 * @return true on success, false on error.
 */
STAMMVM_API bool stammvm_init(const StammVM_Config *config);

/**
 * Shutdown the core StammVM runtime and unload all plugins.
 */
STAMMVM_API void stammvm_shutdown(void);

/**
 * Get the StammVM version string (e.g. "3.0.0git").
 */
STAMMVM_API const char *stammvm_get_version(void);

/* ========================================================================= */
/* Headless Game Detection, Target Management & Config Facade (ConfMan)      */
/* ========================================================================= */

/**
 * Scan a directory (and subdirectories) for detectable games headlessly via EngineMan.
 * @param scanPath   Path to the directory to scan.
 * @param outGames   Output array allocated by caller.
 * @param maxGames   Maximum number of games outGames can hold.
 * @return The total number of detected games stored in outGames (up to maxGames).
 */
STAMMVM_API int stammvm_detect_games(const char *scanPath, StammVM_DetectedGame *outGames, int maxGames);

/**
 * List all configured game targets currently registered in ConfMan.
 * @param outTargets Output array allocated by caller.
 * @param maxTargets Maximum number of targets outTargets can hold.
 * @return The number of configured targets written to outTargets.
 */
STAMMVM_API int stammvm_list_targets(StammVM_DetectedGame *outTargets, int maxTargets);

/**
 * Add or update a game target domain in ConfMan and flush to disk.
 * @param game Game descriptor to register in ConfMan.
 * @return true on success.
 */
STAMMVM_API bool stammvm_add_game_target(const StammVM_DetectedGame *game);

/**
 * Remove a configured game target domain from ConfMan and flush to disk.
 * @param targetId Target domain name (e.g. "samnmax").
 * @return true on success.
 */
STAMMVM_API bool stammvm_remove_game_target(const char *targetId);

/**
 * Check whether a configuration key is explicitly defined in the given ConfMan domain.
 * @param domain Target domain name, or NULL / "" / "scummvm" for kApplicationDomain.
 * @param key    Configuration key name (e.g. "music_driver", "aspect_ratio").
 * @return true if the key is explicitly present in that domain.
 */
STAMMVM_API bool stammvm_config_has_key(const char *domain, const char *key);

/**
 * Read a configuration value from ConfMan.
 * @param domain   Target domain name, or NULL / "" / "scummvm" for kApplicationDomain.
 * @param key      Configuration key name.
 * @param outValue Caller-allocated buffer to receive the null-terminated string value.
 * @param maxLen   Size of outValue buffer in bytes.
 * @return true if the key was found and copied to outValue.
 */
STAMMVM_API bool stammvm_config_get(const char *domain, const char *key, char *outValue, int maxLen);

/**
 * Set a configuration key/value pair in the given ConfMan domain.
 * @param domain Target domain name, or NULL / "" / "scummvm" for kApplicationDomain.
 * @param key    Configuration key name.
 * @param value  Configuration value string.
 */
STAMMVM_API void stammvm_config_set(const char *domain, const char *key, const char *value);

/**
 * Remove a configuration key from the given ConfMan domain (reverting to inherited default).
 * @param domain Target domain name, or NULL / "" / "scummvm" for kApplicationDomain.
 * @param key    Configuration key name.
 */
STAMMVM_API void stammvm_config_remove_key(const char *domain, const char *key);

/**
 * Flush all in-memory ConfMan domains to the configuration file on disk.
 */
STAMMVM_API void stammvm_config_flush(void);

/**
 * List existing save slots for a game target via its MetaEngine.
 * @param configPath Optional path to stammvm.ini (or NULL for default).
 * @param gameId     Target game ID (e.g. "samnmax", "queen").
 * @param engineId   Engine ID (e.g. "scumm", "queen").
 * @param gamePath   Path to game directory.
 * @param outSlots   Caller-allocated array of StammVM_SaveSlotInfo.
 * @param maxSlots   Maximum number of entries outSlots can hold.
 * @return Number of save slots written to outSlots.
 */
STAMMVM_API int stammvm_list_saves(const char *configPath, const char *gameId, const char *engineId, const char *gamePath, StammVM_SaveSlotInfo *outSlots, int maxSlots);

/**
 * Query engine-specific boolean GUI options for a game target via its MetaEngine.
 * Covers both MetaEngine::getExtraGuiOptions() (e.g. "original_gui", "originalsaveload", "alt_intro")
 * and custom CheckboxWidgets constructed by MetaEngine::buildEngineOptionsWidget() (e.g. SCI, Sword1, AGOS).
 * @param configPath Optional path to stammvm.ini (or NULL for default).
 * @param targetId   Target domain name in ConfMan (e.g. "samnmax", "sky").
 * @param engineId   Engine ID hint (e.g. "scumm", "sky").
 * @param gamePath   Optional path to game directory.
 * @param outOptions Caller-allocated array of StammVM_ExtraGuiOption.
 * @param maxOptions Maximum number of entries outOptions can hold.
 * @return Number of extra options written to outOptions.
 */
STAMMVM_API int stammvm_get_extra_gui_options(const char *configPath, const char *targetId, const char *engineId, const char *gamePath, StammVM_ExtraGuiOption *outOptions, int maxOptions);

/* ========================================================================= */
/* Threaded Game Session Runner API                                          */
/* ========================================================================= */

/**
 * Create a new game session runner for the given game.
 * @param launchConfig Launch parameters specifying game, engine, and path.
 * @return A new session handle, or NULL on failure.
 */
STAMMVM_API StammVM_Session *stammvm_session_create(const StammVM_LaunchConfig *launchConfig);

/**
 * Apply runtime settings (volumes, subtitles, aspect ratio, music driver) to a session.
 * Can be called before stammvm_session_start or live while the game is running.
 */
STAMMVM_API bool stammvm_session_apply_settings(StammVM_Session *session, const StammVM_RuntimeSettings *settings);

/**
 * Set the video presentation callback for receiving rendered game frames.
 */
STAMMVM_API void stammvm_session_set_frame_callback(StammVM_Session *session, StammVM_FrameCallback callback, void *userData);

/**
 * Poll the latest RGBA frame buffer from the running session in a thread-safe manner.
 * Useful for FFI hosts (such as Dart/Flutter) where cross-thread native callbacks cannot directly invoke UI rendering.
 * @param session          Active session handle.
 * @param outPixels        Caller-allocated RGBA pixel buffer (must hold at least maxPixels uint32_t elements).
 * @param maxPixels        Capacity of outPixels in uint32_t elements (e.g. 640 * 480).
 * @param outWidth         Receives current frame width.
 * @param outHeight        Receives current frame height.
 * @param inoutFrameSerial Pass last seen frame serial; updated to new serial when a new frame is copied.
 * @return true if a new frame was copied into outPixels, false if unchanged or unavailable.
 */
STAMMVM_API bool stammvm_session_poll_frame(StammVM_Session *session, uint32_t *outPixels, int maxPixels, int *outWidth, int *outHeight, uint32_t *inoutFrameSerial);

/**
 * Set the audio mix callback for consuming mixed PCM audio.
 */
STAMMVM_API void stammvm_session_set_audio_callback(StammVM_Session *session, StammVM_AudioCallback callback, void *userData);

/**
 * Set the log callback for receiving messages from this session.
 */
STAMMVM_API void stammvm_session_set_log_callback(StammVM_Session *session, StammVM_LogCallback callback, void *userData);

/**
 * Start the game session in an isolated worker thread.
 * @return true if successfully started, false otherwise.
 */
STAMMVM_API bool stammvm_session_start(StammVM_Session *session);

/**
 * Pause or resume execution of the running game session.
 */
STAMMVM_API void stammvm_session_set_paused(StammVM_Session *session, bool paused);

/**
 * Check if the session is currently paused.
 */
STAMMVM_API bool stammvm_session_is_paused(const StammVM_Session *session);

/**
 * Check if the session worker thread is currently running.
 */
STAMMVM_API bool stammvm_session_is_running(const StammVM_Session *session);

/**
 * Dispatch an input event (mouse, keyboard, or gamepad) into the game session.
 */
STAMMVM_API void stammvm_session_send_input(StammVM_Session *session, const StammVM_InputEvent *event);

/**
 * Check whether the active engine/game prefers direct/gamepad navigation
 * (e.g. grim, twine, freescape, ultima, hdb, crab, stark, or active keymaps with directional movement).
 */
STAMMVM_API bool stammvm_session_prefers_gamepad(StammVM_Session *session);

/**
 * Check whether the active engine currently permits saving game state.
 */
STAMMVM_API bool stammvm_session_can_save(StammVM_Session *session);

/**
 * Check whether the active engine currently permits loading game state.
 */
STAMMVM_API bool stammvm_session_can_load(StammVM_Session *session);

/**
 * Trigger an in-game save state (queued safely onto the engine worker thread).
 * @param slot Save slot index (e.g. 1-99).
 * @param desc Description string for the save.
 */
STAMMVM_API void stammvm_session_save_state(StammVM_Session *session, int slot, const char *desc);

/**
 * Trigger an in-game load state (queued safely onto the engine worker thread).
 * @param slot Save slot index.
 */
STAMMVM_API void stammvm_session_load_state(StammVM_Session *session, int slot);

/**
 * Poll whether the engine has requested an in-game modal dialog (e.g. MainMenuDialog via F5, or SaveLoadChooser).
 * @return StammVM_ModalRequestType (0 = none, 1 = main menu, 2 = save chooser, 3 = load chooser).
 */
STAMMVM_API int stammvm_session_poll_modal_request(StammVM_Session *session);

/**
 * Resolve a pending modal dialog request from the UI host.
 * @param session         Active session handle.
 * @param selectedSlot    Selected save/load slot (>= 0), or -1 if cancelled / resumed.
 * @param saveDescription Save name when resolving STAMMVM_MODAL_SAVE (or NULL).
 */
STAMMVM_API void stammvm_session_resolve_modal_request(StammVM_Session *session, int selectedSlot, const char *saveDescription);

/**
 * Request the running game to stop and join its worker thread.
 */
STAMMVM_API void stammvm_session_stop(StammVM_Session *session);

/**
 * Destroy the game session and free all associated resources.
 */
STAMMVM_API void stammvm_session_destroy(StammVM_Session *session);

#ifdef __cplusplus
}
#endif

#endif /* STAMMVM_API_H */
