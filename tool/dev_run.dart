// Runs the app for development with hot reload on save.
//
//   dart tool/dev_run.dart [--device <id>] [--avd <name>] [--env <file>] [--server-dir <dir>]
//
// `dev.bat` at the repo root starts this after the server and Android Studio;
// it also works on its own. What it does:
//
//  1. Picks the device: --device, else the running emulator of --avd, else
//     any running emulator, else it boots --avd and waits for it.
//  2. Waits (up to 90 s) for the backend named in the env file, so the app's
//     first requests do not land on a server that is still compiling.
//  3. Runs `flutter run --machine` and drives it over the daemon protocol:
//     saving a .dart file under lib/ hot reloads, saving an .arb file
//     regenerates the translations first, and an asset change reloads too.
//     Keys: r reload, R restart, q quit, h help.
//
// It only uses dart:io, so it runs without `pub get`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final options = _Options.parse(args);
  if (options.help) {
    stdout.writeln(_usage);
    return;
  }
  final root = Directory.current.path;
  if (!File(_join(root, 'pubspec.yaml')).existsSync()) {
    _fail('Run this from the app folder (the one with pubspec.yaml).');
  }

  final env = File(_join(root, options.env));
  if (!env.existsSync()) {
    _fail(
      'No ${options.env}. Copy env${Platform.pathSeparator}example.json to it and fill in API_BASE_URL '
      '(http://10.0.2.2:3000/api/mobile/v1 reaches this PC from the Android emulator).',
    );
  }
  final apiBase = _readApiBase(env);

  if (options.serverDir != null) _warnIfProductionDatabase(options.serverDir!);

  final device = await _pickDevice(options);
  if (apiBase != null) await _waitForServer(apiBase);

  final runner = _AppRunner(root: root, device: device, envFile: options.env);
  // Explicit: the file watchers and the keyboard would keep it alive.
  exit(await runner.run());
}

const _usage = '''
Runs the app with hot reload on save.

  dart tool/dev_run.dart [options]

  --device <id>        Run on this device (see `flutter devices`).
  --avd <name>         Emulator to use or boot (default: Pixel_8_Pro).
  --env <file>         Build settings (default: env/dev.emulator.json).
  --server-dir <dir>   The backend checkout, to warn when its .env uses the
                       production database.
  -h, --help           This text.

Keys while it runs: r hot reload / R hot restart / q quit / h help''';

class _Options {
  _Options({this.device, required this.avd, required this.env, this.serverDir, this.help = false});

