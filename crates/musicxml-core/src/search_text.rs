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

//! The catalogue search's text rules (change: localize-music-catalog-names).
//!
//! The stored search text and the player's query go through the SAME folding, so
//! what one side writes the other can find. Separate from
//! [`normalize_text`](crate::normalize_text) on purpose: that one feeds `work_key`,
//! and changing it would regroup the whole catalogue.
//!
//! The app filters a player's own uploads with a Dart copy of these rules; the
//! table in `testdata/search_cases.json` is run by both sides.

use unicode_normalization::UnicodeNormalization;

/// Most words of a query that are looked at; the rest are ignored.
pub const MAX_QUERY_WORDS: usize = 8;

/// Fewest letters a word needs before a small misspelling is tolerated.
pub const MIN_TYPO_LETTERS: usize = 4;

/// Fewest letters a word needs to match in the middle of another one.
pub const MIN_INNER_LETTERS: usize = 3;

/// Words that only link others in English, French, Spanish and Italian.
const LINK_WORDS: &[&str] = &[
    "a", "al", "an", "and", "au", "aux", "by", "con", "d", "da", "de", "degli", "dei", "del",
    "della", "delle", "dello", "des", "di", "du", "e", "ed", "el", "en", "et", "for", "from",
    "gli", "i", "il", "in", "l", "la", "las", "le", "les", "lo", "los", "of", "on", "para", "per",
    "por", "pour", "the", "to", "un", "una", "une", "with", "y",
];

/// Words that only announce a number ("No. 2", "n° 2", "numéro 2").
const NUMBER_MARKERS: &[&str] = &["no", "numero"];

/// Splits `s` into folded words: no accents, no case, punctuation as separators,
/// ligatures expanded, `opus` as `op`, and number markers dropped before a number.
pub fn fold_words(s: &str) -> Vec<String> {
    let mut spaced = String::with_capacity(s.len());
    for c in s.to_lowercase().nfd() {
        match c {
            '\u{0300}'..='\u{036F}' => {}
            'œ' => spaced.push_str("oe"),
            'æ' => spaced.push_str("ae"),
            'ß' => spaced.push_str("ss"),
            'ø' => spaced.push('o'),
            'ł' => spaced.push('l'),
            '№' => spaced.push_str(" no "),
            // "n°2" and "nº2" announce a number; elsewhere the sign means nothing.
            '°' | 'º' if spaced == "n" || spaced.ends_with(" n") => spaced.push_str("o "),
            '°' | 'º' => spaced.push(' '),
            // "op9" and "bwv846" read as two words, like "op. 9".
            c if c.is_ascii_digit() => {
                if spaced.chars().next_back().is_some_and(char::is_alphabetic) {
                    spaced.push(' ');
                }
                spaced.push(c);
            }
            c if c.is_alphanumeric() => spaced.push(c),
            _ => spaced.push(' '),
        }
    }
    let raw: Vec<&str> = spaced.split_whitespace().collect();
    raw.iter()
        .enumerate()
        .filter(|(i, w)| {
            !(NUMBER_MARKERS.contains(w) && raw.get(i + 1).is_some_and(|n| is_number(n)))
        })
        .map(|(_, w)| if *w == "opus" { "op" } else { w }.to_string())
        .collect()
}

/// The stored form of a set of names: every distinct word once, with a space on
/// each side of each word so a whole word can be matched. Empty when no name
/// holds a word.
pub fn search_text<'a>(names: impl IntoIterator<Item = &'a str>) -> String {
    let words = distinct(names.into_iter().flat_map(fold_words));
    if words.is_empty() {
        return String::new();
    }
    format!(" {} ", words.join(" "))
}

fn is_number(word: &str) -> bool {
    word.bytes().all(|b| b.is_ascii_digit())
}

/// The words of `it` in order, each kept once.
fn distinct(it: impl Iterator<Item = String>) -> Vec<String> {
    let mut seen = std::collections::HashSet::new();
    it.filter(|w| seen.insert(w.clone())).collect()
}

/// One word a score must contain to match a query.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SearchWord {
    /// Matches the same whole number only: "9" is not in "Op. 29".
    Number(String),
    /// Matches any part of a word, so results follow the typing. One or two letters
    /// match only the beginning of a word: inside words they are nearly everywhere,
    /// which is both slow and useless ("op" is in "Chopin").
    Text(String),
}

impl SearchWord {
    pub fn as_str(&self) -> &str {
        match self {
            Self::Number(w) | Self::Text(w) => w,
        }
    }

    /// The fragment of a [`search_text`] that proves the word is there. Holds only
    /// letters, digits and spaces, so it is safe inside a `LIKE` pattern.
    pub fn fragment(&self) -> String {
        match self {
            Self::Number(w) => format!(" {w} "),
            Self::Text(w) if w.chars().count() < MIN_INNER_LETTERS => format!(" {w}"),
            Self::Text(w) => w.clone(),
        }
    }

