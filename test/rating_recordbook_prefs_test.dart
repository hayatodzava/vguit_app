import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vguit_app/services/rating_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('номер зачётки запоминается отдельно для каждой группы', () async {
    final service = RatingService();

    await service.saveSelectedRecordBook('group-1', '111001');
    await service.saveSelectedRecordBook('group-2', '222002');

    expect(await service.loadSelectedRecordBook('group-1'), '111001');
    expect(await service.loadSelectedRecordBook('group-2'), '222002');
    expect(await service.loadSelectedRecordBook('group-3'), isNull);
  });
}
