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

/// What may be done with a piece included in the app.
enum BundledLicence {
  /// The composer died long ago and nobody holds rights on the work.
  publicDomain,

  /// Whoever engraved it gave up their rights (CC0 1.0).
  cc0,
}

/// The licence of every piece included in the app, by the path of its file
/// (change: restyle-music-app). `assets/scores/CREDITS.md` says where each one
/// comes from; a test fails when a file is missing here.
const Map<String, BundledLicence> bundledPieceLicences = {
  'assets/scores/beginner/ode_to_joy.musicxml': BundledLicence.publicDomain,
  'assets/scores/beginner/au_clair_de_la_lune.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/beginner/mary_had_a_little_lamb.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/beginner/twinkle_simple.musicxml': BundledLicence.publicDomain,
  'assets/scores/beginner/frere_jacques.musicxml': BundledLicence.publicDomain,
  'assets/scores/intermediate/minuet_in_g.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/included/ah_vous_dirai_je_maman.musicxml': BundledLicence.cc0,
  'assets/scores/included/ode_to_joy.musicxml': BundledLicence.cc0,
  'assets/scores/included/minuet_in_g.musicxml': BundledLicence.cc0,
  'assets/scores/included/gymnopedie_no_1.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/included/fur_elise.musicxml': BundledLicence.cc0,
  'assets/scores/included/premiers_pas_batterie.musicxml': BundledLicence.cc0,
  'assets/scores/included/rock_basique.musicxml': BundledLicence.cc0,
  'assets/scores/included/groove_ouvert.musicxml': BundledLicence.cc0,
  'assets/scores/included/douze_mesures_de_blues.musicxml': BundledLicence.cc0,
  'assets/scores/included/autour_des_futs.musicxml': BundledLicence.cc0,
};
