class LaunchResult {
  final bool success;
  final String message;
  final int? pid;
  final String commandLine;

  const LaunchResult({
    required this.success,
    required this.message,
    this.pid,
    required this.commandLine,
  });
}

