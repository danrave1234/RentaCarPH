import 'package:flutter_test/flutter_test.dart';
import 'package:rentacarph_mobile/main.dart' show isRecoveryUri;

void main() {
  test(
    'only the recovery callback with a PKCE code can establish a session',
    () {
      const callback = 'rentacarph://auth/recovery';
      expect(isRecoveryUri(Uri.parse('$callback?code=abc')), isTrue);
      for (final url in [
        callback,
        '$callback#access_token=abc',
        '$callback?code=abc#access_token=token',
        '$callback?access_token=token&code=abc',
        'rentacarph://another/recovery?code=abc',
        'rentacarph://auth/other?code=abc',
        'https://auth/recovery?code=abc',
      ]) {
        expect(isRecoveryUri(Uri.parse(url)), isFalse, reason: url);
      }
    },
  );
}
