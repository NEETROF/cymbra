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

import '../components/kit_picture.dart' show KitPart;
import '../components/kit_piece_icon.dart' show KitPieceShape;
import '../l10n/gen/app_localizations.dart';
import '../state/drum_kit.dart';
import 'kit_piece_labels.dart';

/// The pieces of the drawn kit, and the identity of the piece each stands for.
const Map<KitPart, String> kDrawnKitPieces = {
  KitPart.kick: kKickPieceId,
  KitPart.snare: 'kitPieceSnare',
  KitPart.hiHat: 'kitPieceHiHat',
  KitPart.tomHigh: 'kitPieceTomHigh',
  KitPart.tomHiMid: 'kitPieceTomHiMid',
  KitPart.tomLow: 'kitPieceTomLow',
  KitPart.tomFloor: 'kitPieceTomFloorLow',
  KitPart.crash: 'kitPieceCrash',
};

/// Where [pieceId] is on the drawn kit. A zone (a rim, a pedal) is on its piece.
///
/// Null for a piece the drawing does not have, such as a ride: lighting a
/// neighbour instead would point at the wrong thing.
KitPart? kitPartOf(String pieceId) {
  final piece = _pieceOfZone(pieceId);
  for (final MapEntry(:key, :value) in kDrawnKitPieces.entries) {
    if (value == piece) return key;
  }
  return null;
}

String _pieceOfZone(String pieceId) {
  if (pieceId == kPedalHiHatPieceId) return 'kitPieceHiHat';
  final gm = canonicalGmOfPiece(pieceId);
  return gm == null ? pieceId : drumPieceIdOf(gm);
}

/// The small picture of [pieceId] in a list.
KitPieceShape kitPieceShapeOf(String pieceId) =>
    switch (_pieceOfZone(pieceId)) {
      kKickPieceId => KitPieceShape.kick,
      'kitPieceHiHat' => KitPieceShape.hiHat,
      'kitPieceRide' ||
      'kitPieceCrash' ||
      'kitPieceCrash2' ||
      'kitPieceSplash' ||
      'kitPieceChina' => KitPieceShape.cymbal,
      final id when id.startsWith('kitPieceTom') => KitPieceShape.tom,
      _ => KitPieceShape.snare,
    };

/// The names written on the drawn kit.
Map<KitPart, String> kitPartNames(AppLocalizations l10n) => {
  for (final MapEntry(:key, :value) in kDrawnKitPieces.entries)
    key: kitPieceLabelOf(l10n, value),
};

/// How sentences agree with [pieceId], and its name inside a sentence.
({String gender, String name}) kitPieceInSentence(
  AppLocalizations l10n,
  String pieceId,
) {
  final label = kitPieceLabelOf(l10n, pieceId);
  return (
    // A message key takes letters and digits only.
    gender: l10n.kitPieceGender(pieceId.replaceAll(':', '')),
    name: label.isEmpty
        ? label
        : label.substring(0, 1).toLowerCase() + label.substring(1),
  );
}
