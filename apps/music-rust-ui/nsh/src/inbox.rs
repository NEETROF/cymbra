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

//! How key presses reach the screen: a queue any thread can push to, and that a
//! task of the nsh engine awaits. The hub's requests wait in one too
//! ([`crate::hub`]): what a press asks for is answered by a task of the app's.
//!
//! CoreMIDI calls back on a thread of its own; nsh's reactive graph lives on the
//! engine thread. The two meet here, the way nsh's own `run_on_main_thread` hands
//! its result back: a mutex, and the engine task's waker called from the other
//! thread. It is also the seam the headless tests play through — a test pushes the
//! same messages a keyboard would.

use std::future::Future;
use std::pin::Pin;
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::task::{Context, Poll, Waker};

use music_ui_play::KeyEvent;

/// What the play screen is told from outside the engine thread.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Message {
    Key(KeyEvent),
    /// The keyboards being listened to, by name. Sent whenever the set changes.
    Keyboards(Vec<String>),
    /// No keyboard can be listened to, and why.
    Unavailable(String),
    /// That many milliseconds passed: the clock of a test, which has no frames.
    Tick(u32),
}

struct Shared<M> {
    queue: Vec<M>,
    waker: Option<Waker>,
}

/// The queue. Cloning it gives another handle on the same queue.
pub struct Inbox<M = Message>(Arc<Mutex<Shared<M>>>);

impl<M> Clone for Inbox<M> {
    fn clone(&self) -> Self {
        Self(self.0.clone())
    }
}

impl<M> Default for Inbox<M> {
    fn default() -> Self {
        Self(Arc::new(Mutex::new(Shared {
            queue: Vec::new(),
            waker: None,
        })))
    }
}

impl<M> Inbox<M> {
    pub fn new() -> Self {
        Self::default()
    }

    fn lock(&self) -> MutexGuard<'_, Shared<M>> {
        // A panic while the lock was held leaves a queue that is still a queue.
        self.0.lock().unwrap_or_else(PoisonError::into_inner)
    }

    pub fn push(&self, message: M) {
        self.extend([message]);
    }

    /// Queue `messages`, in order, and wake whoever awaits [`Inbox::next`].
    pub fn extend(&self, messages: impl IntoIterator<Item = M>) {
        let waker = {
            let mut shared = self.lock();
            shared.queue.extend(messages);
            shared.waker.take()
        };
        if let Some(waker) = waker {
            waker.wake();
        }
    }

    /// Everything queued, in order, as soon as there is something.
    pub fn next(&self) -> Next<'_, M> {
        Next(self)
    }
}

/// The future of [`Inbox::next`].
pub struct Next<'a, M = Message>(&'a Inbox<M>);

impl<M> Future for Next<'_, M> {
    type Output = Vec<M>;

    fn poll(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output> {
        let mut shared = self.0.lock();
        if shared.queue.is_empty() {
            shared.waker = Some(cx.waker().clone());
            Poll::Pending
        } else {
            Poll::Ready(std::mem::take(&mut shared.queue))
        }
    }
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::{AtomicU32, Ordering};
    use std::task::Wake;

    use super::*;

    struct Count(AtomicU32);

    impl Wake for Count {
        fn wake(self: Arc<Self>) {
            self.0.fetch_add(1, Ordering::SeqCst);
        }
    }

    fn key(pitch: u8) -> Message {
        Message::Key(KeyEvent::Down {
            pitch,
            velocity: 80,
        })
    }

    #[test]
    fn an_empty_inbox_waits_and_a_push_from_another_thread_wakes_it() {
        let inbox = Inbox::new();
        let count = Arc::new(Count(AtomicU32::new(0)));
        let waker = Waker::from(count.clone());
        let mut cx = Context::from_waker(&waker);

        let mut next = inbox.next();
        assert!(Pin::new(&mut next).poll(&mut cx).is_pending());

        let remote = inbox.clone();
        std::thread::spawn(move || remote.extend([key(60), key(64)]))
            .join()
            .expect("the pushing thread ends");
        assert_eq!(count.0.load(Ordering::SeqCst), 1);
        assert_eq!(
            Pin::new(&mut next).poll(&mut cx),
            Poll::Ready(vec![key(60), key(64)])
        );
        // Taken once: the queue is empty again.
        assert!(Pin::new(&mut inbox.next()).poll(&mut cx).is_pending());
    }

    #[test]
    fn messages_pushed_before_anyone_waits_are_kept_in_order() {
        let inbox = Inbox::new();
        inbox.push(Message::Keyboards(vec!["Piano".into()]));
        inbox.push(key(60));
        let waker = Waker::from(Arc::new(Count(AtomicU32::new(0))));
        let mut cx = Context::from_waker(&waker);
        assert_eq!(
            Pin::new(&mut inbox.next()).poll(&mut cx),
            Poll::Ready(vec![Message::Keyboards(vec!["Piano".into()]), key(60)])
        );
    }
}
