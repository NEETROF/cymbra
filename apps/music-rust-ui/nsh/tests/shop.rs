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

//! The shop on nsh's headless driver: the store is asked when someone presses,
//! a purchase is told by the store's own name for it, one given up is not an
//! error, and what goes wrong is said in plain words.
//!
//! No store is involved: it is a script that answers as Apple's would. What the
//! real one does is in SHOP.md, tried by hand in a simulator.

use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use music_ui_nsh::app::{cymbra_window, cymbra_window_selling};
use music_ui_nsh::inbox::Inbox;
use music_ui_nsh::library::LIBRARY_TEST_ID;
use music_ui_nsh::play::Keys;
use music_ui_nsh::shop::{
    Ask, OFFERS_TEST_ID, PRODUCTS, Product, SHOP_TEST_ID, Store, Told, buy_test_id,
};
use nsh_core::element::Root;
use nsh_core::prelude::*;
use nsh_engine::EngineConfig;
use nsh_testing::Headless;

const MONTHLY: &str = "premium_monthly";
const YEARLY: &str = "premium_yearly";

fn start<C: Component>() -> Headless
where
    C::Props: Default,
{
    let mut app =
        Headless::start(EngineConfig::new(Root::of::<C>())).expect("the headless engine starts");
    app.set_viewport(size(px(1180.0), px(820.0)))
        .expect("the window is resized");
    app.wait_for(&id(LIBRARY_TEST_ID))
        .expect("the app opens on the library");
    app
}

fn id(test_id: &str) -> String {
    format!("id:{test_id}")
}

/// The app over a store that answers a question with `script`.
fn selling(script: impl Fn(&Ask) -> Vec<Told> + Send + Sync + 'static) -> impl IntoElement {
    cymbra_window_selling(Keys::From(Inbox::new()), Store::Scripted(Arc::new(script)))
}

/// What the test store lists — the yearly one first, as the real one may.
fn offers(local: bool) -> Told {
    let product = |id: &str, title: &str, price: &str| Product {
        id: id.to_owned(),
        title: title.to_owned(),
        price: price.to_owned(),
    };
    Told::Offers {
        products: vec![
            product(YEARLY, "Premium — yearly", "$49.99"),
            product(MONTHLY, "Premium — monthly", "$7.99"),
        ],
        local,
    }
}

/// A store whose offers are those, and which answers a purchase with `bought`.
fn store(local: bool, bought: fn(&str) -> Told) -> impl Fn(&Ask) -> Vec<Told> + Send + Sync {
    move |ask| match ask {
        Ask::Offers(_) => vec![offers(local)],
        Ask::Buy(product) => vec![bought(product)],
    }
}

/// A purchase as the store tells it, with a proof of 12 characters.
fn bought(product: &str) -> Told {
    Told::Bought {
        product: product.to_owned(),
        signed: "eyJ.eyJ.c2ln".to_owned(),
    }
}

