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

//! The App Store, as an app made with nsh reaches it: Apple's StoreKit, through
//! the objc2 bindings. nsh has no module for it; nothing of nsh is in here but
//! the queue the answers come back through ([`crate::inbox`]).
//!
//! This is the framework's original interface (requests, a payment queue, an
//! observer): the one a language that is not Swift can call. Apple marks all of
//! it deprecated — its successor, StoreKit 2, is Swift only — and it still
//! works; hence the `allow` below. Everything here runs on the main thread
//! except the answers, which StoreKit gives on threads of its own.
//!
//! **The local test store.** In a simulator, Apple's own test framework can
//! stand in for the App Store: it reads what is for sale from a file of the app
//! (`Cymbra.storekit`, which `ios/bundle.sh` puts in a simulator build only),
//! asks for no account and charges nothing. Xcode normally sets it up when it
//! launches an app; a session made by the app itself does the same without
//! Xcode. A device build has no such file, and talks to the real App Store.
//!
//! Two things that session needs, each found the hard way:
//!
//! - the test framework is linked against XCTest, which is in Xcode and not in
//!   the simulator: `ios/bundle.sh` tells a simulator binary where;
//! - the file must not name a country. With `"_storefront": "FRA"` in its
//!   settings, in a simulator whose own store is the United States', StoreKit
//!   and its daemon told each other that the store had changed without end —
//!   some two thousand times a second, and the purchase sheet ten seconds late.

#![allow(deprecated)]

use std::sync::{Mutex, OnceLock, PoisonError};

use objc2::rc::Retained;
use objc2::runtime::{NSObject, NSObjectProtocol, ProtocolObject};
use objc2::{AllocAnyThread, DefinedClass, define_class, msg_send};
use objc2_foundation::{
    NSArray, NSError, NSNumberFormatter, NSNumberFormatterStyle, NSSet, NSString,
};
use objc2_store_kit::{
    SKErrorCode, SKPayment, SKPaymentQueue, SKPaymentTransaction, SKPaymentTransactionObserver,
    SKPaymentTransactionState, SKProduct, SKProductsRequest, SKProductsRequestDelegate,
    SKProductsResponse, SKRequest, SKRequestDelegate,
};

use crate::inbox::Inbox;
use crate::shop::{Ask, Product, Told};

/// What the delegate keeps between StoreKit's calls.
struct Kept {
    told: Inbox<Told>,
    /// Whether the local test store answers.
    local: bool,
    /// What the store listed: a purchase names one of these.
    products: Mutex<Vec<Retained<SKProduct>>>,
}

