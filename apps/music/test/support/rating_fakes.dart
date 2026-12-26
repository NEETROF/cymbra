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

import 'package:music/services/rating_service.dart';

/// A recorded rating submission (for assertions).
typedef Submission = ({String catalogId, RatingVerdict verdict, int? stars});

/// In-memory [RatingService]: records every submit and returns a canned
/// aggregate. Set [fail] to simulate a persistence failure.
class FakeRatingService implements RatingService {
  FakeRatingService({this.fail = false});
  final bool fail;
  final List<Submission> submissions = [];

  @override
  Future<RatingAggregate> submit({
    required String catalogId,
    required RatingVerdict verdict,
    int? stars,
  }) async {
    if (fail) throw Exception('network down');
    submissions.add((catalogId: catalogId, verdict: verdict, stars: stars));
    return const RatingAggregate(
      average: 3,
      count: 1,
      dislikeCount: 0,
      likeCount: 1,
      loveCount: 0,
    );
  }

  /// Mirrors the server: what this fake has recorded IS what the caller rated.
  /// Deliberately unaffected by [fail], which models a failing *write* — a test
  /// that needs a failing read overrides the service with a mock instead.
  @override
  Future<MyRating> myRating({required String catalogId}) async {
    for (final s in submissions.reversed) {
      if (s.catalogId == catalogId) {
        return MyRating(rated: true, verdict: s.verdict, stars: s.stars);
      }
    }
    return MyRating.none;
  }
}
