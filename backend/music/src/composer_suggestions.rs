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
//! Composer names offered while the player types (change:
//! extend-music-catalogue-filters). Pure rules over the spellings the catalogue
//! holds; the query is [`crate::catalog_search::CatalogSearchRepo::composer_counts`].

use std::cmp::Reverse;
use std::collections::BTreeMap;

use cymbra_musicxml_core::search_text::{MAX_QUERY_WORDS, fold_words};

/// Letters or digits to type before anything is suggested.
const MIN_TYPED: usize = 2;

/// Most names suggested at once.
const MAX_SUGGESTIONS: usize = 5;

/// One composer, whatever the spellings of the name.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ComposerSuggestion {
    /// The most frequent spelling, as written in the scores.
    pub name: String,
    /// The words every spelling holds: the author filter that finds them all, where
    /// `name` would miss the others if it carries dates.
    pub author: String,
}

/// The folded words to look for; none when too little was typed to suggest anything.
pub fn typed_words(typed: &str) -> Vec<String> {
    let mut words = fold_words(typed);
    words.truncate(MAX_QUERY_WORDS);
    if words.iter().map(|w| w.chars().count()).sum::<usize>() < MIN_TYPED {
        words.clear();
    }
    words
}

/// The composers of `spellings` (each with its number of scores) that have, for each
/// of `words`, a word beginning with it. Most scores first.
pub fn suggest(words: &[String], spellings: Vec<(String, i64)>) -> Vec<ComposerSuggestion> {
    let mut composers: BTreeMap<Vec<String>, Vec<(String, i64)>> = BTreeMap::new();
    for (name, scores) in spellings {
        let key = plain_words(&name);
        if words.iter().all(|w| key.iter().any(|k| k.starts_with(w))) {
            composers.entry(key).or_default().push((name, scores));
        }
    }
    let mut ranked: Vec<(i64, ComposerSuggestion)> = composers
        .into_iter()
        .filter_map(|(key, mut spellings)| {
            let total = spellings.iter().map(|(_, scores)| scores).sum();
            // On a tie, the shortest spelling: the one without dates.
            spellings.sort_by_key(|(name, scores)| (Reverse(*scores), name.len(), name.clone()));
            let (name, _) = spellings.into_iter().next()?;
            let name = name.trim().to_string();
            let author = key.join(" ");
            Some((total, ComposerSuggestion { name, author }))
        })
        .collect();
    // Stable: composers with as many scores stay in alphabetical order.
    ranked.sort_by_key(|(total, _)| Reverse(*total));
    ranked
        .into_iter()
        .take(MAX_SUGGESTIONS)
        .map(|(_, composer)| composer)
        .collect()
}

/// The words of a name without its dates and its text in brackets. A name that holds
/// nothing else keeps them.
fn plain_words(name: &str) -> Vec<String> {
    let mut words = fold_words(&without_brackets(name));
    words.retain(|w| !is_year(w));
    if words.is_empty() {
        fold_words(name)
    } else {
        words
    }
}

fn is_year(word: &str) -> bool {
    word.len() == 4 && word.bytes().all(|b| b.is_ascii_digit())
}

/// `name` without its bracketed parts. A bracket that is never closed hides nothing.
fn without_brackets(name: &str) -> String {
    let mut out = String::new();
    let mut rest = name;
    while let Some(open) = rest.find(['(', '[']) {
        let close = if rest[open..].starts_with('(') {
            ')'
        } else {
            ']'
        };
        let Some(length) = rest[open..].find(close) else {
            break;
        };
        out.push_str(&rest[..open]);
        out.push(' ');
        rest = &rest[open + length + 1..];
    }
    out.push_str(rest);
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use cymbra_musicxml_core::{SearchQuery, search_text};

    fn suggestions(typed: &str, spellings: &[(&str, i64)]) -> Vec<ComposerSuggestion> {
        let spellings = spellings.iter().map(|(n, c)| (n.to_string(), *c)).collect();
        suggest(&typed_words(typed), spellings)
    }

    fn names(typed: &str, spellings: &[(&str, i64)]) -> Vec<String> {
        let found = suggestions(typed, spellings);
        found.into_iter().map(|c| c.name).collect()
    }

    #[test]
    fn nothing_is_looked_for_under_two_letters() {
        for typed in ["", " ", "s", "é.", "…"] {
            assert!(typed_words(typed).is_empty(), "{typed:?}");
        }
        assert_eq!(typed_words("Sç"), ["sc"]);
        assert_eq!(typed_words("j. s"), ["j", "s"]);
    }

    #[test]
    fn a_word_of_the_name_begins_with_the_letters() {
        let all = [
            ("Franz Schubert", 3),
            ("Robert Schumann", 9),
            ("Giovanni Boschi", 20),
        ];
        assert_eq!(names("sch", &all), ["Robert Schumann", "Franz Schubert"]);
        assert_eq!(names("SCHUB fr", &all), ["Franz Schubert"]);
        assert_eq!(
            names("dvořák", &[("Antonin Dvorak", 1)]),
            ["Antonin Dvorak"]
        );
    }

    #[test]
    fn spellings_of_one_name_are_one_suggestion_that_finds_them_all() {
        let bach = [
            ("Johann Sebastian Bach (1685-1750)", 5),
            ("Johann Sebastian Bach", 4),
            ("JOHANN SEBASTIAN BACH", 1),
            ("Johann Sebastian Bach, 1685–1750", 1),
            ("Johann-Sebastian Bach [arr.]", 1),
            ("Johann Sebastian Bach (1685-1750", 1),
        ];
        let found = suggestions("bach", &bach);
        assert_eq!(found.len(), 1);
        assert_eq!(found[0].name, "Johann Sebastian Bach (1685-1750)");
        let filter = SearchQuery::parse(&found[0].author);
        for (spelling, _) in bach {
            assert!(
                filter.matches_exactly(&search_text([spelling])),
                "{spelling}"
            );
        }
    }

    #[test]
    fn the_scores_of_every_spelling_count_in_the_order() {
        let all = [
            ("Carl Czerny", 4),
            ("Frédéric Chopin", 3),
            ("Frederic Chopin", 2),
            ("Cécile Chaminade", 4),
        ];
        assert_eq!(names("ch", &all), ["Frédéric Chopin", "Cécile Chaminade"]);
    }

    #[test]
    fn a_tie_shows_the_spelling_without_dates() {
        let all = [("Erik Satie (1866-1925)", 2), ("Erik Satie", 2)];
        assert_eq!(names("satie", &all), ["Erik Satie"]);
    }

    #[test]
    fn at_most_five_names() {
        let all: Vec<(String, i64)> = (0..8).map(|i| (format!("Bach {i}"), i)).collect();
        let found = suggest(&typed_words("bach"), all);
        assert_eq!(found.len(), 5);
        assert_eq!(found[0].name, "Bach 7");
    }

    #[test]
    fn a_name_only_in_brackets_is_kept() {
        assert_eq!(names("tra", &[("(Traditional)", 2)]), ["(Traditional)"]);
        assert_eq!(names("art", &[("Bach [Artist]", 2)]), Vec::<String>::new());
    }
}