define_class!(
    // SAFETY: NSObject has no subclassing requirements, and the class is
    // neither sent `dealloc` by hand nor given other superclass state.
    #[unsafe(super(NSObject))]
    #[name = "CymbraStoreDelegate"]
    #[ivars = Kept]
    struct Delegate;

    // SAFETY: NSObject's own implementation serves.
    unsafe impl NSObjectProtocol for Delegate {}

    // SAFETY: the selectors and their argument types are StoreKit's.
    unsafe impl SKRequestDelegate for Delegate {
        #[unsafe(method(request:didFailWithError:))]
        fn failed(&self, _request: &SKRequest, error: &NSError) {
            self.ivars()
                .told
                .push(Told::NoOffers(error.localizedDescription().to_string()));
        }
    }

    // SAFETY: as above.
    unsafe impl SKProductsRequestDelegate for Delegate {
        #[unsafe(method(productsRequest:didReceiveResponse:))]
        fn listed(&self, _request: &SKProductsRequest, response: &SKProductsResponse) {
            let kept = self.ivars();
            // SAFETY: a response StoreKit just handed over; its products are
            // immutable objects.
            let products = unsafe { response.products() };
            let offers = products.iter().map(|product| offer(&product)).collect();
            *kept.products.lock().unwrap_or_else(PoisonError::into_inner) =
                products.iter().collect();
            kept.told.push(Told::Offers {
                products: offers,
                local: kept.local,
            });
        }
    }

    // SAFETY: as above.
    unsafe impl SKPaymentTransactionObserver for Delegate {
        #[unsafe(method(paymentQueue:updatedTransactions:))]
        fn updated(&self, queue: &SKPaymentQueue, transactions: &NSArray<SKPaymentTransaction>) {
            for transaction in transactions {
                // SAFETY: transactions the queue just handed over; finishing
                // one is what the queue asks of its observer.
                let told = unsafe {
                    let product = transaction.payment().productIdentifier().to_string();
                    let state = transaction.transactionState();
                    if state == SKPaymentTransactionState::Purchased
                        || state == SKPaymentTransactionState::Restored
                    {
                        queue.finishTransaction(&transaction);
                        Told::Bought(product)
                    } else if state == SKPaymentTransactionState::Failed {
                        let error = transaction.error();
                        queue.finishTransaction(&transaction);
                        match error {
                            Some(error) if error.code() == SKErrorCode::PaymentCancelled.0 => {
                                Told::Cancelled
                            }
                            Some(error) => Told::Failed(error.localizedDescription().to_string()),
                            None => Told::Failed("the store gave no reason".to_owned()),
                        }
                    } else if state == SKPaymentTransactionState::Deferred {
                        Told::Pending
                    } else {
                        // Being bought: the store's own sheet is on screen.
                        continue;
                    }
                };
                self.ivars().told.push(told);
            }
        }
    }
);

/// A product as a person reads it: the store's own words and its own price.
fn offer(product: &SKProduct) -> Product {
    // SAFETY: an immutable product of the store's; the formatter is ours.
    unsafe {
        let formatter = NSNumberFormatter::new();
        formatter.setNumberStyle(NSNumberFormatterStyle::CurrencyStyle);
        formatter.setLocale(Some(&product.priceLocale()));
        let price = formatter
            .stringFromNumber(&product.price())
            .map_or_else(|| product.price().to_string(), |price| price.to_string());
        Product {
            id: product.productIdentifier().to_string(),
            title: product.localizedTitle().to_string(),
            price,
        }
    }
}

/// Apple's local test store. A simulator's only: a device build has none of
/// this code, whatever is in its bundle.
#[cfg(target_abi = "sim")]
mod local {
    use objc2::msg_send;
    use objc2::rc::{Allocated, Retained};
    use objc2::runtime::{AnyClass, AnyObject};
    use objc2_foundation::{NSBundle, NSError, NSString, NSURL};

    /// What is for sale in the local test store, beside the executable.
    const CATALOGUE: &str = "Cymbra.storekit";
    /// Where a simulator keeps Apple's test framework, under its own root: a
    /// simulator's files are a directory of the Mac's (`SIMULATOR_ROOT`).
    const TEST_FRAMEWORK: &str = "/Developer/Library/Frameworks/StoreKitTest.framework";

