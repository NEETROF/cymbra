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

//! Today's session on every device of an account (change: add-music-daily-session):
//! the rules of what is kept. The SQL is in [`pg_daily_session`](crate::pg_daily_session).

use async_trait::async_trait;
use chrono::NaiveDate;
use cymbra_platform::{AppError, Result};

use crate::erasure::predates_erasure;

/// Most activities one call may send: weeks of practice offline.
pub const MAX_DONE: usize = 100;
/// Longest id of a course or a piece.
const MAX_ITEM_ID: usize = 200;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ActivityKind {
    Lesson,
    Piece,
    Review,
}

impl ActivityKind {
    const ALL: [Self; 3] = [Self::Lesson, Self::Piece, Self::Review];

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Lesson => "lesson",
            Self::Piece => "piece",
            Self::Review => "review",
        }
    }

    pub fn parse(s: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|k| k.as_str() == s)
    }
}

/// One activity done on a day of the player.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DoneActivity {
    pub kind: ActivityKind,
    pub item_id: String,
    pub local_day: NaiveDate,
    pub done_at_ms: i64,
}

/// How many activities make a day.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct DailyGoal {
    pub activities: i32,
    pub changed_at_ms: i64,
}

/// Where the learning path starts (change: add-music-placement-test).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PathPlacement {
    /// Empty when the player starts from the beginning without the test.
    pub lesson_id: String,
    pub placed_at_ms: i64,
}

/// What a device sends, or reads back.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct DayState {
    pub done: Vec<DoneActivity>,
    pub goal: Option<DailyGoal>,
    pub placement: Option<PathPlacement>,
}

/// Storage port of the session.
#[cfg_attr(test, mockall::automock)]
#[async_trait]
pub trait DailySessionRepo: Send + Sync {
    /// Adds `news` to what is known of the user, all or nothing, and returns `day`.
    async fn sync(&self, user: &str, day: NaiveDate, news: DayState) -> Result<DayState>;
}

pub fn parse_day(day: &str) -> Result<NaiveDate> {
    NaiveDate::parse_from_str(day, "%Y-%m-%d")
        .map_err(|_| AppError::InvalidArgument("a day is written YYYY-MM-DD".into()))
}

/// What of `news` may be stored: refuses what no app sends, drops what was done before
/// the erasure, and brings back to `now` what a clock ahead dated later, so that it
/// cannot win over every change to come.
pub fn admissible(news: DayState, erased_at: i64, now: i64) -> Result<DayState> {
    let refuse = |why: &str| Err(AppError::InvalidArgument(why.into()));
    if news.done.len() > MAX_DONE {
        return refuse("too many activities");
    }
    if news
        .done
        .iter()
        .any(|a| a.item_id.is_empty() || a.item_id.len() > MAX_ITEM_ID)
    {
        return refuse("an activity needs the id of its course or piece");
    }
    if news.goal.is_some_and(|g| !(1..=3).contains(&g.activities)) {
        return refuse("a goal is 1 to 3 activities");
    }
    if news
        .placement
        .as_ref()
        .is_some_and(|p| p.lesson_id.len() > MAX_ITEM_ID)
    {
        return refuse("the id of the lesson is too long");
    }
    Ok(DayState {
        done: news
            .done
            .into_iter()
            .filter(|a| !predates_erasure(a.done_at_ms, erased_at))
            .map(|a| DoneActivity {
                done_at_ms: a.done_at_ms.min(now),
                ..a
            })
            .collect(),
        goal: news
            .goal
            .filter(|g| !predates_erasure(g.changed_at_ms, erased_at))
            .map(|g| DailyGoal {
                changed_at_ms: g.changed_at_ms.min(now),
                ..g
            }),
        placement: news
            .placement
            .filter(|p| !predates_erasure(p.placed_at_ms, erased_at))
            .map(|p| PathPlacement {
                placed_at_ms: p.placed_at_ms.min(now),
                ..p
            }),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lesson(id: &str, at: i64) -> DoneActivity {
        DoneActivity {
            kind: ActivityKind::Lesson,
            item_id: id.into(),
            local_day: parse_day("2026-12-31").unwrap(),
            done_at_ms: at,
        }
    }

    fn goal(activities: i32, at: i64) -> Option<DailyGoal> {
        Some(DailyGoal {
            activities,
            changed_at_ms: at,
        })
    }

    fn placement(lesson: &str, at: i64) -> Option<PathPlacement> {
        Some(PathPlacement {
            lesson_id: lesson.into(),
            placed_at_ms: at,
        })
    }

    #[test]
    fn a_kind_reads_back_as_it_is_written() {
        for kind in ActivityKind::ALL {
            assert_eq!(ActivityKind::parse(kind.as_str()), Some(kind));
        }
        assert_eq!(ActivityKind::parse("nap"), None);
    }

    #[test]
    fn a_day_is_a_real_date() {
        assert!(parse_day("2026-12-31").is_ok());
        assert!(parse_day("2026-02-30").is_err());
        assert!(parse_day("today").is_err());
    }

    #[test]
    fn what_predates_the_erasure_is_dropped() {
        let news = DayState {
            done: vec![lesson("a", 10), lesson("b", 11)],
            goal: goal(3, 10),
            placement: placement("b", 10),
        };
        let kept = admissible(news, 10, 100).unwrap();
        assert_eq!(kept.done, [lesson("b", 11)]);
        assert_eq!(kept.goal, None);
        assert_eq!(kept.placement, None);
    }

    #[test]
    fn a_clock_ahead_does_not_win_for_ever() {
        let news = DayState {
            done: vec![lesson("a", 500)],
            goal: goal(1, 500),
            placement: placement("", 500),
        };
        let kept = admissible(news, 0, 100).unwrap();
        assert_eq!(kept.done[0].done_at_ms, 100);
        assert_eq!(kept.goal.unwrap().changed_at_ms, 100);
        assert_eq!(kept.placement, placement("", 100));
    }

    #[test]
    fn refuses_what_no_app_sends() {
        let bad = [
            DayState {
                done: vec![lesson("a", 1); MAX_DONE + 1],
                ..DayState::default()
            },
            DayState {
                done: vec![lesson("", 1)],
                ..DayState::default()
            },
            DayState {
                done: vec![lesson(&"x".repeat(MAX_ITEM_ID + 1), 1)],
                ..DayState::default()
            },
            DayState {
                goal: goal(0, 1),
                ..DayState::default()
            },
            DayState {
                goal: goal(4, 1),
                ..DayState::default()
            },
            DayState {
                placement: placement(&"x".repeat(MAX_ITEM_ID + 1), 1),
                ..DayState::default()
            },
        ];
        for news in bad {
            assert!(admissible(news, 0, 100).is_err());
        }
    }
}
