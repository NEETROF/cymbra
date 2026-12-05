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

// The App Store for the Rust app (src/storekit.rs): StoreKit 2, which only
// Swift can call. This file is the whole of the app's Swift — two functions a C
// caller can reach. `build.rs` compiles it into a static library with Xcode's
// own compiler, and Cargo links it like any other.
//
// Each function takes a question, the caller's own pointer, and where to answer;
// it answers once, later, on a thread of Swift's, with that pointer and a line
// of JSON (`shop::heard` reads it):
//
//   {"offers": [{"id": …, "title": …, "price": …}]}    what is for sale
//   {"trouble": …}                                     the store could not say
//   {"bought": id, "signed": …}                        bought, and StoreKit's proof of it
//   {"cancelled": true} {"pending": true} {"failed": …}

import Foundation
import StoreKit

/// Where an answer goes: the caller's pointer, and JSON alive for the call.
public typealias Reply = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> Void

/// The caller, carried into Swift's task. The pointer is the caller's business:
/// it promises that it may be used from any thread, once.
private struct Caller: @unchecked Sendable {
    let context: UnsafeMutableRawPointer?
    let reply: Reply

    func answer(_ said: [String: Any]) {
        let json = (try? JSONSerialization.data(withJSONObject: said)) ?? Data("{}".utf8)
        String(decoding: json, as: UTF8.self).withCString { reply(context, $0) }
    }
}

/// What of `ids` (one a line) is for sale, in the store's words and prices.
@_cdecl("cymbra_store_offers")
public func offers(
    _ ids: UnsafePointer<CChar>, _ context: UnsafeMutableRawPointer?, _ reply: Reply
) {
    let ids = String(cString: ids).split(separator: "\n").map(String.init)
    let caller = Caller(context: context, reply: reply)
    Task {
        do {
            let products = try await Product.products(for: ids)
            caller.answer([
                "offers": products.map {
                    ["id": $0.id, "title": $0.displayName, "price": $0.displayPrice]
                }
            ])
        } catch {
            caller.answer(["trouble": error.localizedDescription])
        }
    }
}

/// Buy `id`: the store's own sheet comes up over the app.
@_cdecl("cymbra_store_buy")
public func buy(_ id: UnsafePointer<CChar>, _ context: UnsafeMutableRawPointer?, _ reply: Reply) {
    let id = String(cString: id)
    let caller = Caller(context: context, reply: reply)
    Task { @MainActor in
        do {
            guard let product = try await Product.products(for: [id]).first else {
                caller.answer(["failed": "the store does not list \(id)"])
                return
            }
            switch try await product.purchase() {
            case .success(let purchase):
                switch purchase {
                case .verified(let transaction):
                    // StoreKit checked its own signature on this device. The
                    // signed form is what a server checks again for itself.
                    await transaction.finish()
                    caller.answer([
                        "bought": transaction.productID, "signed": purchase.jwsRepresentation,
                    ])
                case .unverified(_, let error):
                    // Not finished: nothing is granted on a purchase StoreKit
                    // itself does not vouch for.
                    caller.answer([
                        "failed": "StoreKit does not vouch for it: \(error.localizedDescription)"
                    ])
                }
            case .userCancelled:
                caller.answer(["cancelled": true])
            case .pending:
                caller.answer(["pending": true])
            @unknown default:
                caller.answer(["failed": "an outcome this app does not know"])
            }
        } catch {
            caller.answer(["failed": error.localizedDescription])
        }
    }
}
