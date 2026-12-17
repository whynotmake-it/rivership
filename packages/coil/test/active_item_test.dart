import 'package:coil/coil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keyboard navigation updates the active result when a search narrows '
      'or no enabled matches remain', () {
    final active = CoilActiveItemController();
    addTearDown(active.dispose);
    var results = ['Drafts', 'Sent', 'Archive'];
    String? highlighted;
    active.addListener(() {
      final index = active.index;
      highlighted = index == null ? null : results[index];
    });

    active.last(count: results.length);
    expect(highlighted, 'Archive');
    results = ['Drafts'];
    active.move(-1, count: results.length);
    expect(highlighted, 'Drafts');
    active.first(count: results.length, isEnabled: (_) => false);
    expect(highlighted, isNull);
    expect(active.keyboardDriven, isFalse);

    results = ['Drafts', 'Sent'];
    active.move(1, count: results.length, isEnabled: (i) => i != 0);
    expect(highlighted, 'Sent');
    results = [];
    active.last(count: results.length);
    expect(highlighted, isNull);
  });
}
