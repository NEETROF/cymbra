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

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:mockito/annotations.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/grpc_client.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/token_refresher.dart';
import 'package:music/src/grpc/music_data.pbgrpc.dart' as data;

import '../support/auth_fakes.dart';
@GenerateNiceMocks([MockSpec<TokenRefresher>()])
import 'music_data_service_test.mocks.dart';

class _Server extends data.MusicDataServiceBase {
  _Server({this.error});
  final GrpcError? error;

  @override
  Future<data.EraseMyDataResponse> eraseMyData(
    ServiceCall call,
    data.EraseMyDataRequest request,
  ) async => data.EraseMyDataResponse(erasedAt: Int64(5000));

  @override
  Future<data.GetDataStateResponse> getDataState(
    ServiceCall call,
    data.GetDataStateRequest request,
  ) async {
    if (error case final error?) throw error;
    return data.GetDataStateResponse(erasedAt: Int64(4000));
  }
}

void main() {
  Future<GrpcMusicDataService> service(_Server implementation) async {
    final server = Server.create(services: [implementation]);
    await server.serve(address: 'localhost', port: 0);
    final channel = ClientChannel(
      'localhost',
      port: server.port!,
      options: const ChannelOptions(credentials: ChannelCredentials.insecure()),
    );
    addTearDown(() async {
      await channel.shutdown();
      await server.shutdown();
    });
    return GrpcMusicDataService(
      channel: channel,
      authed: AuthedRunner(
        tokenStore: FakeTokenStore(),
        refresher: MockTokenRefresher(),
      ),
    );
  }

  test('gives the time of the erasure', () async {
    final s = await service(_Server());
    expect(await s.eraseMyData(), 5000);
    expect(await s.erasedAt(), 4000);
  });

  test('a server without the call has erased nothing', () async {
    final s = await service(_Server(error: const GrpcError.unimplemented()));
    expect(await s.erasedAt(), 0);
  });

  test('another error is not taken for an answer', () async {
    final s = await service(_Server(error: const GrpcError.unavailable()));
    await expectLater(s.erasedAt(), throwsA(isA<AuthException>()));
  });
}
