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

//! What a finished run counts for its piece, and the pieces in progress (change:
//! add-music-practice-places). The device decides what a score frees or masters;
//! the server keeps the runs and the places so that every device sees the same.

use cymbra_platform::{AppError, Result};
use serde_json::Value;

/// How many runs of a piece are returned: what a curve shows.
pub const TRIES_KEPT: i64 = 20;

/// The most changes of place in one call: the pieces a device keeps.
pub const MAX_PLACE_CHANGES: usize = 200;

const MAX_MUTED_PIECES: usize = 32;
const MAX_ID_LEN: usize = 64;

/// The way a piece was played: the scores of each are kept apart.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub enum PlayedWay {
    #[default]
    Whole,
    RightHand,
    LeftHand,
    PartOfKit,
}

impl PlayedWay {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Whole => "whole",
            Self::RightHand => "right_hand",
            Self::LeftHand => "left_hand",
            Self::PartOfKit => "part_of_kit",
        }
    }

    /// Of a stored value; the table accepts no other.
    pub fn from_stored(way: &str) -> Self {
        match way {
            "right_hand" => Self::RightHand,
            "left_hand" => Self::LeftHand,
            "part_of_kit" => Self::PartOfKit,
            _ => Self::Whole,
        }
    }
}

/// A finished run, as it counts for its piece.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct PieceRun {
    /// 0..=100.
    pub score: f32,
    pub way: PlayedWay,
    /// The kit pieces left out.
    pub muted: Vec<String>,
    pub at_speed: bool,
    pub without_wait: bool,
    /// Whether the piece has nothing written for a second hand.
    pub one_handed: bool,
}

impl PieceRun {
    /// What a client that says nothing about it has sent: read from the detail of the
    /// session. Without one, a run of the whole piece that masters nothing.
    pub fn from_detail(score: f32, detail: &str) -> Self {
        let detail: Value = serde_json::from_str(detail).unwrap_or_default();
        Self {
            score,
            way: match detail["hands"].as_str() {
                Some("right") => PlayedWay::RightHand,
                Some("left") => PlayedWay::LeftHand,
                _ => PlayedWay::Whole,
            },
            at_speed: detail["speed"].as_f64().is_some_and(|speed| speed >= 0.995),
            without_wait: detail["waitOnsetCount"].as_f64() == Some(0.0),
            ..Self::default()
        }
    }

    /// The run a client describes, refused when it cannot be true.
    pub fn checked(mut self) -> Result<Self> {
        if !self.score.is_finite() {
            return Err(AppError::InvalidArgument("invalid run score".into()));
        }
        if self.muted.len() > MAX_MUTED_PIECES || self.muted.iter().any(|m| m.len() > MAX_ID_LEN) {
            return Err(AppError::InvalidArgument("invalid kit pieces".into()));
        }
        self.score = self.score.clamp(0.0, 100.0);
        Ok(self)
    }
}

/// One of the last runs of a piece.
#[derive(Debug, Clone, PartialEq)]
pub struct RunTry {
    pub session_id: String,
    pub played_at_ms: i64,
    pub score: f32,
    pub way: PlayedWay,
    pub muted: Vec<String>,
}

/// The best run of one part of a piece.
#[derive(Debug, Clone, PartialEq)]
pub struct PartBest {
    pub way: PlayedWay,
    pub score: f32,
    pub muted: Vec<String>,
}

/// Whether a piece is in progress, as last said by a device.
#[derive(Debug, Clone, PartialEq)]
pub struct PlaceState {
    pub held: bool,
    pub changed_at_ms: i64,
    /// `None`: chosen on the home and not played yet.
    pub started_at_ms: Option<i64>,
}

/// Everything the runs of a piece tell.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct PieceProgress {
    /// Best run of the whole piece at normal speed without Wait Mode.
    pub best_mastering_pct: Option<f32>,
    pub one_handed: bool,
    pub part_bests: Vec<PartBest>,
    pub run_count: i64,
    /// The last [`TRIES_KEPT`], oldest first.
    pub tries: Vec<RunTry>,
    /// `None` when no device has said anything.
    pub place: Option<PlaceState>,
}

