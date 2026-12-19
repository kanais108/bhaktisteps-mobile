import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/data/services/api_service.dart';

void main() {
  test('production release uses the live HTTPS endpoint by default', () {
    expect(resolveApiBaseUrl(releaseMode: true), productionApiUrl);
    expect(resolveApiBaseUrl(releaseMode: false), localApiUrl);
  });

  test('local development can use the emulator endpoint', () {
    expect(resolveApiBaseUrl(releaseMode: false, configured: 'http://10.0.2.2:3000'),
        'http://10.0.2.2:3000');
  });

  test('release supports an explicit HTTPS URL but not HTTP or malformed URLs', () {
    expect(resolveApiBaseUrl(releaseMode: true, configured: productionApiUrl),
        productionApiUrl);
    for (final invalid in ['http://127.0.0.1:3000', 'not a url', 'https://user:secret@example.com']) {
      expect(() => resolveApiBaseUrl(releaseMode: true, configured: invalid),
          throwsArgumentError);
    }
  });
}
