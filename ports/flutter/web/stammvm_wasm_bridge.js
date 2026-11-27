/**
 * StammVM WebAssembly Bridge
 *
 * Loads wasm/stammvm_core.js (Emscripten MODULARIZE=1, EXPORT_NAME=createStammVMModule),
 * mounts IDBFS at /saves with automatic IndexedDB synchronization, and exposes
 * window.StammVMWasm for Flutter Web (dart:js_interop).
 */
(function (globalScope) {
  'use strict';

  const MAX_PIXELS = 1280 * 960;
  const MAX_SAVE_SLOTS = 32;
  const SAVE_SLOT_INFO_SIZE = 1284; // int32 slot (4) + char[256] (256) + char[1024] (1024)

  let moduleInstance = null;
  let loadPromise = null;
  let lastError = null;
  let idbfsMounted = false;
  let idbfsSyncing = false;

  // Persistent Wasm scratch buffers for zero-churn per-frame polling & input
  let pixelBufferPtr = 0;
  let widthPtr = 0;
  let heightPtr = 0;
  let serialPtr = 0;
  let inputEventPtr = 0;

  function loadScript(src) {
    return new Promise((resolve, reject) => {
      const existing = document.querySelector(`script[src="${src}"]`);
      if (existing) {
        if (typeof globalScope.createStammVMModule === 'function') {
          resolve();
          return;
        }
        existing.addEventListener('load', () => resolve(), { once: true });
        existing.addEventListener(
          'error',
          () => reject(new Error(`Failed to load script: ${src}`)),
          { once: true }
        );
        return;
      }

      const script = document.createElement('script');
      script.src = src;
      script.async = true;
      script.onload = () => resolve();
      script.onerror = () =>
        reject(new Error(`WebAssembly core not found at ${src}`));
      document.head.appendChild(script);
    });
  }

  function allocUtf8(M, str) {
    if (str === null || str === undefined || str === '') {
      return 0;
    }
    const len = M.lengthBytesUTF8(str) + 1;
    const ptr = M._malloc(len);
    M.stringToUTF8(str, ptr, len);
    return ptr;
  }

  function freePtr(M, ptr) {
    if (ptr) {
      M._free(ptr);
    }
  }

  function ensureScratchBuffers(M) {
    if (!pixelBufferPtr) {
      pixelBufferPtr = M._malloc(MAX_PIXELS * 4);
    }
    if (!widthPtr) {
      widthPtr = M._malloc(4);
    }
    if (!heightPtr) {
      heightPtr = M._malloc(4);
    }
    if (!serialPtr) {
      serialPtr = M._malloc(4);
    }
    if (!inputEventPtr) {
      inputEventPtr = M._malloc(28); // 7 x int32
    }
  }

  function mountIdbfs(M) {
    return new Promise((resolve) => {
      if (idbfsMounted || !M.FS || !M.IDBFS) {
        resolve(false);
        return;
      }
      try {
        try {
          M.FS.mkdir('/saves');
        } catch (_) {
          // Directory may already exist
        }
        M.FS.mount(M.IDBFS, {}, '/saves');
        idbfsMounted = true;
        M.FS.syncfs(true, (err) => {
          if (err) {
            console.warn('[StammVMWasm] IDBFS initial sync error:', err);
            resolve(false);
          } else {
            resolve(true);
          }
        });
      } catch (err) {
        console.warn('[StammVMWasm] Failed to mount IDBFS:', err);
        resolve(false);
      }
    });
  }

  function syncSavesToIndexedDB() {
    return new Promise((resolve) => {
      if (!moduleInstance || !idbfsMounted || !moduleInstance.FS) {
        resolve(false);
        return;
      }
      if (idbfsSyncing) {
        resolve(true);
        return;
      }
      idbfsSyncing = true;
      moduleInstance.FS.syncfs(false, (err) => {
        idbfsSyncing = false;
        if (err) {
          console.warn('[StammVMWasm] IDBFS persist error:', err);
          resolve(false);
        } else {
          resolve(true);
        }
      });
    });
  }

  async function ensureLoaded(wasmScriptUrl) {
    if (moduleInstance) {
      return true;
    }
    if (loadPromise) {
      return loadPromise;
    }

    const scriptPath = wasmScriptUrl || 'wasm/stammvm_core.js';
    loadPromise = (async () => {
      try {
        if (typeof globalScope.createStammVMModule !== 'function') {
          await loadScript(scriptPath);
        }
        if (typeof globalScope.createStammVMModule !== 'function') {
          throw new Error('createStammVMModule factory not exported');
        }

        const baseDir = scriptPath.substring(0, scriptPath.lastIndexOf('/') + 1);
        moduleInstance = await globalScope.createStammVMModule({
          locateFile: (path) => `${baseDir}${path}`,
          print: (text) => console.log('[StammVM]', text),
          printErr: (text) => console.warn('[StammVM]', text),
        });

        ensureScratchBuffers(moduleInstance);
        await mountIdbfs(moduleInstance);
        lastError = null;
        return true;
      } catch (err) {
        lastError = err ? String(err.message || err) : 'Unknown Wasm load error';
        console.warn('[StammVMWasm] Load failed:', lastError);
        loadPromise = null;
        return false;
      }
    })();

    return loadPromise;
  }

  function init(configPath, savePath, extraPath) {
    const M = moduleInstance;
    if (!M || !M._stammvm_init) return false;

    const cfgPtr = M._malloc(12); // 3 x const char*
    const cfgPathPtr = allocUtf8(M, configPath || '/saves/stammvm.ini');
    const savePathPtr = allocUtf8(M, savePath || '/saves');
    const extraPathPtr = allocUtf8(M, extraPath || '/game');

    try {
      M.setValue(cfgPtr + 0, cfgPathPtr, 'i32');
      M.setValue(cfgPtr + 4, savePathPtr, 'i32');
      M.setValue(cfgPtr + 8, extraPathPtr, 'i32');
      return Boolean(M._stammvm_init(cfgPtr));
    } finally {
      freePtr(M, extraPathPtr);
      freePtr(M, savePathPtr);
      freePtr(M, cfgPathPtr);
      freePtr(M, cfgPtr);
    }
  }

  function shutdown() {
    const M = moduleInstance;
    if (!M || !M._stammvm_shutdown) return;
    M._stammvm_shutdown();
    syncSavesToIndexedDB();
  }

  function getVersion() {
    const M = moduleInstance;
    if (!M || !M._stammvm_get_version) return '';
    const ptr = M._stammvm_get_version();
    return ptr ? M.UTF8ToString(ptr) : '';
  }

  function sessionCreate(
    gameId,
    engineId,
    gamePath,
    platform,
    extra,
    configPath,
    loadInitialSaveSlot,
    initialSaveSlot
  ) {
    const M = moduleInstance;
    if (!M || !M._stammvm_session_create) return 0;

    // StammVM_LaunchConfig (wasm32): 6 pointers (24B) + bool (1B + 3B pad) + int32 (4B) = 32B
    const cfgPtr = M._malloc(32);
    const gameIdPtr = allocUtf8(M, gameId || '');
    const engineIdPtr = allocUtf8(M, engineId || '');
    const gamePathPtr = allocUtf8(M, gamePath || '/game');
    const platformPtr = allocUtf8(M, platform || 'DOS');
    const extraPtr = allocUtf8(M, extra || '');
    const cfgPathPtr = allocUtf8(M, configPath || '/saves/stammvm.ini');

    try {
      M.setValue(cfgPtr + 0, gameIdPtr, 'i32');
      M.setValue(cfgPtr + 4, engineIdPtr, 'i32');
      M.setValue(cfgPtr + 8, gamePathPtr, 'i32');
      M.setValue(cfgPtr + 12, platformPtr, 'i32');
      M.setValue(cfgPtr + 16, extraPtr, 'i32');
      M.setValue(cfgPtr + 20, cfgPathPtr, 'i32');
      M.setValue(cfgPtr + 24, loadInitialSaveSlot ? 1 : 0, 'i8');
      M.setValue(cfgPtr + 28, initialSaveSlot | 0, 'i32');

      ensureScratchBuffers(M);
      M.setValue(serialPtr, 0, 'i32');

      return M._stammvm_session_create(cfgPtr) | 0;
    } finally {
      freePtr(M, cfgPathPtr);
      freePtr(M, extraPtr);
      freePtr(M, platformPtr);
      freePtr(M, gamePathPtr);
      freePtr(M, engineIdPtr);
      freePtr(M, gameIdPtr);
      freePtr(M, cfgPtr);
    }
  }

  function sessionApplySettings(
    sessionPtr,
    masterVolume,
    musicVolume,
    sfxVolume,
    speechVolume,
    muteAll,
    subtitles,
    speechMute,
    talkspeed,
    aspectRatioCorrection,
    fullscreen,
    filtering,
    stretchMode,
    musicDriver
  ) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_apply_settings) return false;

    // StammVM_RuntimeSettings (wasm32): 36 bytes
    const rtPtr = M._malloc(36);
    const driverPtr = allocUtf8(M, musicDriver || 'auto');

    try {
      M.setValue(rtPtr + 0, masterVolume | 0, 'i32');
      M.setValue(rtPtr + 4, musicVolume | 0, 'i32');
      M.setValue(rtPtr + 8, sfxVolume | 0, 'i32');
      M.setValue(rtPtr + 12, speechVolume | 0, 'i32');
      M.setValue(rtPtr + 16, muteAll ? 1 : 0, 'i8');
      M.setValue(rtPtr + 17, subtitles ? 1 : 0, 'i8');
      M.setValue(rtPtr + 18, speechMute ? 1 : 0, 'i8');
      M.setValue(rtPtr + 20, talkspeed | 0, 'i32');
      M.setValue(rtPtr + 24, aspectRatioCorrection ? 1 : 0, 'i8');
      M.setValue(rtPtr + 25, fullscreen ? 1 : 0, 'i8');
      M.setValue(rtPtr + 26, filtering ? 1 : 0, 'i8');
      M.setValue(rtPtr + 28, stretchMode | 0, 'i32');
      M.setValue(rtPtr + 32, driverPtr, 'i32');
      return Boolean(M._stammvm_session_apply_settings(sessionPtr, rtPtr));
    } finally {
      freePtr(M, driverPtr);
      freePtr(M, rtPtr);
    }
  }

  function sessionStart(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_start) return false;
    return Boolean(M._stammvm_session_start(sessionPtr));
  }

  function sessionSetPaused(sessionPtr, paused) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_set_paused) return;
    M._stammvm_session_set_paused(sessionPtr, paused ? 1 : 0);
  }

  function sessionIsPaused(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_is_paused) return false;
    return Boolean(M._stammvm_session_is_paused(sessionPtr));
  }

  function sessionIsRunning(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_is_running) return false;
    return Boolean(M._stammvm_session_is_running(sessionPtr));
  }

  function sessionPollFrame(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_poll_frame) return null;
    ensureScratchBuffers(M);

    const updated = M._stammvm_session_poll_frame(
      sessionPtr,
      pixelBufferPtr,
      MAX_PIXELS,
      widthPtr,
      heightPtr,
      serialPtr
    );
    if (!updated) return null;

    const width = M.getValue(widthPtr, 'i32');
    const height = M.getValue(heightPtr, 'i32');
    if (width <= 0 || height <= 0 || width * height > MAX_PIXELS) {
      return null;
    }

    const byteCount = width * height * 4;
    const pixels = new Uint8Array(
      M.HEAPU8.buffer,
      pixelBufferPtr,
      byteCount
    ).slice();

    return { width, height, pixels };
  }

  function sessionPushInput(
    sessionPtr,
    type,
    x,
    y,
    button,
    keycode,
    ascii,
    modifiers
  ) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_send_input) return;
    ensureScratchBuffers(M);

    M.setValue(inputEventPtr + 0, type | 0, 'i32');
    M.setValue(inputEventPtr + 4, x | 0, 'i32');
    M.setValue(inputEventPtr + 8, y | 0, 'i32');
    M.setValue(inputEventPtr + 12, button | 0, 'i32');
    M.setValue(inputEventPtr + 16, keycode | 0, 'i32');
    M.setValue(inputEventPtr + 20, ascii | 0, 'i32');
    M.setValue(inputEventPtr + 24, modifiers | 0, 'i32');
    M._stammvm_session_send_input(sessionPtr, inputEventPtr);
  }

  function sessionCanSave(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_can_save) return false;
    return Boolean(M._stammvm_session_can_save(sessionPtr));
  }

  function sessionCanLoad(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_can_load) return false;
    return Boolean(M._stammvm_session_can_load(sessionPtr));
  }

  function sessionSaveState(sessionPtr, slot, description) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_save_state) return;
    const descPtr = allocUtf8(M, description || `Slot ${slot}`);
    try {
      M._stammvm_session_save_state(sessionPtr, slot | 0, descPtr);
      setTimeout(syncSavesToIndexedDB, 400);
    } finally {
      freePtr(M, descPtr);
    }
  }

  function sessionLoadState(sessionPtr, slot) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_load_state) return;
    M._stammvm_session_load_state(sessionPtr, slot | 0);
  }

  function sessionPollModalRequest(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_poll_modal_request) return 0;
    return M._stammvm_session_poll_modal_request(sessionPtr) | 0;
  }

  function sessionResolveModalRequest(sessionPtr, selectedSlot, saveDescription) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_resolve_modal_request) return;
    const descPtr = allocUtf8(M, saveDescription || '');
    try {
      M._stammvm_session_resolve_modal_request(
        sessionPtr,
        selectedSlot | 0,
        descPtr
      );
      if (selectedSlot >= 0) {
        setTimeout(syncSavesToIndexedDB, 400);
      }
    } finally {
      freePtr(M, descPtr);
    }
  }

  function listSaves(configPath, gameId, engineId, gamePath) {
    const M = moduleInstance;
    if (!M || !M._stammvm_list_saves) return [];

    const cfgPathPtr = allocUtf8(M, configPath || '/saves/stammvm.ini');
    const gameIdPtr = allocUtf8(M, gameId || '');
    const engineIdPtr = allocUtf8(M, engineId || '');
    const gamePathPtr = allocUtf8(M, gamePath || '/game');
    const slotsPtr = M._malloc(SAVE_SLOT_INFO_SIZE * MAX_SAVE_SLOTS);

    try {
      const count = M._stammvm_list_saves(
        cfgPathPtr,
        gameIdPtr,
        engineIdPtr,
        gamePathPtr,
        slotsPtr,
        MAX_SAVE_SLOTS
      );
      const results = [];
      for (let i = 0; i < count; i++) {
        const base = slotsPtr + i * SAVE_SLOT_INFO_SIZE;
        const slot = M.getValue(base, 'i32');
        const description = M.UTF8ToString(base + 4, 256);
        const thumbnailPath = M.UTF8ToString(base + 260, 1024);
        results.push({ slot, description, thumbnailPath });
      }
      return results;
    } finally {
      freePtr(M, slotsPtr);
      freePtr(M, gamePathPtr);
      freePtr(M, engineIdPtr);
      freePtr(M, gameIdPtr);
      freePtr(M, cfgPathPtr);
    }
  }

  function sessionStop(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_stop) return;
    M._stammvm_session_stop(sessionPtr);
    syncSavesToIndexedDB();
  }

  function sessionDestroy(sessionPtr) {
    const M = moduleInstance;
    if (!M || !sessionPtr || !M._stammvm_session_destroy) return;
    M._stammvm_session_destroy(sessionPtr);
  }

  globalScope.StammVMWasm = {
    ensureLoaded,
    isReady: () => Boolean(moduleInstance),
    getLastError: () => lastError,
    syncSaves: syncSavesToIndexedDB,
    init,
    shutdown,
    getVersion,
    sessionCreate,
    sessionApplySettings,
    sessionStart,
    sessionSetPaused,
    sessionIsPaused,
    sessionIsRunning,
    sessionPollFrame,
    sessionPushInput,
    sessionSendInput: sessionPushInput,
    sessionCanSave,
    sessionCanLoad,
    sessionSaveState,
    sessionLoadState,
    sessionPollModalRequest,
    sessionResolveModalRequest,
    listSaves,
    sessionStop,
    sessionDestroy,
  };
})(window);
