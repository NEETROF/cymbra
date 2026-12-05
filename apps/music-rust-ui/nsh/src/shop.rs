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

//! The shop: what the app sells — its Premium subscription — and whether an app
//! made with nsh can sell it. A trial, beside the hub's ([`crate::hub`]).
//!
//! What is tried is the part that needs the device: asking the store what is for
//! sale, at what price, and buying one — the store's own sheet over the app,
//! its answer back in the app, a purchase given up. On iOS that is Apple's
//! StoreKit ([`crate::storekit`]), and in a simulator its local test store: no
//! account, nothing charged.
//!
//! What is deliberately not here: telling anyone. In the Flutter app a purchase
//! goes on to RevenueCat and from there to the backend, which is what makes an
//! account Premium; here a purchase ends on this screen, and no account changes.

use std::sync::Arc;

use nsh_core::JsonValue;
use nsh_core::prelude::*;

use crate::hub::{bad, button, good, note};
use crate::inbox::Inbox;
use crate::theme::{self, c};

/// The `testID` of the section.
pub const SHOP_TEST_ID: &str = "shop";
/// The `testID` of the button that asks the store what is for sale.
pub const OFFERS_TEST_ID: &str = "shop-offers";

/// The `testID` of the button that buys `product`.
pub fn buy_test_id(product: &str) -> String {
    format!("shop-buy-{product}")
}

/// What the Flutter app sells, by the names the stores know them by (the
/// backend lists the same in `GetMyPlan`).
pub const PRODUCTS: [&str; 2] = ["premium_monthly", "premium_yearly"];

/// Something for sale, in the store's own words.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Product {
    pub id: String,
    pub title: String,
    /// As the store writes it for this person: "7,99 €".
    pub price: String,
}

/// What the store is asked.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Ask {
    /// What of these is for sale.
    Offers(Vec<String>),
    /// Buy this one.
    Buy(String),
}

/// What the store answers, whenever it does.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Told {
    Offers {
        products: Vec<Product>,
        /// Whether a local test store answered: no account, nothing charged.
        local: bool,
    },
    /// The store could not say what is for sale, and why.
    NoOffers(String),
    Bought {
        product: String,
        /// The purchase as the store signed it: what a server checks for
        /// itself, without taking the app's word.
        signed: String,
    },
    /// The person closed the store's sheet.
    Cancelled,
    /// Someone else has to approve the purchase first.
    Pending,
    Failed(String),
}

/// A test's store: what it answers to a question.
pub type Script = dyn Fn(&Ask) -> Vec<Told> + Send + Sync;

/// Where the app buys.
#[derive(Clone)]
pub enum Store {
    /// Apple's StoreKit. In a simulator build, its local test store.
    Apple,
    /// Nothing is sold here: the trial is iOS's.
    Unavailable,
    /// A test's.
    Scripted(Arc<Script>),
}

impl Store {
    pub fn of_this_platform() -> Self {
        if cfg!(target_os = "ios") {
            Self::Apple
        } else {
            Self::Unavailable
        }
    }

    /// Put `ask` to the store; what it answers arrives in `told`, later.
    async fn ask(&self, ask: Ask, told: &Inbox<Told>) {
        match self {
            #[cfg(target_os = "ios")]
            Self::Apple => {
                let answers = told.clone();
                let asked = run_on_main_thread(move || crate::storekit::ask(ask, &answers)).await;
                if let Err(error) = asked {
                    told.push(Told::NoOffers(error.to_string()));
                }
            }
            #[cfg(not(target_os = "ios"))]
            Self::Apple => told.push(Told::NoOffers(format!("no App Store here for {ask:?}"))),
            Self::Unavailable => {}
            Self::Scripted(script) => told.extend(script(&ask)),
        }
    }
}

