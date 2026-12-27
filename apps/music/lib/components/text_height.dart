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

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The drawn height [drawn] of something that holds text, made higher in the
/// same proportion when the player asked for larger text. Never lower.
double heightForText(BuildContext context, double drawn) {
  const reference = 16.0;
  final scale = MediaQuery.textScalerOf(context).scale(reference) / reference;
  return drawn * math.max(1, scale);
}