fn show_the_offers(app: &mut Headless) {
    app.press(&id(OFFERS_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:Premium — monthly")
        .expect("the monthly offer");
}

static ASKED: AtomicUsize = AtomicUsize::new(0);

/// One test's alone: it counts the questions.
#[component]
fn Counted() -> impl IntoElement {
    selling(|ask| {
        // What is asked for is what the Flutter app sells, and nothing else.
        if let Ask::Offers(products) = ask {
            assert_eq!(products, &PRODUCTS.map(str::to_owned));
            ASKED.fetch_add(1, Ordering::SeqCst);
        }
        store(true, bought)(ask)
    })
}

#[test]
fn the_store_is_asked_when_someone_presses_and_its_offers_are_shown() {
    let mut app = start::<Counted>();
    app.wait_for(&id(SHOP_TEST_ID)).expect("the shop is there");
    app.wait_for("text:Nothing is asked of the store until then.")
        .expect("nothing claimed before anyone asks");
    assert_eq!(ASKED.load(Ordering::SeqCst), 0);
    assert_eq!(app.screen().matches(&id(&buy_test_id(MONTHLY))), Ok(false));

    show_the_offers(&mut app);
    assert_eq!(ASKED.load(Ordering::SeqCst), 1);
    app.wait_for("text:Apple's local test store · no account, nothing is charged")
        .expect("which store answered");
    for told in ["Premium — yearly", "$7.99", "$49.99"] {
        app.wait_for(&format!("text:{told}"))
            .expect("the store's own words");
    }
    // The app's order, whatever the store's: the monthly one first.
    let top = |selector: &str| {
        app.screen()
            .layout(selector)
            .expect("one such view")
            .expect("it is on screen")
            .bounds
            .origin
            .y
            .0
    };
    assert!(top(&id(&buy_test_id(MONTHLY))) < top(&id(&buy_test_id(YEARLY))));
}

#[component]
fn Local() -> impl IntoElement {
    selling(store(true, bought))
}

#[test]
fn a_purchase_is_told_by_the_stores_name_for_it() {
    let mut app = start::<Local>();
    show_the_offers(&mut app);
    app.press(&id(&buy_test_id(YEARLY)))
        .expect("the yearly offer is taken");
    app.wait_for("text:Subscribed: Premium — yearly. The test store charged nothing.")
        .expect("what was bought, and that it cost nothing");
    app.wait_for("text:The store signed this purchase: 12 characters, for a server to check.")
        .expect("the store's proof, by its size");
}

#[component]
fn Real() -> impl IntoElement {
    selling(store(false, bought))
}

#[test]
fn the_real_store_is_never_said_to_charge_nothing() {
    let mut app = start::<Real>();
    show_the_offers(&mut app);
    app.wait_for("text:The App Store")
        .expect("which store answered");
    app.press(&id(&buy_test_id(MONTHLY)))
        .expect("the monthly offer is taken");
    app.wait_for("text:Subscribed: Premium — monthly.")
        .expect("what was bought");
    assert!(!app.shows("charged nothing"));
}

#[component]
fn GivenUp() -> impl IntoElement {
    selling(store(true, |_| Told::Cancelled))
}

#[test]
fn closing_the_stores_sheet_is_not_an_error() {
    let mut app = start::<GivenUp>();
    show_the_offers(&mut app);
    app.press(&id(&buy_test_id(MONTHLY)))
        .expect("the monthly offer is taken");
    app.wait_for("text:Nothing was bought.")
        .expect("what a person is told");
    // The offers stay, to be taken another time.
    app.wait_for(&id(&buy_test_id(MONTHLY)))
        .expect("the offer stays");
}

#[component]
fn Refused() -> impl IntoElement {
    selling(store(true, |_| {
        Told::Failed("SKErrorDomain 0: an unknown error".to_owned())
    }))
}

#[test]
fn a_purchase_that_fails_is_said_so_without_its_cause() {
    let mut app = start::<Refused>();
    show_the_offers(&mut app);
    app.press(&id(&buy_test_id(MONTHLY)))
        .expect("the monthly offer is taken");
    app.wait_for("text:The purchase did not complete.")
        .expect("what a person is told");
    assert!(!app.shows("SKErrorDomain"));
}

#[component]
fn Awaited() -> impl IntoElement {
    selling(store(true, |_| Told::Pending))
}

#[test]
fn a_purchase_someone_else_must_approve_is_said_to_wait() {
    let mut app = start::<Awaited>();
    show_the_offers(&mut app);
    app.press(&id(&buy_test_id(MONTHLY)))
        .expect("the monthly offer is taken");
    app.wait_for("text:The purchase waits for someone's approval.")
        .expect("what a person is told");
}

#[component]
fn Empty() -> impl IntoElement {
    selling(|_| {
        vec![Told::Offers {
            products: Vec::new(),
            local: false,
        }]
    })
}

#[test]
fn a_store_with_nothing_for_this_app_is_said_so() {
    let mut app = start::<Empty>();
    app.press(&id(OFFERS_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:The store has nothing for sale for this app.")
        .expect("what a person is told");
    assert_eq!(app.screen().matches(&id(&buy_test_id(MONTHLY))), Ok(false));
}

#[component]
fn Unreachable() -> impl IntoElement {
    selling(|_| vec![Told::NoOffers("NSURLErrorDomain -1009".to_owned())])
}

#[test]
fn a_store_that_cannot_be_reached_is_said_so_without_its_cause() {
    let mut app = start::<Unreachable>();
    app.press(&id(OFFERS_TEST_ID))
        .expect("the button is pressed");
    app.wait_for("text:The store could not be reached.")
        .expect("what a person is told");
    assert!(!app.shows("NSURLErrorDomain"));
    // Asking again is still possible.
    app.wait_for(&id(OFFERS_TEST_ID)).expect("the button stays");
}

#[component]
fn Elsewhere() -> impl IntoElement {
    cymbra_window_selling(Keys::From(Inbox::new()), Store::Unavailable)
}

#[test]
fn where_nothing_is_sold_nothing_is_offered() {
    let mut app = start::<Elsewhere>();
    app.wait_for("text:Buying is tried on iOS only.")
        .expect("what a person is told");
    assert_eq!(app.screen().matches(&id(OFFERS_TEST_ID)), Ok(false));
}

#[component]
fn Played() -> impl IntoElement {
    cymbra_window(Keys::From(Inbox::new()))
}

#[test]
fn the_app_a_test_plays_has_no_shop() {
    let app = start::<Played>();
    assert_eq!(app.screen().matches(&id(SHOP_TEST_ID)), Ok(false));
}