  factory _Options.parse(List<String> args) {
    String? value(String name) {
      final at = args.indexOf(name);
      if (at < 0 || at + 1 >= args.length) return null;
      final v = args[at + 1].trim();
      return v.isEmpty ? null : v;
    }

    String? fromEnv(String name) {
      final v = Platform.environment[name]?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    return _Options(
      device: value('--device') ?? fromEnv('DEV_DEVICE'),
      avd: value('--avd') ?? fromEnv('DEV_AVD') ?? 'Pixel_8_Pro',
      env: value('--env') ?? fromEnv('DEV_ENV') ?? 'env/dev.emulator.json',
      serverDir: value('--server-dir') ?? fromEnv('DEV_SERVER_DIR'),
      help: args.contains('-h') || args.contains('--help'),
    );
  }

  final String? device;
  final String avd;
  final String env;
  final String? serverDir;
  final bool help;
}

// ── Output ─────────────────────────────────────────────────────────────────

final _ansi = stdout.supportsAnsiEscapes;
String _paint(String text, String code) => _ansi ? '\x1B[${code}m$text\x1B[0m' : text;
void _say(String text) => stdout.writeln(_paint('[dev] ', '36') + text);
void _warn(String text) => stdout.writeln(_paint('[dev] $text', '33'));

Never _fail(String text) {
  stderr.writeln(_paint('[dev] $text', '31'));
  exit(1);
}

String _join(String a, String b) => '$a${Platform.pathSeparator}${b.replaceAll('/', Platform.pathSeparator)}';

// ── Server ─────────────────────────────────────────────────────────────────

/// The API base from the env file, as this PC reaches it: the emulator's
/// 10.0.2.2 is this machine's localhost.
String? _readApiBase(File env) {
  try {
    final json = jsonDecode(env.readAsStringSync());
    if (json is! Map) return null;
    final url = json['API_BASE_URL'];
    if (url is! String || url.isEmpty) return null;
    return url.replaceFirst('//10.0.2.2', '//localhost');
  } catch (_) {
    return null;
  }
}

/// Says so when the backend's local .env points at the same database as its
/// .env.prod: then "dev" reads and writes the live shop.
void _warnIfProductionDatabase(String serverDir) {
  String? database(String name) {
    final file = File(_join(serverDir, name));
    if (!file.existsSync()) return null;
    for (final line in file.readAsLinesSync()) {
      final match = RegExp(r'^\s*DATABASE_URL\s*=\s*"?([^"\s]+)').firstMatch(line);
      if (match != null) {
        // Host and database name only; never the credentials.
        final url = match.group(1)!.replaceFirst(RegExp(r'^[a-z+]+://([^@/]*@)?'), '');
        return url.split('?').first;
      }
    }
    return null;
  }

  final dev = database('.env');
  final prod = database('.env.prod');
  if (dev != null && dev == prod) {
    _warn('The server\'s .env uses the PRODUCTION database ($dev).');
    _warn('Anything you create or change in the app now changes the live shop.');
  }
}

Future<void> _waitForServer(String apiBase) async {
  final url = Uri.parse('$apiBase/config');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  try {
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    var announced = false;
    while (DateTime.now().isBefore(deadline)) {
      try {
        final request = await client.getUrl(url);
        final response = await request.close().timeout(const Duration(seconds: 60));
        await response.drain<void>();
        if (announced) stdout.writeln();
        _say('Server is up: ${url.origin} (HTTP ${response.statusCode}).');
        return;
      } catch (_) {
        if (!announced) {
          stdout.write('${_paint('[dev] ', '36')}Waiting for the server at ${url.origin} ');
          announced = true;
        } else {
          stdout.write('.');
        }
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    }
    stdout.writeln();
    _warn('The server did not answer in 90 s; starting the app anyway (it works from its cache).');
  } finally {
    client.close(force: true);
  }
}

// ── Device ─────────────────────────────────────────────────────────────────

String get _adb {
  final sdk = Platform.environment['ANDROID_HOME'] ??
      Platform.environment['ANDROID_SDK_ROOT'] ??
      _join(Platform.environment['LOCALAPPDATA'] ?? '', 'Android/Sdk');
  final path = _join(sdk, Platform.isWindows ? 'platform-tools/adb.exe' : 'platform-tools/adb');
  return File(path).existsSync() ? path : 'adb';
}

Future<List<Map<String, Object?>>> _androidDevices() async {
  final result = await Process.run('flutter', ['devices', '--machine'], runInShell: true);
  final out = result.stdout.toString();
  final start = out.indexOf('[');
  if (start < 0) return const [];
  try {
    final list = jsonDecode(out.substring(start)) as List<Object?>;
    return [
      for (final d in list)
        if (d is Map && '${d['targetPlatform']}'.startsWith('android')) d.cast<String, Object?>(),
    ];
  } catch (_) {
    return const [];
  }
}

/// The AVD an emulator was started from, or null for anything else.
Future<String?> _avdName(String id) async {
  try {
    final result = await Process.run(_adb, ['-s', id, 'emu', 'avd', 'name']);
    final name = result.stdout.toString().split(RegExp(r'\r?\n')).first.trim();
    return result.exitCode == 0 && name.isNotEmpty ? name : null;
  } catch (_) {
    return null;
  }
}

Future<String> _pickDevice(_Options options) async {
  if (options.device != null) {
    _say('Device: ${options.device} (as asked).');
    return options.device!;
  }
  var devices = await _androidDevices();
  String? chosen = await _emulatorOf(devices, options.avd);
  if (chosen != null) return chosen;

  _say('Starting the ${options.avd} emulator...');
  await Process.run('flutter', ['emulators', '--launch', options.avd], runInShell: true);
  final deadline = DateTime.now().add(const Duration(minutes: 3));
  while (DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(seconds: 4));
    devices = await _androidDevices();
    chosen = await _emulatorOf(devices, options.avd, quiet: true);
    if (chosen != null) {
      await _waitForBoot(chosen);
      return chosen;
    }
  }
  // No emulator came up: any Android device is better than nothing.
  if (devices.isNotEmpty) {
    final id = '${devices.first['id']}';
    _warn('${options.avd} did not start; using ${devices.first['name']} ($id).');
    return id;
  }
  _fail('No Android device. Start one from Android Studio (Device Manager), or pass --device.');
}

/// The running emulator made from [avd], else any running emulator.
Future<String?> _emulatorOf(List<Map<String, Object?>> devices, String avd, {bool quiet = false}) async {
  final emulators = devices.where((d) => d['emulator'] == true).toList();
  for (final d in emulators) {
    if (await _avdName('${d['id']}') == avd) {
      if (!quiet) _say('Device: $avd (${d['id']}), already running.');
      return '${d['id']}';
    }
  }
  if (emulators.isEmpty) return null;
  final d = emulators.first;
  if (!quiet) _say('Device: ${d['name']} (${d['id']}), the emulator already running.');
  return '${d['id']}';
}

Future<void> _waitForBoot(String id) async {
  _say('Waiting for $id to finish booting...');
  for (var i = 0; i < 60; i++) {
    final result = await Process.run(_adb, ['-s', id, 'shell', 'getprop', 'sys.boot_completed']);
    if (result.stdout.toString().trim() == '1') return;
    await Future<void>.delayed(const Duration(seconds: 2));
  }
}

// ── The app ────────────────────────────────────────────────────────────────

/// `flutter run --machine`, driven over the daemon protocol so a save can
/// ask for a reload (Windows has no signals to send `flutter run` instead).
class _AppRunner {
  _AppRunner({required this.root, required this.device, required this.envFile});

