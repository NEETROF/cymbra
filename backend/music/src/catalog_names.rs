//! A catalogue score's names in the app's languages, and the search text built from
//! them (change: localize-music-catalog-names). Pure logic: the storage is in
//! `pg_catalog_names.rs`.

use cymbra_musicxml_core::search_text;
use cymbra_platform::{AppError, Result};

use crate::catalog_edit::derive_keys;

/// The languages a catalogue score can be named in: those of the app.
pub const NAME_LANGS: [&str; 4] = ["en", "fr", "es", "it"];

/// A score's title and composer in one language, each optional.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct LocalizedName {
    pub lang: String,
    pub title: Option<String>,
    pub composer: Option<String>,
}

impl LocalizedName {
    /// Nothing is named: the row has no reason to exist.
    pub fn is_empty(&self) -> bool {
        self.title.is_none() && self.composer.is_none()
    }
}

/// Refuses a language the app does not have.
pub fn check_lang(lang: &str) -> Result<()> {
    if NAME_LANGS.contains(&lang) {
        return Ok(());
    }
    Err(AppError::InvalidArgument(format!(
        "unknown language {lang:?}"
    )))
}

/// The two stored texts the search reads.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SearchTexts {
    /// Every title and composer, original and translated.
    pub all: String,
    /// The composers only, for the author filter.
    pub composers: String,
}

impl SearchTexts {
    pub fn build(title: Option<&str>, composer: Option<&str>, names: &[LocalizedName]) -> Self {
        let titles = title
            .into_iter()
            .chain(names.iter().filter_map(|n| n.title.as_deref()));
        let composers: Vec<&str> = composer
            .into_iter()
            .chain(names.iter().filter_map(|n| n.composer.as_deref()))
            .collect();
        Self {
            all: search_text(titles.chain(composers.iter().copied())),
            composers: search_text(composers),
        }
    }
}

/// A stored score as the search rebuild sees it.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SearchableRow {
    pub id: String,
    pub title: Option<String>,
    pub composer: Option<String>,
    pub title_norm: Option<String>,
    pub work_key: String,
    pub texts: SearchTexts,
    pub names: Vec<LocalizedName>,
}

/// The derived values a row should hold.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SearchKeys {
    pub title_norm: Option<String>,
    pub work_key: String,
    pub texts: SearchTexts,
}

impl SearchableRow {
    /// What the row's derived values should be. A `title_norm` that is missing while
    /// the row has a title is repaired together with the `work_key` built from it;
    /// otherwise both are kept, since changing a `work_key` regroups the catalogue.
    pub fn expected_keys(&self) -> SearchKeys {
        let (title_norm, work_key) = if self.title.is_some() && self.title_norm.is_none() {
            let keys = derive_keys(self.title.as_deref(), self.composer.as_deref());
            (keys.title_norm, keys.work_key)
        } else {
            (self.title_norm.clone(), self.work_key.clone())
        };
        SearchKeys {
            title_norm,
            work_key,
            texts: SearchTexts::build(self.title.as_deref(), self.composer.as_deref(), &self.names),
        }
    }

    /// Whether the stored values already are the expected ones.
    pub fn is_up_to_date(&self) -> bool {
        let keys = self.expected_keys();
        keys.title_norm == self.title_norm
            && keys.work_key == self.work_key
            && keys.texts == self.texts
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn name(lang: &str, title: Option<&str>, composer: Option<&str>) -> LocalizedName {
        LocalizedName {
            lang: lang.into(),
            title: title.map(Into::into),
            composer: composer.map(Into::into),
        }
    }

    #[test]
    fn texts_hold_every_language_and_keep_composers_apart() {
        let texts = SearchTexts::build(
            Some("Für Elise"),
            Some("Beethoven"),
            &[
                name("fr", Some("La Lettre à Élise"), None),
                name("es", None, Some("Ludwig van Beethoven")),
            ],
        );
        assert_eq!(texts.all, " fur elise la lettre a beethoven ludwig van ");
        assert_eq!(texts.composers, " beethoven ludwig van ");
        assert_eq!(SearchTexts::build(None, None, &[]), SearchTexts::default());
    }

    #[test]
    fn only_the_apps_languages_are_accepted() {
        assert!(check_lang("it").is_ok());
        assert!(matches!(
            check_lang("de"),
            Err(AppError::InvalidArgument(_))
        ));
    }

    #[test]
    fn a_missing_title_key_is_repaired_with_its_work_key() {
        let row = SearchableRow {
            title: Some("Étude".into()),
            composer: Some("Chopin".into()),
            work_key: "chopin::".into(),
            ..Default::default()
        };
        assert!(!row.is_up_to_date());
        let keys = row.expected_keys();
        assert_eq!(keys.title_norm.as_deref(), Some("etude"));
        assert_eq!(keys.work_key, "chopin::etude");
    }

    #[test]
    fn an_existing_work_key_is_never_changed() {
        let mut row = SearchableRow {
            title: Some("Étude".into()),
            composer: Some("Frédéric Chopin".into()),
            title_norm: Some("etude".into()),
            work_key: "chopin::etude".into(),
            ..Default::default()
        };
        assert_eq!(row.expected_keys().work_key, "chopin::etude");
        row.texts = row.expected_keys().texts;
        assert!(row.is_up_to_date());
    }
}
