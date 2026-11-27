import 'dart:io';

import 'package:ffigen/ffigen.dart';

void main() {
  final packageRoot = Platform.script.resolve('../');
  FfiGenerator(
    headers: Headers(
      entryPoints: [packageRoot.resolve('third_party/stammvm/stammvm_api.h')],
    ),
    functions: Functions.includeSet({
      'stammvm_init',
      'stammvm_shutdown',
      'stammvm_get_version',
      'stammvm_detect_games',
      'stammvm_list_targets',
      'stammvm_add_game_target',
      'stammvm_remove_game_target',
      'stammvm_config_has_key',
      'stammvm_config_get',
      'stammvm_config_set',
      'stammvm_config_remove_key',
      'stammvm_config_flush',
      'stammvm_list_saves',
      'stammvm_get_extra_gui_options',
      'stammvm_session_create',
      'stammvm_session_apply_settings',
      'stammvm_session_set_frame_callback',
      'stammvm_session_poll_frame',
      'stammvm_session_set_audio_callback',
      'stammvm_session_set_log_callback',
      'stammvm_session_start',
      'stammvm_session_set_paused',
      'stammvm_session_is_paused',
      'stammvm_session_is_running',
      'stammvm_session_send_input',
      'stammvm_session_can_save',
      'stammvm_session_can_load',
      'stammvm_session_save_state',
      'stammvm_session_load_state',
      'stammvm_session_poll_modal_request',
      'stammvm_session_resolve_modal_request',
      'stammvm_session_stop',
      'stammvm_session_destroy',
    }),
    structs: Structs.includeSet({
      'StammVM_Config',
      'StammVM_DetectedGame',
      'StammVM_LaunchConfig',
      'StammVM_RuntimeSettings',
      'StammVM_SaveSlotInfo',
      'StammVM_ExtraGuiOption',
      'StammVM_FrameDimensions',
      'StammVM_InputEvent',
      'StammVM_Session',
    }),
    enums: Enums.includeSet({
      'StammVM_ModalRequestType',
      'StammVM_InputEventType',
    }),
    output: Output(
      dartFile: packageRoot.resolve('lib/src/third_party/stammvm_api.g.dart'),
      style: const DynamicLibraryBindings(
        wrapperName: 'StammVmBindings',
        wrapperDocComment: 'FFI bindings to stammvm_core (stammvm_api.h).',
      ),
    ),
  ).generate();
}
