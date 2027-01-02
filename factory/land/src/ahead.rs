//! Works out untouched land before anybody gets there, on a thread of its own. It is the same
//! land whoever works it out, so the only thing that changes is how long the game waits for it.
use crate::{Cell, Land, Map};
use std::{
    collections::VecDeque,
    sync::{Arc, Condvar, Mutex},
    thread::JoinHandle,
};

#[derive(Default)]
struct Work {
    wanted: VecDeque<(Arc<Map>, Cell)>,
    worker: Option<JoinHandle<()>>,
    stopped: bool,
}

static WORK: Mutex<Work> =
    Mutex::new(Work { wanted: VecDeque::new(), worker: None, stopped: false });
static NEWS: Condvar = Condvar::new();

fn around(chunk: Cell) -> impl Iterator<Item = Cell> {
    (0..27).map(move |i| [chunk[0] + i % 3 - 1, chunk[1] + i / 3 % 3 - 1, chunk[2] + i / 9 - 1])
}

fn work() {
    let mut work = WORK.lock().unwrap();
    while !work.stopped {
        let Some((map, chunk)) = work.wanted.pop_front() else {
            work = NEWS.wait(work).unwrap();
            continue;
        };
        drop(work);
        for near in around(chunk) {
            map.chunk(near);
        }
        drop(map);
        work = WORK.lock().unwrap();
    }
}

impl Land {
    /// Gets these chunks ready to draw, first to last, in place of any asked for earlier.
    pub fn make_ahead(&self, chunks: &[Cell]) {
        let mut work = WORK.lock().unwrap();
        if work.stopped {
            return;
        }
        work.wanted = chunks.iter().map(|&chunk| (self.map.clone(), chunk)).collect();
        if work.worker.is_none() {
            work.worker = std::thread::Builder::new().name("land".into()).spawn(self::work).ok();
        }
        NEWS.notify_one();
    }

    /// Whether `surface` has all it needs for this chunk, so that it is quick.
    pub fn is_ready(&self, chunk: Cell) -> bool {
        around(chunk).all(|near| self.changed.contains_key(&near) || self.map.has(near))
    }
}

/// Ends the thread. The game's library must not be unloaded while it runs.
pub fn stop() {
    let mut work = WORK.lock().unwrap();
    work.stopped = true;
    work.wanted.clear();
    let worker = work.worker.take();
    drop(work);
    NEWS.notify_all();
    if let Some(worker) = worker {
        let _ = worker.join();
    }
}
