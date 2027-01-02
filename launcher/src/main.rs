//! Loamhold Launcher: keeps the game at its newest version and starts it.
//!
//! `loamhold-launcher --update` updates without a window and says what it does (for tests).

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod game;
mod net;
mod own;
#[cfg(test)]
mod tests;
mod window;
mod zip;

use std::time::Instant;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let feed = feed();
    if args.iter().any(|a| a == "--update") {
        if let Err(e) = update(&feed) {
            eprintln!("{e}");
            std::process::exit(1);
        }
        return;
    }
    own::tidy();
    let updated = args.iter().any(|a| a == own::UPDATED);
    if let Err(e) = window::open(feed, !updated) {
        eprintln!("the window did not open: {e}");
        std::process::exit(1);
    }
}

fn feed() -> net::Feed {
    #[cfg(debug_assertions)]
    if let Ok(at) = std::env::var("LOAMHOLD_FEED") {
        return net::Feed { repo: at.clone(), api: at };
    }
    net::Feed::default()
}

fn update(feed: &net::Feed) -> net::Result<()> {
    let began = Instant::now();
    let game = game::Game::open(own::home().ok_or("no home folder")?)?.ok_or("the launcher is open")?;
    let newest = feed.newest()?;
    println!("here: {:?}, newest: {newest}", game.version());
    if game.version().as_ref() != Some(&newest) {
        let last = std::sync::Mutex::new((None, String::new()));
        game.update(&feed.zip(&newest), &newest, &|s| {
            let (kind, text) = (std::mem::discriminant(&s), format!("{:.1} s: {s:?}", began.elapsed().as_secs_f32()));
            let mut last = last.lock().unwrap();
            if last.0 != Some(kind) {
                println!("{}\n{text}", last.1);
            }
            *last = (Some(kind), text);
        })?;
        println!("{}", last.into_inner().unwrap().1);
    }
    println!("{:.1} s: {newest} is in {}", began.elapsed().as_secs_f32(), game.dir().display());
    game.tidy();
    Ok(())
}
