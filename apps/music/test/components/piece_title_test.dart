// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/piece_title.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_type.dart';
import 'package:music/theme/redesign_theme.dart';

void main() {
  test('a mark or a number is not left alone at the end of a line', () {
    expect(
      unbroken('Bagatelle n° 25, « Lettre à Élise » : lent !'),
      'Bagatelle n°\u00a025, «\u00a0Lettre à Élise\u00a0»\u00a0: lent\u00a0!',
    );
    expect(unbroken('Prélude, op. 28, BWV 147'), contains('op.\u00a028'));
    expect(unbroken('Rock basique'), 'Rock basique');
  });

  testWidgets('a title takes one line, or two when it is long', (tester) async {
    Future<Text> shown(String title) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: redesignThemeData(Brightness.dark, CymbraMetrics.large),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: PieceTitle(
                  title,
                  size: TitleSize.s18,
                  longSize: TitleSize.s16,
                ),
              ),
            ),
          ),
        ),
      );
      return tester.widget<Text>(find.byType(Text));
    }

    final short = await shown('Disco');
    expect((short.maxLines, short.style!.fontSize), (1, 18));
    final long = await shown('Disco à la croche avec charley ouvert');
    expect((long.maxLines, long.style!.fontSize), (2, 16));
    expect(long.overflow, TextOverflow.ellipsis);
  });
}
