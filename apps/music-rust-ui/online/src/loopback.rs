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

//! The way back on a desktop: a port of this machine, open for the length of one
//! sign-in. Google sends the person's browser to it with the one-time code, the
//! browser is told it can be closed, and the port shuts.
//!
//! Only this machine can reach it (`127.0.0.1`), and what arrives is only
//! believed if it answers the attempt in progress — [`crate::flow`] checks that.

use std::sync::Arc;
use std::time::Duration;

use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::{Notify, mpsc};
use url::Url;

use crate::Failure;

/// How long a person is waited for: the Flutter app's own patience.
pub const PATIENCE: Duration = Duration::from_secs(180);
/// How long a browser has to say what it wants once it has connected.
const SAY: Duration = Duration::from_secs(10);
/// More than any address Google comes back with.
const LONGEST: usize = 16 * 1024;

/// What the person reads in their browser, once it came back. Whether they are
/// signed in is not known yet: the app says that.
const PAGE: &str = "<!doctype html><html lang=\"en\"><meta charset=\"utf-8\">\
<meta name=\"viewport\" content=\"width=device-width\"><title>Cymbra</title>\
<body style=\"font:17px system-ui;margin:3em;color:#1a1c2e\">\
<p><b>Back to Cymbra.</b></p><p>You can close this tab and return to the app.</p>";

/// The open port.
pub struct Door {
    listener: TcpListener,
    port: u16,
    shut: Arc<Notify>,
}

/// What shuts a [`Door`] nobody will come through: the person gave up.
#[derive(Clone)]
pub struct Shut(Arc<Notify>);

impl Shut {
    pub fn now(&self) {
        // Kept until the door looks, if it is not waiting yet.
        self.0.notify_one();
    }
}

impl Door {
    /// Any free port, which the system picks.
    pub(crate) async fn open() -> Result<Self, Failure> {
        let listener = TcpListener::bind(("127.0.0.1", 0))
            .await
            .map_err(|error| Failure::SignIn(format!("no port to come back to: {error}")))?;
        let port = listener
            .local_addr()
            .map_err(|error| Failure::SignIn(format!("no port to come back to: {error}")))?
            .port();
        Ok(Self {
            listener,
            port,
            shut: Arc::default(),
        })
    }

    pub fn port(&self) -> u16 {
        self.port
    }

    pub fn shut(&self) -> Shut {
        Shut(self.shut.clone())
    }

    /// The address the browser came back to — or `None`: nobody came in time,
    /// or the door was shut. Either way the port closes.
    pub(crate) async fn came_back(self, patience: Duration) -> Option<String> {
        tokio::select! {
            address = self.answer() => Some(address),
            () = self.shut.notified() => None,
            () = tokio::time::sleep(patience) => None,
        }
    }

    async fn answer(&self) -> String {
        let (found, mut answers) = mpsc::channel::<String>(1);
        loop {
            tokio::select! {
                Some(target) = answers.recv() => {
                    return format!("http://127.0.0.1:{}{target}", self.port);
                }
                accepted = self.listener.accept() => {
                    let Ok((stream, _)) = accepted else {
                        tokio::task::yield_now().await;
                        continue;
                    };
                    // Each on its own: a browser opens connections it says
                    // nothing on, and asks for an icon nobody has.
                    let found = found.clone();
                    tokio::spawn(async move {
                        if let Some(target) = serve(stream).await {
                            let _ = found.send(target).await;
                        }
                    });
                }
            }
        }
    }
}

/// Hear one request out. `Some` with what was asked for if it is Google's answer.
async fn serve(mut stream: TcpStream) -> Option<String> {
    let target = tokio::time::timeout(SAY, asked(&mut stream))
        .await
        .ok()
        .flatten()
        .filter(|target| is_answer(target));
    let reply = match &target {
        Some(_) => format!(
            "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n\
             Content-Length: {}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n{PAGE}",
            PAGE.len()
        ),
        None => {
            "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".to_owned()
        }
    };
    // A browser that left before the reply still brought its answer.
    let _ = stream.write_all(reply.as_bytes()).await;
    let _ = stream.shutdown().await;
    target
}

