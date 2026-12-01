import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/core/api/app_api.dart';

void main() {
  test('ActionResult with field errors', () {
    final r = ApiResult.fromJson({
      'ok': false,
      'error': 'Please fix the highlighted fields.',
      'fieldErrors': {'transaction_id': 'Enter the transaction ID'},
    });
    expect(r.ok, isFalse);
    expect(r.fieldErrors['transaction_id'], 'Enter the transaction ID');
  });
  test('success with data', () {
    final r = ApiResult.fromJson({
      'ok': true,
      'data': {'order_id': 'o1'},
    });
    expect(r.ok, isTrue);
    expect((r.data! as Map)['order_id'], 'o1');
  });
  test('anything else is a failure, never a success', () {
    expect(ApiResult.fromJson('<html>').ok, isFalse);
    expect(ApiResult.fromJson(null).ok, isFalse);
    expect(ApiResult.fromJson({'data': 1}).ok, isFalse);
  });
}
