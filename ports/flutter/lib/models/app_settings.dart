import '../theme/artwork_stage_palette.dart';
export '../theme/artwork_stage_palette.dart' show StageColorMode;

class AppSettings {
  final bool fullscreen;
  final bool aspectRatio;
  final bool filtering;
  final String stretchMode; // 'fit', 'stretch', 'pixel-perfect'
  final int musicVolume; // 0 - 255
  final int sfxVolume; // 0 - 255
  final String executablePath;
  final bool mute;
  final bool subtitles;
  final String musicDriver;
  final StageColorMode stageColorMode;
  final String steamGridDbApiKey;
  final bool autoFetchArtwork;

  const AppSettings({
    this.fullscreen = false,
    this.aspectRatio = true,
    this.filtering = false,
    this.stretchMode = 'fit',
    this.musicVolume = 192,
    this.sfxVolume = 192,
    this.executablePath = '',
    this.mute = false,
    this.subtitles = true,
    this.musicDriver = 'default',
    this.stageColorMode = StageColorMode.neutralBleed,
    this.steamGridDbApiKey = '',
    this.autoFetchArtwork = true,
  });

  String? get binaryPath => executablePath.isEmpty ? null : executablePath;

  AppSettings copyWith({
    bool? fullscreen,
    bool? aspectRatio,
    bool? filtering,
    String? stretchMode,
    int? musicVolume,
    int? sfxVolume,
    String? executablePath,
    bool? mute,
    bool? subtitles,
    String? musicDriver,
    StageColorMode? stageColorMode,
    String? steamGridDbApiKey,
    bool? autoFetchArtwork,
  }) {
    return AppSettings(
      fullscreen: fullscreen ?? this.fullscreen,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      filtering: filtering ?? this.filtering,
      stretchMode: stretchMode ?? this.stretchMode,
      musicVolume: musicVolume ?? this.musicVolume,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      executablePath: executablePath ?? this.executablePath,
      mute: mute ?? this.mute,
      subtitles: subtitles ?? this.subtitles,
      musicDriver: musicDriver ?? this.musicDriver,
      stageColorMode: stageColorMode ?? this.stageColorMode,
      steamGridDbApiKey: steamGridDbApiKey ?? this.steamGridDbApiKey,
      autoFetchArtwork: autoFetchArtwork ?? this.autoFetchArtwork,
    );
  }

  List<String> buildCommandLineArgs({required String gameId, required String gamePath}) {
    final args = <String>[];
    args.add(fullscreen ? '-f' : '-F');
    args.add(aspectRatio ? '--aspect-ratio' : '--no-aspect-ratio');
    args.add(filtering ? '--filtering' : '--no-filtering');
    args.add('--stretch-mode=$stretchMode');
    if (mute) {
      args.add('--mute');
    }
    if (subtitles) {
      args.add('-n');
    }
    if (musicDriver.isNotEmpty && musicDriver != 'default') {
      args.add('--music-driver=$musicDriver');
    }
    if (gamePath.isNotEmpty) {
      args.addAll(['-p', gamePath]);
    }
    if (gameId.isNotEmpty) {
      args.add(gameId);
    }
    return args;
  }
}
