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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:grpc/grpc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../src/grpc/music_data.pbgrpc.dart' as data;
import 'grpc_client.dart';
import 'rpc_deadlines.dart';

part 'music_data_service.g.dart';

/// The player's own Music data on the server (change: add-music-data-erasure).
abstract class MusicDataService {
  /// Erases it all, for good, and returns the time of the erasure (server
  /// clock, epoch ms). Throws when the server did not confirm it.
  Future<int> eraseMyData();

  /// When the player last erased their data (server clock, epoch ms), 0 if they
  /// never did.
  Future<int> erasedAt();
}

class GrpcMusicDataService implements MusicDataService {
  GrpcMusicDataService({
    required ClientChannel channel,
    required AuthedRunner authed,
    RpcDeadlines deadlines = const RpcDeadlines(),
  }) : _client = data.MusicDataServiceClient(
         channel,
         interceptors: [deadlines],
       ),
       _authed = authed;

  final data.MusicDataServiceClient _client;
  final AuthedRunner _authed;

  @override
  Future<int> eraseMyData() => _authed((bearer) async {
    final answer = await _client.eraseMyData(
      data.EraseMyDataRequest(),
      options: bearerOptions(bearer),
    );
    return answer.erasedAt.toInt();
  });

  @override
  Future<int> erasedAt() => _authed((bearer) async {
    try {
      final answer = await _client.getDataState(
        data.GetDataStateRequest(),
        options: bearerOptions(bearer),
      );
      return answer.erasedAt.toInt();
    } on GrpcError catch (e) {
      // A server without this call has never erased anything.
      if (e.code == StatusCode.unimplemented) return 0;
      rethrow;
    }
  });
}

@Riverpod(keepAlive: true)
MusicDataService musicDataService(Ref ref) => GrpcMusicDataService(
  channel: ref.watch(cymbraChannelProvider),
  authed: ref.watch(authedRunnerProvider),
  deadlines: ref.watch(rpcDeadlinesProvider),
);
