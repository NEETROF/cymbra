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

  /// Written for Cymbra, under the licence of this repository.
  apache2,
}

/// The licence of every piece included in the app, by the path of its file
/// (change: restyle-music-app). `assets/scores/CREDITS.md` says where each one
/// comes from; a test fails when a file is missing here.
const Map<String, BundledLicence> bundledPieceLicences = {
  'assets/scores/beginner/ode_to_joy.musicxml': BundledLicence.publicDomain,
  'assets/scores/beginner/twinkle.musicxml': BundledLicence.publicDomain,
  'assets/scores/beginner/au_clair_de_la_lune.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/beginner/mary_had_a_little_lamb.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/beginner/twinkle_simple.musicxml': BundledLicence.publicDomain,
  'assets/scores/beginner/frere_jacques.musicxml': BundledLicence.publicDomain,
  'assets/scores/intermediate/minuet_in_g.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/intermediate/arabesque-l-66-no-1-in-e-major.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/advanced/prelude_e_minor.musicxml':
      BundledLicence.publicDomain,
  'assets/scores/beginner/premiers_pas_batterie.musicxml':
      BundledLicence.apache2,
  'assets/scores/beginner/rock_basique.musicxml': BundledLicence.apache2,
  'assets/scores/intermediate/groove_ouvert.musicxml': BundledLicence.apache2,
  'assets/scores/advanced/autour_des_futs.musicxml': BundledLicence.apache2,
};