  final String root;
  final String device;
  final String envFile;

  late Process _flutter;

  /// Everything `flutter run` said, unfiltered, for when something goes
  /// wrong: build/dev_run.log.
  late final IOSink _log = () {
    final file = File(_join(root, 'build/dev_run.log'));
    file.parent.createSync(recursive: true);
    return file.openWrite();
  }();
  String? _appId;

  /// Set once the app is up. `flutter run` regenerates the translations as it
  /// builds, and a reload asked for before then fails ("Device
  /// initialization has not completed").
  var _started = false;
  var _nextId = 1;
  final _pending = <int, (String, Stopwatch)>{};
  Timer? _debounce;
  String? _changed;
  var _fullRestartQueued = false;
  var _busy = false;
  var _again = false;
  var _generating = false;
  var _quitting = false;

  /// `flutter run` said it lost the device. That is adb restarting, most
  /// often Android Studio stopping it as it closes, and the app is fine:
  /// run again rather than leave the developer without hot reload.
  var _lostDevice = false;

  Future<int> run() async {
    _watch();
    _listenToKeys();
    ProcessSignal.sigint.watch().listen((_) => _quit());

    var code = 0;
    for (var attempt = 0;; attempt++) {
      code = await _runOnce(first: attempt == 0);
      if (_quitting || !_lostDevice) break;
      if (attempt == 5) {
        _warn('Lost the device too many times in a row; stopping.');
        break;
      }
      _warn('Lost the connection to $device (adb restarted, for example Android Studio closing). Reconnecting...');
      if (!await _waitForDevice()) {
        _warn('$device did not come back.');
        break;
      }
    }
    _debounce?.cancel();
    _restoreConsole();
    _say('Stopped.');
    return code;
  }