    /// The local test store, if this build carries its catalogue: whether it
    /// now stands in for the App Store.
    pub(super) fn open() -> bool {
        let Some(catalogue) = std::env::current_exe()
            .ok()
            .and_then(|executable| Some(executable.parent()?.join(CATALOGUE)))
            .filter(|catalogue| catalogue.exists())
        else {
            return false;
        };
        let root = std::env::var("SIMULATOR_ROOT").unwrap_or_default();
        let framework =
            NSBundle::bundleWithPath(&NSString::from_str(&format!("{root}{TEST_FRAMEWORK}")));
        let Some(framework) = framework else {
            log::warn!("the local test store: no test framework in this system");
            return false;
        };
        // SAFETY: loading a framework of the system's, once, on the main thread.
        if let Err(error) = unsafe { framework.loadAndReturnError() } {
            log::warn!(
                "the local test store: its framework does not load: {} {}",
                error.localizedDescription(),
                error
                    .localizedFailureReason()
                    .map(|reason| reason.to_string())
                    .unwrap_or_default()
            );
            return false;
        }
        let Some(class) = AnyClass::get(c"SKTestSession") else {
            log::warn!("the local test store: the test framework has no session");
            return false;
        };
        let url = NSURL::fileURLWithPath(&NSString::from_str(&catalogue.to_string_lossy()));
        // SAFETY: `SKTestSession` is declared in StoreKitTest's headers with this
        // initialiser and these two methods; the session is never released.
        let session: Result<Retained<AnyObject>, Retained<NSError>> = unsafe {
            let session: Allocated<AnyObject> = msg_send![class, alloc];
            msg_send![session, initWithContentsOfURL: &*url, error: _]
        };
        match session {
            Ok(session) => {
                // SAFETY: as above. Every launch starts with nothing bought, and
                // the store's own confirmation sheet shown.
                unsafe {
                    let () = msg_send![&*session, clearTransactions];
                    let () = msg_send![&*session, setDisableDialogs: false];
                }
                // The store is local for as long as the session lives: for good.
                std::mem::forget(session);
                true
            }
            Err(error) => {
                log::warn!("the local test store: {}", error.localizedDescription());
                false
            }
        }
    }
}

/// A device has the App Store and no other.
#[cfg(not(target_abi = "sim"))]
mod local {
    pub(super) fn open() -> bool {
        false
    }
}

/// The one delegate, which is also the queue's observer. Made on the first
/// question, on the main thread.
fn delegate(told: &Inbox<Told>) -> &'static Delegate {
    static DELEGATE: OnceLock<Retained<Delegate>> = OnceLock::new();
    DELEGATE.get_or_init(|| {
        let delegate = Delegate::alloc().set_ivars(Kept {
            told: told.clone(),
            local: local::open(),
            products: Mutex::default(),
        });
        // SAFETY: NSObject's `init`, on a freshly allocated instance.
        let delegate: Retained<Delegate> = unsafe { msg_send![super(delegate), init] };
        // SAFETY: the queue keeps no strong reference to its observers; this
        // one lives in the static above.
        unsafe {
            SKPaymentQueue::defaultQueue()
                .addTransactionObserver(ProtocolObject::from_ref(&*delegate));
        }
        delegate
    })
}

thread_local! {
    /// The request in flight: StoreKit does not keep it alive itself.
    static REQUEST: std::cell::RefCell<Option<Retained<SKProductsRequest>>> =
        const { std::cell::RefCell::new(None) };
}

/// On the main thread: put `ask` to the store. The answer comes through `told`.
pub(crate) fn ask(ask: Ask, told: &Inbox<Told>) {
    let delegate = delegate(told);
    match ask {
        Ask::Offers(ids) => {
            let ids: Vec<Retained<NSString>> =
                ids.iter().map(|id| NSString::from_str(id)).collect();
            let ids = NSSet::from_retained_slice(&ids);
            // SAFETY: a request of ours, whose delegate outlives it.
            let request = unsafe {
                let request =
                    SKProductsRequest::initWithProductIdentifiers(SKProductsRequest::alloc(), &ids);
                request.setDelegate(Some(ProtocolObject::from_ref(delegate)));
                request.start();
                request
            };
            REQUEST.with(|kept| *kept.borrow_mut() = Some(request));
        }
        Ask::Buy(id) => {
            let product = delegate
                .ivars()
                .products
                .lock()
                .unwrap_or_else(PoisonError::into_inner)
                .iter()
                // SAFETY: an immutable product of the store's.
                .find(|product| unsafe { product.productIdentifier() }.to_string() == id)
                .cloned();
            match product {
                // SAFETY: a product the store listed, on the store's own queue.
                Some(product) => unsafe {
                    SKPaymentQueue::defaultQueue()
                        .addPayment(&SKPayment::paymentWithProduct(&product));
                },
                None => told.push(Told::Failed(format!("the store never listed {id}"))),
            }
        }
    }
}