/// What is for sale, as far as anyone asked.
#[derive(Clone, PartialEq, Debug)]
enum Offers {
    Unasked,
    Asking,
    Listed { products: Vec<Product>, local: bool },
    Failed(&'static str),
}

/// The last purchase.
#[derive(Clone, PartialEq, Debug)]
enum Purchase {
    None,
    /// The store's sheet is over the app.
    Buying,
    Bought {
        product: String,
        /// The size of the store's signed proof.
        signed: usize,
    },
    Cancelled,
    Pending,
    Failed(&'static str),
}

/// The shop's state, which outlives the library screen like the hub's.
#[derive(Clone)]
pub(crate) struct Shop {
    store: Store,
    offers: Signal<Offers>,
    purchase: Signal<Purchase>,
    asks: Inbox<Ask>,
    told: Inbox<Told>,
}

impl Shop {
    /// Call inside the app's view, for the same reason as [`crate::hub`]'s: the
    /// tasks that ask and listen last as long as the app.
    pub(crate) fn new(store: Store) -> Self {
        let shop = Self {
            store,
            offers: signal(Offers::Unasked),
            purchase: signal(Purchase::None),
            asks: Inbox::new(),
            told: Inbox::new(),
        };
        let _asks = spawn({
            let shop = shop.clone();
            async move {
                loop {
                    for ask in shop.asks.next().await {
                        match &ask {
                            Ask::Offers(_) => shop.offers.set(Offers::Asking),
                            Ask::Buy(_) => shop.purchase.set(Purchase::Buying),
                        }
                        shop.store.ask(ask, &shop.told).await;
                    }
                }
            }
        });
        // The store answers when it pleases, and not only to a question: a
        // purchase approved later, a subscription renewed.
        let _told = spawn({
            let shop = shop.clone();
            async move {
                loop {
                    for told in shop.told.next().await {
                        shop.hear(told);
                    }
                }
            }
        });
        shop
    }