    /// Whether a small misspelling of this word is tolerated.
    pub fn tolerates_typo(&self) -> bool {
        matches!(self, Self::Text(w)
            if w.chars().count() >= MIN_TYPO_LETTERS && w.chars().all(char::is_alphabetic))
    }
}

/// A folded query. The default value is the blank query, which matches everything.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SearchQuery {
    words: Vec<SearchWord>,
    /// Something was typed, but it holds no word ("%", "…").
    unusable: bool,
}

impl SearchQuery {
    pub fn parse(query: &str) -> Self {
        let all = distinct(fold_words(query).into_iter());
        let ignorable =
            |w: &String| LINK_WORDS.contains(&w.as_str()) || NUMBER_MARKERS.contains(&w.as_str());
        let kept: Vec<String> = if all.iter().all(ignorable) {
            all
        } else {
            all.into_iter().filter(|w| !ignorable(w)).collect()
        };
        let words: Vec<SearchWord> = kept
            .into_iter()
            .take(MAX_QUERY_WORDS)
            .map(|w| {
                if is_number(&w) {
                    SearchWord::Number(w)
                } else {
                    SearchWord::Text(w)
                }
            })
            .collect();
        Self {
            unusable: words.is_empty() && !query.trim().is_empty(),
            words,
        }
    }

    pub fn words(&self) -> &[SearchWord] {
        &self.words
    }

    /// Nothing was typed: no constraint.
    pub fn is_blank(&self) -> bool {
        self.words.is_empty() && !self.unusable
    }

    /// Something was typed that no name can contain.
    pub fn matches_nothing(&self) -> bool {
        self.unusable
    }

    /// The words as one text, to compare a title with.
    pub fn text(&self) -> String {
        let words: Vec<&str> = self.words.iter().map(SearchWord::as_str).collect();
        words.join(" ")
    }

    /// Whether `search_text` holds every word, without tolerating a misspelling.
    pub fn matches_exactly(&self, search_text: &str) -> bool {
        !self.unusable
            && self
                .words
                .iter()
                .all(|w| search_text.contains(&w.fragment()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::Value;

    fn cases(section: &str) -> Vec<Value> {
        let table: Value =
            serde_json::from_str(include_str!("../testdata/search_cases.json")).unwrap();
        table[section].as_array().unwrap().clone()
    }

    fn strings(v: &Value) -> Vec<String> {
        let items = v.as_array().unwrap().iter();
        items.map(|s| s.as_str().unwrap().to_string()).collect()
    }

    #[test]
    fn folds_every_shared_case() {
        for c in cases("fold") {
            let input = c["in"].as_str().unwrap();
            assert_eq!(fold_words(input), strings(&c["out"]), "{input:?}");
        }
    }

    #[test]
    fn splits_every_shared_query() {
        for c in cases("query") {
            let input = c["in"].as_str().unwrap();
            let q = SearchQuery::parse(input);
            let words: Vec<&str> = q.words().iter().map(SearchWord::as_str).collect();
            assert_eq!(words, strings(&c["out"]), "{input:?}");
        }
    }

    #[test]
    fn matches_every_shared_case() {
        for c in cases("match") {
            let names = strings(&c["names"]);
            let text = search_text(names.iter().map(String::as_str));
            let query = c["query"].as_str().unwrap();
            assert_eq!(
                SearchQuery::parse(query).matches_exactly(&text),
                c["matches"].as_bool().unwrap(),
                "{query:?} in {text:?}"
            );
        }
    }

    #[test]
    fn stored_text_holds_each_word_once_between_spaces() {
        assert_eq!(
            search_text(["Für Elise", "La Lettre à Élise"]),
            " fur elise la lettre a "
        );
        assert_eq!(search_text(["...", ""]), "");
    }

    #[test]
    fn blank_and_unusable_queries_are_told_apart() {
        assert!(SearchQuery::parse("  ").is_blank());
        assert!(!SearchQuery::parse("  ").matches_nothing());
        assert!(SearchQuery::parse("%").matches_nothing());
        assert!(!SearchQuery::parse("%").is_blank());
        assert_eq!(SearchQuery::default(), SearchQuery::parse(""));
        assert_eq!(SearchQuery::parse("Lettre à Élise").text(), "lettre elise");
    }

    #[test]
    fn only_words_of_four_letters_or_more_tolerate_a_typo() {
        let tolerant = |q: &str| SearchQuery::parse(q).words()[0].tolerates_typo();
        assert!(tolerant("bach"));
        assert!(!tolerant("sol"));
        assert!(!tolerant("1812"));
    }

    #[test]
    fn a_lone_numero_sign_announces_a_number() {
        assert_eq!(fold_words("Étude № 3"), ["etude", "3"]);
        assert_eq!(fold_words("90° turn"), ["90", "turn"]);
    }
}