  Future<int> _runOnce({required bool first}) async {
    _appId = null;
    _started = false;
    _lostDevice = false;
    _busy = false;
    _again = false;
    _pending.clear();
    _say(first ? 'Building and installing (the first build takes a few minutes)...' : 'Running again...');
    _flutter = await Process.start(
      'flutter',
      ['run', '--machine', '-d', device, '--dart-define-from-file=$envFile'],
      workingDirectory: root,
      runInShell: true,
    );
    _flutter.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      _log.writeln(line);
      _onLine(line);
    });
    _flutter.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      _log.writeln('stderr: $line');
      _noticeLostDevice(line);
      stderr.writeln(line);
    });
    return _flutter.exitCode;
  }

  void _noticeLostDevice(String text) {
    if (text.contains('Lost connection to device')) _lostDevice = true;
  }

  /// Until adb lists [device] again (it restarts the server on demand).
  Future<bool> _waitForDevice() async {
    for (var i = 0; i < 60; i++) {
      try {
        final result = await Process.run(_adb, ['-s', device, 'get-state']);
        if (result.stdout.toString().trim() == 'device') return true;
      } catch (_) {}
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  /// Windows runs `flutter` through cmd, so killing the process we started
  /// would leave flutter itself running: take the whole tree.
  void _kill() {
    if (Platform.isWindows) {
      Process.runSync('taskkill', ['/PID', '${_flutter.pid}', '/T', '/F']);
    } else {
      _flutter.kill();
    }
  }

  /// The console's echo and line editing are shared with the shell that
  /// started this, so they go back the way they were.
  void _restoreConsole() {
    try {
      stdin.lineMode = true;
      stdin.echoMode = true;
    } catch (_) {}
  }

  // Daemon output: JSON wrapped in [ ], one message per line.
  void _onLine(String line) {
    final trimmed = line.trim();
    _noticeLostDevice(trimmed);
    if (!(trimmed.startsWith('[{') && trimmed.endsWith('}]'))) {
      if (trimmed.isNotEmpty && !_isPubNoise(trimmed) && !_isDeviceNoise(trimmed)) stdout.writeln(line);
      return;
    }
    List<Object?> messages;
    try {
      messages = jsonDecode(trimmed) as List<Object?>;
    } catch (_) {
      stdout.writeln(line);
      return;
    }
    for (final message in messages.whereType<Map<Object?, Object?>>()) {
      _onMessage(message.cast<String, Object?>());
    }
  }

  /// Android's own log lines for the app (FlutterJNI, Surface, Choreographer):
  /// dozens a second, and they buried "App is running" and every reload
  /// result. The app's own output (tag `flutter`) and errors still show;
  /// DEV_VERBOSE=1 shows the rest, and build/dev_run.log always has it.
  static final _verbose = Platform.environment['DEV_VERBOSE'] == '1';
  static final _logcatLine = RegExp(r'^([VDIWEF])/([^(]+)\(\s*\d+\):');
  static bool _isDeviceNoise(String line) {
    if (_verbose) return false;
    final match = _logcatLine.firstMatch(line);
    if (match == null) return false;
    final level = match.group(1);
    final tag = match.group(2)!.trim();
    return tag != 'flutter' && level != 'E' && level != 'F';
  }

  /// `pub get`'s list of newer versions, printed before every run.
  static bool _isPubNoise(String line) =>
      RegExp(r'^\S+ \S+ \(\S+ available\)$').hasMatch(line) ||
      line.startsWith('Resolving dependencies') ||
      line.startsWith('Downloading packages') ||
      line.contains('packages have newer versions') ||
      line.startsWith('Try `flutter pub outdated`');

  void _onMessage(Map<String, Object?> message) {
    final params = (message['params'] as Map?)?.cast<String, Object?>() ?? const {};
    switch (message['event']) {
      case 'app.start':
        _appId = params['appId'] as String?;
      case 'app.started':
        _started = true;
        _say(_paint('App is running on $device.', '32'));
        _say('Save a file under lib/ to hot reload. Keys: r reload / R restart / q quit / h help');
      case 'app.log':
        final log = '${params['log'] ?? ''}';
        if (log.isNotEmpty) stdout.writeln(params['error'] == true ? _paint(log, '31') : log);
      case 'app.progress':
        final text = params['message'];
        if (text is String && text.isNotEmpty && params['finished'] != true) _say(text);
      case 'daemon.logMessage':
        final level = params['level'];
        final text = '${params['message'] ?? ''}';
        if (text.isEmpty) break;
        stdout.writeln(level == 'error' ? _paint(text, '31') : level == 'warning' ? _paint(text, '33') : text);
      case 'app.stop':
        if (params['error'] != null) stderr.writeln(_paint('${params['error']}', '31'));
      case null:
        _onResponse(message);
    }
  }

  void _onResponse(Map<String, Object?> message) {
    final id = message['id'];
    if (id is! int) return;
    final pending = _pending.remove(id);
    if (pending == null) return;
    final (what, clock) = pending;
    final result = message['result'];
    final error = message['error'];
    final ok = error == null && (result is! Map || result['code'] == null || result['code'] == 0);
    if (ok) {
      _say(_paint('$what done in ${clock.elapsedMilliseconds} ms.', '32'));
    } else {
      final detail = result is Map ? '${result['message'] ?? ''}' : '$error';
      _warn('$what failed. ${detail.trim()}');
      _warn('Fix the error and save again, or press R to restart.');
    }
    _busy = false;
    if (_again) {
      _again = false;
      _reload(full: _fullRestartQueued, why: 'queued change');
    }
  }

  int _send(String method, Map<String, Object?> params) {
    final id = _nextId++;
    final line = jsonEncode([
      {'id': id, 'method': method, 'params': params},
    ]);
    _log.writeln('stdin: $line');
    _flutter.stdin.writeln(line);
    return id;
  }

  void _reload({required bool full, required String why}) {
    final appId = _appId;
    if (appId == null || !_started) return; // Not running yet; the build has it all.
    if (_busy) {
      _again = true;
      _fullRestartQueued = _fullRestartQueued || full;
      return;
    }
    _busy = true;
    _fullRestartQueued = false;
    final what = full ? 'Hot restart' : 'Hot reload';
    _say('$what ($why)...');
    final id = _send('app.restart', {'appId': appId, 'fullRestart': full, 'pause': false, 'reason': full ? 'manual' : 'save'});
    _pending[id] = (what, Stopwatch()..start());
  }

  // ── Watching files ───────────────────────────────────────────────────────

  void _watch() {
    for (final folder in ['lib', 'assets']) {
      final dir = Directory(_join(root, folder));
      if (!dir.existsSync()) continue;
      dir.watch(recursive: true).listen(_onFileEvent, onError: (Object e) => _warn('Stopped watching $folder: $e'));
    }
    final pubspec = File(_join(root, 'pubspec.yaml'));
    pubspec.watch().listen((_) => _warn('pubspec.yaml changed: press q and start again to pick up packages.'));
  }

  void _onFileEvent(FileSystemEvent event) {
    final path = event.path;
    // Editors write temp files beside the real one; only real sources count.
    final name = path.split(RegExp(r'[\\/]')).last;
    if (name.startsWith('.') || name.endsWith('~') || name.endsWith('.tmp')) return;
    final relative = path.startsWith(root) ? path.substring(root.length + 1) : path;

    if (path.endsWith('.arb')) {
      unawaited(_regenerateL10n(relative));
      return;
    }
    // While gen-l10n rewrites its Dart files, one reload follows it instead.
    if (_generating) return;
    final isSource = path.endsWith('.dart');
    final isAsset = relative.startsWith('assets');
    if (!isSource && !isAsset) return;
    _changed = relative;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _reload(full: false, why: _changed ?? 'change'));
  }

  Future<void> _regenerateL10n(String arb) async {
    if (_generating) return;
    _generating = true;
    _debounce?.cancel();
    _say('$arb changed: regenerating translations...');
    try {
      final result = await Process.run('flutter', ['gen-l10n'], workingDirectory: root, runInShell: true);
      if (result.exitCode != 0) {
        _warn('flutter gen-l10n failed:\n${result.stdout}${result.stderr}');
        return;
      }
    } finally {
      // Let the watcher's events for the generated files pass first.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      _generating = false;
    }
    _reload(full: false, why: arb);
  }

  // ── Keys ─────────────────────────────────────────────────────────────────

  void _listenToKeys() {
    var singleKey = false;
    try {
      stdin.echoMode = false;
      stdin.lineMode = false;
      singleKey = true;
    } catch (_) {
      // Not a console (piped): commands then end with Enter.
    }
    stdin.transform(utf8.decoder).listen((chunk) {
      for (final key in (singleKey ? chunk.split('') : [chunk.trim()])) {
        switch (key) {
          case 'r':
            _reload(full: false, why: 'r');
          case 'R':
            _reload(full: true, why: 'R');
          case 'q' || 'Q':
            _quit();
          case 'h' || '?':
            stdout.writeln(_usage.substring(_usage.indexOf('Keys')));
        }
      }
    });
  }

  void _quit() {
    if (_quitting) {
      _kill();
      return;
    }
    _quitting = true;
    _say('Stopping the app...');
    final appId = _appId;
    if (appId == null) {
      _kill();
      return;
    }
    _send('app.stop', {'appId': appId});
    // If the daemon does not wind down on its own, stop it.
    Timer(const Duration(seconds: 8), _kill);
  }
}