    fn hear(&self, told: Told) {
        match told {
            Told::Offers { products, local } => self.offers.set(listed(products, local)),
            Told::NoOffers(cause) => {
                log::warn!("the shop: no offers: {cause}");
                self.offers
                    .set(Offers::Failed("The store could not be reached."));
            }
            Told::Bought { product, signed } => self.purchase.set(Purchase::Bought {
                product,
                signed: signed.chars().count(),
            }),
            Told::Cancelled => self.purchase.set(Purchase::Cancelled),
            Told::Pending => self.purchase.set(Purchase::Pending),
            Told::Failed(cause) => {
                log::warn!("the shop: {cause}");
                self.purchase
                    .set(Purchase::Failed("The purchase did not complete."));
            }
        }
    }
}

/// What the store's Swift side answered ([`crate::storekit`]): a line of JSON,
/// as `ios/store.swift` writes it. `local` is whether the local test store
/// answers.
pub fn heard(answer: &str, local: bool) -> Told {
    let Ok(answer) = answer.parse::<JsonValue>() else {
        return Told::Failed(format!("the store's answer is not JSON: {answer}"));
    };
    let text = |value: &JsonValue| value.as_str().unwrap_or_default().to_owned();
    if let Some(offers) = answer.get("offers").and_then(JsonValue::as_array) {
        let products = offers
            .iter()
            .map(|offer| Product {
                id: text(&offer["id"]),
                title: text(&offer["title"]),
                price: text(&offer["price"]),
            })
            .collect();
        Told::Offers { products, local }
    } else if let Some(trouble) = answer.get("trouble") {
        Told::NoOffers(text(trouble))
    } else if let Some(product) = answer.get("bought") {
        Told::Bought {
            product: text(product),
            signed: text(&answer["signed"]),
        }
    } else if answer.get("cancelled").is_some() {
        Told::Cancelled
    } else if answer.get("pending").is_some() {
        Told::Pending
    } else if let Some(cause) = answer.get("failed") {
        Told::Failed(text(cause))
    } else {
        Told::Failed(format!("the store's answer says nothing known: {answer}"))
    }
}

/// What a person is told of the store's proof of a purchase.
pub fn proof(signed: usize) -> String {
    format!("The store signed this purchase: {signed} characters, for a server to check.")
}

/// A store that lists nothing has nothing for this app: an identifier it does
/// not know, or products that are not on sale.
///
/// The store lists in the order it pleases, and not the same one twice: the
/// rows are put back in the app's ([`PRODUCTS`]).
fn listed(mut products: Vec<Product>, local: bool) -> Offers {
    if products.is_empty() {
        return Offers::Failed("The store has nothing for sale for this app.");
    }
    let place = |product: &Product| {
        PRODUCTS
            .iter()
            .position(|known| *known == product.id)
            .unwrap_or(PRODUCTS.len())
    };
    products.sort_by_key(place);
    Offers::Listed { products, local }
}

/// Which store answered, for a person to read.
pub fn storefront(local: bool) -> &'static str {
    if local {
        "Apple's local test store · no account, nothing is charged"
    } else {
        "The App Store"
    }
}

/// What a purchase is told as: the product by the store's own name for it.
pub fn receipt(product: &str, products: &[Product], local: bool) -> String {
    let name = products
        .iter()
        .find(|offer| offer.id == product)
        .map_or(product, |offer| offer.title.as_str());
    if local {
        format!("Subscribed: {name}. The test store charged nothing.")
    } else {
        format!("Subscribed: {name}.")
    }
}

/// The section, under the hub's.
pub(crate) fn shop_view(shop: &Shop) -> AnyElement {
    let (offers, purchase) = (shop.offers, shop.purchase);
    let section = view()
        .test_id(SHOP_TEST_ID)
        .flex_col()
        .px(px(16.0))
        .pt(px(20.0))
        .gap_y(px(10.0))
        .child(
            text("PREMIUM")
                .text_size(px(15.0))
                .font_weight(FontWeight::EXTRA_BOLD)
                .letter_spacing(px(0.5))
                .text_color(c(theme::PRIMARY)),
        );
    if matches!(shop.store, Store::Unavailable) {
        return section
            .child(note("Buying is tried on iOS only."))
            .into_element();
    }
    let ask_offers = {
        let asks = shop.asks.clone();
        move |_: &()| asks.push(Ask::Offers(PRODUCTS.map(str::to_owned).to_vec()))
    };
    let asks = shop.asks.clone();
    section
        .child(
            view()
                .flex_row()
                .flex_wrap()
                .items_center()
                .gap_x(px(12.0))
                .gap_y(px(8.0))
                .child(button(OFFERS_TEST_ID, "Show the offers", false, ask_offers))
                .child(dynamic(move || match offers.get() {
                    Offers::Unasked => note("Nothing is asked of the store until then."),
                    Offers::Asking => note("Asking the store…"),
                    Offers::Listed { local, .. } => good(storefront(local)),
                    Offers::Failed(trouble) => bad(trouble),
                })),
        )
        .child(dynamic(move || {
            let Offers::Listed { products, .. } = offers.get() else {
                return view().into_element();
            };
            let mut list = view().flex_col().gap_y(px(8.0));
            for product in products {
                let buy = {
                    let (asks, id) = (asks.clone(), product.id.clone());
                    move |_: &()| asks.push(Ask::Buy(id.clone()))
                };
                list = list.child(
                    view()
                        .flex_row()
                        .items_center()
                        .gap_x(px(12.0))
                        .px(px(14.0))
                        .py(px(10.0))
                        .rounded(px(12.0))
                        .bg(c(theme::SURFACE_LOW))
                        .child(
                            view()
                                .flex_col()
                                .flex_1()
                                .child(
                                    text(product.title.clone())
                                        .text_size(px(15.0))
                                        .font_weight(FontWeight::BOLD)
                                        .number_of_lines(1)
                                        .text_color(c(theme::ON_SURFACE)),
                                )
                                .child(note(product.price.clone())),
                        )
                        .child(button(&buy_test_id(&product.id), "Subscribe", true, buy)),
                );
            }
            list.into_element()
        }))
        .child(dynamic(move || {
            let (products, local) = match offers.get() {
                Offers::Listed { products, local } => (products, local),
                _ => (Vec::new(), false),
            };
            match purchase.get() {
                Purchase::None => view().into_element(),
                Purchase::Buying => note("Waiting for the store…").into_element(),
                Purchase::Bought { product, signed } => view()
                    .flex_col()
                    .gap_y(px(6.0))
                    .child(good(receipt(&product, &products, local)))
                    .child(note(proof(signed)))
                    .into_element(),
                Purchase::Cancelled => note("Nothing was bought.").into_element(),
                Purchase::Pending => {
                    note("The purchase waits for someone's approval.").into_element()
                }
                Purchase::Failed(trouble) => bad(trouble).into_element(),
            }
        }))
        .into_element()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_stores_answers_are_read_as_swift_writes_them() {
        assert_eq!(
            heard(
                r#"{"offers": [{"id": "premium_yearly", "title": "Premium — yearly", "price": "$49.99"}]}"#,
                true
            ),
            Told::Offers {
                products: vec![Product {
                    id: "premium_yearly".to_owned(),
                    title: "Premium — yearly".to_owned(),
                    price: "$49.99".to_owned(),
                }],
                local: true,
            }
        );
        assert_eq!(
            heard(r#"{"offers": []}"#, false),
            Told::Offers {
                products: Vec::new(),
                local: false
            }
        );
        assert_eq!(
            heard(r#"{"trouble": "offline"}"#, false),
            Told::NoOffers("offline".to_owned())
        );
        assert_eq!(
            heard(r#"{"bought": "premium_monthly", "signed": "a.b.c"}"#, true),
            Told::Bought {
                product: "premium_monthly".to_owned(),
                signed: "a.b.c".to_owned(),
            }
        );
        assert_eq!(heard(r#"{"cancelled": true}"#, true), Told::Cancelled);
        assert_eq!(heard(r#"{"pending": true}"#, true), Told::Pending);
        assert_eq!(
            heard(r#"{"failed": "no"}"#, true),
            Told::Failed("no".to_owned())
        );
    }

    #[test]
    fn an_answer_nobody_expected_is_a_failure_and_not_a_purchase() {
        for answer in ["", "not json", "{}", r#"{"sold": "premium_monthly"}"#, "[]"] {
            assert!(matches!(heard(answer, true), Told::Failed(_)), "{answer:?}");
        }
    }

    #[test]
    fn the_stores_proof_is_told_by_its_size() {
        assert_eq!(
            proof(1234),
            "The store signed this purchase: 1234 characters, for a server to check."
        );
    }

    fn offer(id: &str, title: &str) -> Product {
        Product {
            id: id.to_owned(),
            title: title.to_owned(),
            price: "7,99 €".to_owned(),
        }
    }

    #[test]
    fn a_store_that_lists_nothing_is_said_to_have_nothing() {
        assert_eq!(
            listed(Vec::new(), true),
            Offers::Failed("The store has nothing for sale for this app.")
        );
        let products = vec![offer("premium_monthly", "Premium monthly")];
        assert_eq!(
            listed(products.clone(), true),
            Offers::Listed {
                products,
                local: true
            }
        );
    }

    #[test]
    fn the_offers_keep_the_apps_order_whatever_the_stores() {
        let (monthly, yearly, other) = (
            offer("premium_monthly", "Monthly"),
            offer("premium_yearly", "Yearly"),
            offer("something_else", "Else"),
        );
        assert_eq!(
            listed(vec![other.clone(), yearly.clone(), monthly.clone()], false),
            Offers::Listed {
                products: vec![monthly, yearly, other],
                local: false
            }
        );
    }

    #[test]
    fn a_purchase_is_told_by_the_stores_name_for_it_and_what_it_cost() {
        let products = [offer("premium_monthly", "Premium monthly")];
        assert_eq!(
            receipt("premium_monthly", &products, true),
            "Subscribed: Premium monthly. The test store charged nothing."
        );
        assert_eq!(
            receipt("premium_monthly", &products, false),
            "Subscribed: Premium monthly."
        );
        // Bought before anything was listed: the identifier is all there is.
        assert_eq!(
            receipt("premium_yearly", &[], false),
            "Subscribed: premium_yearly."
        );
    }

    #[test]
    fn the_test_store_is_never_taken_for_the_real_one() {
        assert_ne!(storefront(true), storefront(false));
        assert!(storefront(true).contains("nothing is charged"));
    }

    #[test]
    fn buying_is_offered_where_there_is_a_store_to_try() {
        let offered = matches!(Store::of_this_platform(), Store::Apple);
        assert_eq!(offered, cfg!(target_os = "ios"));
    }
}