/// What a `GET` asks for: the path and the query of its first line.
async fn asked(stream: &mut TcpStream) -> Option<String> {
    let mut heard = Vec::new();
    let mut chunk = [0_u8; 1024];
    while !heard.contains(&b'\n') && heard.len() < LONGEST {
        match stream.read(&mut chunk).await {
            Ok(0) | Err(_) => break,
            Ok(read) => heard.extend_from_slice(&chunk[..read]),
        }
    }
    target(&String::from_utf8_lossy(&heard))
}

fn target(request: &str) -> Option<String> {
    let mut words = request.lines().next()?.split_ascii_whitespace();
    match (words.next()?, words.next()?) {
        ("GET", target) if target.starts_with('/') => Some(target.to_owned()),
        _ => None,
    }
}

/// Google comes back with a code, or with why there is none.
fn is_answer(target: &str) -> bool {
    Url::parse(&format!("http://127.0.0.1{target}")).is_ok_and(|url| {
        url.query_pairs()
            .any(|(key, _)| key == "code" || key == "error")
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// What a browser does: ask, and read the reply.
    async fn browse(port: u16, request: &str) -> String {
        let mut stream = TcpStream::connect(("127.0.0.1", port))
            .await
            .expect("the door is open");
        stream
            .write_all(request.as_bytes())
            .await
            .expect("the request is sent");
        let mut reply = String::new();
        stream
            .read_to_string(&mut reply)
            .await
            .expect("the reply is read");
        reply
    }

    #[test]
    fn only_a_get_of_a_path_is_heard() {
        assert_eq!(
            target("GET /?code=1 HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n").as_deref(),
            Some("/?code=1")
        );
        assert_eq!(target("POST /?code=1 HTTP/1.1\r\n\r\n"), None);
        assert_eq!(target("GET http://elsewhere/ HTTP/1.1\r\n\r\n"), None);
        assert_eq!(target("GET\r\n\r\n"), None);
        assert_eq!(target(""), None);
    }

    #[test]
    fn an_answer_holds_a_code_or_an_error() {
        assert!(is_answer("/?state=s&code=4%2Fabc"));
        assert!(is_answer("/?error=access_denied&state=s"));
        assert!(!is_answer("/favicon.ico"));
        assert!(!is_answer("/?decode=1"));
        assert!(!is_answer("/"));
    }

    #[tokio::test]
    async fn the_browser_comes_back_with_the_code_and_is_told_to_close() {
        let door = Door::open().await.expect("a port");
        let port = door.port();
        let came_back = tokio::spawn(door.came_back(PATIENCE));

        // A connection that says nothing, and an icon: neither is the answer.
        let silent = TcpStream::connect(("127.0.0.1", port))
            .await
            .expect("the door is open");
        let icon = browse(port, "GET /favicon.ico HTTP/1.1\r\nHost: x\r\n\r\n").await;
        assert!(icon.starts_with("HTTP/1.1 404"), "{icon}");

        let reply = browse(
            port,
            "GET /?state=s&code=4%2Fabc&scope=openid HTTP/1.1\r\nHost: x\r\n\r\n",
        )
        .await;
        assert!(reply.starts_with("HTTP/1.1 200 OK"), "{reply}");
        assert!(reply.contains("Back to Cymbra"), "{reply}");
        assert_eq!(
            came_back.await.expect("the door's task ends"),
            Some(format!(
                "http://127.0.0.1:{port}/?state=s&code=4%2Fabc&scope=openid"
            ))
        );
        drop(silent);

        // Used once: the port is closed.
        assert!(TcpStream::connect(("127.0.0.1", port)).await.is_err());
    }

    #[tokio::test]
    async fn a_door_shut_or_left_alone_gives_nothing() {
        let door = Door::open().await.expect("a port");
        // Shut before anyone waits: remembered.
        door.shut().now();
        assert_eq!(door.came_back(PATIENCE).await, None);

        let door = Door::open().await.expect("a port");
        assert_eq!(door.came_back(Duration::from_millis(20)).await, None);
    }
}