/// A piece that took or left a place.
#[derive(Debug, Clone, PartialEq)]
pub struct PlaceChange {
    pub score_id: String,
    pub state: PlaceState,
}

/// The changes to store, dated `now` at the latest: a device whose clock is ahead must
/// not win over every later change.
pub fn checked_changes(changes: Vec<PlaceChange>, now_ms: i64) -> Result<Vec<PlaceChange>> {
    if changes.len() > MAX_PLACE_CHANGES {
        return Err(AppError::InvalidArgument("too many places".into()));
    }
    changes
        .into_iter()
        .map(|mut change| {
            if change.score_id.is_empty() || change.score_id.len() > MAX_ID_LEN {
                return Err(AppError::InvalidArgument("invalid score id".into()));
            }
            let state = &mut change.state;
            if state.changed_at_ms <= 0 || state.started_at_ms.is_some_and(|at| at <= 0) {
                return Err(AppError::InvalidArgument("invalid date of a place".into()));
            }
            state.changed_at_ms = state.changed_at_ms.min(now_ms);
            state.started_at_ms = state.started_at_ms.map(|at| at.min(now_ms));
            Ok(change)
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_run_is_read_from_the_detail_of_an_older_app() {
        let run = PieceRun::from_detail(91.0, r#"{"hands":"both","speed":1.0,"waitOnsetCount":0}"#);
        assert_eq!(run.way, PlayedWay::Whole);
        assert!(run.at_speed && run.without_wait);

        let slow =
            PieceRun::from_detail(91.0, r#"{"hands":"right","speed":0.75,"waitOnsetCount":4}"#);
        assert_eq!(slow.way, PlayedWay::RightHand);
        assert!(!slow.at_speed && !slow.without_wait);
        let left = PieceRun::from_detail(50.0, r#"{"hands":"left"}"#);
        assert_eq!(left.way, PlayedWay::LeftHand);
    }

    #[test]
    fn a_run_without_a_detail_is_whole_and_masters_nothing() {
        for detail in ["", "not json", "{}", "[]"] {
            let expected = PieceRun {
                score: 64.0,
                ..Default::default()
            };
            assert_eq!(PieceRun::from_detail(64.0, detail), expected, "{detail}");
        }
    }

    #[test]
    fn a_described_run_is_checked() {
        let run = |score, muted: Vec<String>| PieceRun {
            score,
            muted,
            way: PlayedWay::PartOfKit,
            ..Default::default()
        };
        assert_eq!(run(140.0, vec![]).checked().unwrap().score, 100.0);
        assert!(run(f32::NAN, vec![]).checked().is_err());
        assert!(run(50.0, vec!["x".repeat(65)]).checked().is_err());
        assert!(run(50.0, vec!["kick".into(); 33]).checked().is_err());
        assert!(run(50.0, vec!["kick".into()]).checked().is_ok());
    }

    #[test]
    fn each_way_is_stored_and_read_back() {
        for way in [
            PlayedWay::Whole,
            PlayedWay::RightHand,
            PlayedWay::LeftHand,
            PlayedWay::PartOfKit,
        ] {
            assert_eq!(PlayedWay::from_stored(way.as_str()), way);
        }
    }

    fn change(id: &str, at: i64, started: Option<i64>) -> PlaceChange {
        PlaceChange {
            score_id: id.into(),
            state: PlaceState {
                held: true,
                changed_at_ms: at,
                started_at_ms: started,
            },
        }
    }

    #[test]
    fn a_clock_ahead_is_brought_back_to_now() {
        let kept = checked_changes(
            vec![change("a", 900, Some(800)), change("b", 50, None)],
            100,
        );
        assert_eq!(
            kept.unwrap(),
            vec![change("a", 100, Some(100)), change("b", 50, None)]
        );
    }

    #[test]
    fn changes_that_make_no_sense_are_refused() {
        assert!(checked_changes(vec![change("", 1, None)], 9).is_err());
        assert!(checked_changes(vec![change(&"x".repeat(65), 1, None)], 9).is_err());
        assert!(checked_changes(vec![change("a", 0, None)], 9).is_err());
        assert!(checked_changes(vec![change("a", 1, Some(-1))], 9).is_err());
        assert!(checked_changes(vec![change("a", 1, None); 201], 9).is_err());
    }
}
