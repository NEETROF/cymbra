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

//! `backfill-opening-notes` — give stored scores their opening notes and their kit
//! facets (changes: add-music-opening-notes, extend-music-catalogue-filters).
//!
//! Streams every catalog and user score back from the object store, once, and derives
//! `opening_notes`, `kit_pieces` and `has_open_hi_hat` the way ingestion does. No other column is touched; a score that
//! cannot be read keeps its row as is. Idempotent: a second run reports no change.
//!
//! Usage (dry run by default — prints what WOULD change, writes nothing):
//!     cargo run -p cymbra-music --bin backfill-opening-notes
//!     cargo run -p cymbra-music --bin backfill-opening-notes -- --apply

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    cymbra_music::ops::facet_command(
        "backfill-opening-notes",
        cymbra_music::PgAddedFacetsRepo::new,
        cymbra_music::added_facets,
    )
    .await
}
