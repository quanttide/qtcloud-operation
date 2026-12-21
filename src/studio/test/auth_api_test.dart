import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/services/auth_api.dart';

import 'fake_provider.dart';

void main() {
  test('有效令牌取到当前账号', () async {
    final auth = fakeAuthApi();
    final user = await auth.fetchUserInfo(testToken);
    expect(user.sub, 'u-1');
    expect(user.displayName, '测试员');
  });

  test('无效令牌返回鉴权失败', () async {
    final auth = fakeAuthApi();
    await expectLater(
      auth.fetchUserInfo('bad-token'),
      throwsA(
        isA<AuthException>().having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
  });
}
