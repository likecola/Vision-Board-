import 'package:flutter_test/flutter_test.dart';
import 'package:vision_board/diagnosis_data.dart';

void main() {
  test('every question offers 6 cards covering all 5 moods', () {
    expect(diagRounds.length, 3);
    for (final round in diagRounds) {
      expect(round.cards.length, 6, reason: round.qKo);
      expect(round.cards.map((c) => c.mood).toSet(), diagMoods.keys.toSet());
    }
  });

  test('every mood has a description and a best partner', () {
    for (final mood in diagMoods.keys) {
      expect(diagMoodLong.containsKey(mood), isTrue, reason: mood);
      expect(
        diagMoods.containsKey(diagBestPartner[mood]),
        isTrue,
        reason: mood,
      );
    }
  });

  test('every pair of moods has a compatibility line', () {
    final keys = diagMoods.keys.toList();
    for (var i = 0; i < keys.length; i++) {
      for (var j = i + 1; j < keys.length; j++) {
        final pair = ([keys[i], keys[j]]..sort()).join('+');
        expect(diagCompat.containsKey(pair), isTrue, reason: pair);
      }
    }
  });
}
