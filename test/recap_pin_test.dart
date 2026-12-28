import 'package:directo/data/recap_pin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('pin format 4-6 digits only', () {
    expect(RecapPin.isValidFormat('1234'), isTrue);
    expect(RecapPin.isValidFormat('123456'), isTrue);
    expect(RecapPin.isValidFormat('123'), isFalse);
    expect(RecapPin.isValidFormat('1234567'), isFalse);
    expect(RecapPin.isValidFormat('12a4'), isFalse);
  });
  test('set/verify/clear, stored hashed not plain', () async {
    expect(await RecapPin.hasPin(), isFalse);
    await RecapPin.setPin('2468');
    expect(await RecapPin.hasPin(), isTrue);
    expect(await RecapPin.verify('2468'), isTrue);
    expect(await RecapPin.verify('2469'), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('directo.recapPinHash'), isNot(contains('2468')));
    await RecapPin.clear();
    expect(await RecapPin.hasPin(), isFalse);
    expect(await RecapPin.verify('2468'), isFalse);
  });
}
