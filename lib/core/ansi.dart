final _ansiPattern = RegExp(r'\x1B\[[0-9;]*[A-Za-z]');

String stripAnsi(String input) => input.replaceAll(_ansiPattern, '');
