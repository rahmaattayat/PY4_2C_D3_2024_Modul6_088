enum LoginResult { success, failed, blocked }

class LoginController {
  final Map<String, String> _users = {
    'admin': '123',
    'amaw': '456',
    'rahma': '789',
  };

  final Map<String, String> _roles = {
    'admin': 'Ketua',
    'amaw': 'Anggota',
    'rahma': 'Anggota',
  };

  int _failedAttempts = 0;
  DateTime? _blockUntil;

  static const int maxFailedAttempts = 3;
  static const Duration blockDuration = Duration(seconds: 30); 

  bool get isBlocked {
    if (_blockUntil == null) return false;
    return DateTime.now().isBefore(_blockUntil!);
  }

  Duration? get remainingBlockTime {
    if (!isBlocked || _blockUntil == null) return null;
    return _blockUntil!.difference(DateTime.now());
  }

  void reset() {
    _failedAttempts = 0;
    _blockUntil = null;
  }

  Map<String, dynamic> login(String? usernameInput, String? passwordInput) {
    final username = (usernameInput ?? '').trim().toLowerCase();
    final password = passwordInput ?? '';

    if (isBlocked) {
      final remaining = remainingBlockTime!;
      return {
        'result': LoginResult.blocked,
        'message': 'Terlalu banyak percobaan salah. Coba lagi dalam ${remaining.inSeconds} detik.',
        'remainingSeconds': remaining.inSeconds,
      };
    }

    if (username.isEmpty || password.isEmpty) {
      _incrementFailedAttempt();
      return {
        'result': LoginResult.failed,
        'message': 'Username dan password tidak boleh kosong.',
      };
    }

    final storedPassword = _users[username];
    if (storedPassword != null && storedPassword == password) {
      reset(); 
      return {
        'result': LoginResult.success,
        'username': username,
        'role': _roles[username] ?? 'Anggota',
      };
    }

    _incrementFailedAttempt();

    if (_failedAttempts >= maxFailedAttempts) {
      _blockUntil = DateTime.now().add(blockDuration);
      return {
        'result': LoginResult.blocked,
        'message':
            'Akun diblokir sementara selama ${blockDuration.inSeconds} detik karena terlalu banyak percobaan salah.',
        'remainingSeconds': blockDuration.inSeconds,
      };
    }

    return {
      'result': LoginResult.failed,
      'message': 'Username atau password salah ($_failedAttempts/$maxFailedAttempts).',
    };
  }

  void _incrementFailedAttempt() {
    _failedAttempts++;
    if (_failedAttempts >= maxFailedAttempts) {
      _blockUntil = DateTime.now().add(blockDuration);
    }
  }

  void clear() {
    reset();
  }
}