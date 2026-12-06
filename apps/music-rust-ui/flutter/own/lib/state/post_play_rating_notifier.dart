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

/// Stands in for the app's file: rating a catalogue score after playing it.
/// Nobody is ever asked.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

final _never = Provider<bool>((ref) => false);

/// Called like the generated family it stands in for.
class _PostPlayRatingEligible {
  const _PostPlayRatingEligible();

  Provider<bool> call({required bool reachedEnd}) => _never;
}

const postPlayRatingEligibleProvider = _PostPlayRatingEligible();
