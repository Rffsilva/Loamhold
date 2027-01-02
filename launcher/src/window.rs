//! The window: a picture, what is new, and one button.

use std::sync::mpsc::{Receiver, Sender, channel};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use eframe::egui::{self, Align, Align2, Color32, FontFamily, FontId, Rect, Sense, Stroke, Ui, pos2, vec2};
use egui::text::{LayoutJob, TextFormat};

use crate::game::{Game, Step};
use crate::net::Feed;
use crate::own;

// The colors of the website.
const SOIL: Color32 = Color32::from_rgb(58, 36, 23);
const SAND: Color32 = Color32::from_rgb(243, 234, 210);
const INK: Color32 = Color32::from_rgb(34, 22, 14);
const SHARD: Color32 = Color32::from_rgb(95, 243, 211);
const SHARD_DARK: Color32 = Color32::from_rgb(38, 149, 140);
const SIZE: egui::Vec2 = vec2(960.0, 540.0);
const BAR: f32 = 104.0;
/// How often an open launcher looks for a new version.
const AGAIN: Duration = Duration::from_secs(10 * 60);

#[derive(Clone)]
enum Now {
    Looking,
    Updating(String, Step),
    Ready(String),
    /// What went wrong, and the version that can still be played.
    Trouble(String, Option<String>),
}

struct Shared {
    now: Now,
    notes: String,
    quit: bool,
}

struct Window {
    shared: Arc<Mutex<Shared>>,
    again: Sender<()>,
    game: Option<Arc<Game>>,
    shore: egui::TextureHandle,
    /// The game that was started, and when.
    started: Option<(std::process::Child, Instant)>,
    /// Moving to Applications, or starting the game, did not work.
    trouble: Option<String>,
}

pub fn open(feed: Feed, update_self: bool) -> eframe::Result {
    let icon = image::load_from_memory(include_bytes!("../assets/icon.png")).unwrap().into_rgba8();
    let (width, height) = icon.dimensions();
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_inner_size(SIZE)
            .with_resizable(false)
            .with_maximize_button(false)
            .with_icon(egui::IconData { rgba: icon.into_raw(), width, height }),
        centered: true,
        ..Default::default()
    };
    eframe::run_native("Loamhold Launcher", options, Box::new(move |cc| Ok(Box::new(Window::new(cc, feed, update_self)))))
}

impl Window {
    fn new(cc: &eframe::CreationContext, feed: Feed, update_self: bool) -> Window {
        let ctx = &cc.egui_ctx;
        let mut fonts = egui::FontDefinitions::default();
        for (name, data) in [
            ("rubik", &include_bytes!("../assets/rubik-400.ttf")[..]),
            ("rubik-bold", &include_bytes!("../assets/rubik-800.ttf")[..]),
        ] {
            fonts.font_data.insert(name.into(), Arc::new(egui::FontData::from_static(data)));
        }
        let plain = fonts.families.get_mut(&FontFamily::Proportional).unwrap();
        plain.insert(0, "rubik".into());
        let mut bold = plain.clone();
        bold.insert(0, "rubik-bold".into());
        fonts.families.insert(FontFamily::Name("bold".into()), bold);
        ctx.set_fonts(fonts);
        ctx.set_theme(egui::Theme::Dark);

        let shore = image::load_from_memory(include_bytes!("../assets/shore.jpg")).unwrap().into_rgba8();
        let size = [shore.width() as usize, shore.height() as usize];
        let shore = egui::ColorImage::from_rgba_unmultiplied(size, &shore);
        let shore = ctx.load_texture("shore", shore, egui::TextureOptions::LINEAR);

        let home = own::home().ok_or_else(|| "This computer has no home folder.".to_string());
        let mut opened = home.clone().and_then(Game::open);
        // The launcher that started this one after an update is still closing.
        for _ in 0..50 {
            if update_self || !matches!(opened, Ok(None)) {
                break;
            }
            std::thread::sleep(Duration::from_millis(100));
            opened = home.clone().and_then(Game::open);
        }
        let (game, now) = match opened {
            Ok(Some(g)) => (Some(Arc::new(g)), Now::Looking),
            Ok(None) => (None, Now::Trouble("The launcher is already open in another window.".into(), None)),
            Err(e) => (None, Now::Trouble(e, None)),
        };
        let shared = Arc::new(Mutex::new(Shared { now, notes: String::new(), quit: false }));
        let (again, asked) = channel();
        if let Some(game) = game.clone() {
            let w = Worker { shared: shared.clone(), ctx: ctx.clone(), game, feed };
            std::thread::spawn(move || w.run(asked, update_self));
        }
        Window { shared, again, game, shore, started: None, trouble: None }
    }
}

struct Worker {
    shared: Arc<Mutex<Shared>>,
    ctx: egui::Context,
    game: Arc<Game>,
    feed: Feed,
}

impl Worker {
    fn show(&self, now: Now) {
        self.shared.lock().unwrap().now = now;
        self.ctx.request_repaint();
    }

    fn run(&self, asked: Receiver<()>, update_self: bool) {
        // When that does not work, the launcher that is here still does its job.
        if update_self && own::update(&self.feed) == Ok(true) {
            self.shared.lock().unwrap().quit = true;
            self.ctx.request_repaint();
            return;
        }
        let mut told = String::new();
        loop {
            self.look(&mut told);
            self.game.tidy();
            if let Err(std::sync::mpsc::RecvTimeoutError::Disconnected) = asked.recv_timeout(AGAIN) {
                return;
            }
        }
    }

    /// Look for a new version and fetch it. `told` is the version whose notes are on show.
    fn look(&self, told: &mut String) {
        let here = self.game.version();
        let newest = match self.feed.newest() {
            Ok(v) => v,
            Err(_) => {
                let why = "Can’t reach GitHub to look for updates. Are you online?";
                return self.show(Now::Trouble(why.into(), here));
            }
        };
        if *told != newest
            && let Ok(notes) = self.feed.notes(&newest)
        {
            self.shared.lock().unwrap().notes = notes;
            *told = newest.clone();
        }
        if here.as_ref() == Some(&newest) {
            return self.show(Now::Ready(newest));
        }
        let tell = |s| self.show(Now::Updating(newest.clone(), s));
        match self.game.update(&self.feed.zip(&newest), &newest, &tell) {
            Ok(()) => self.show(Now::Ready(newest)),
            Err(e) => self.show(Now::Trouble(e, here)),
        }
    }
}

impl eframe::App for Window {
    fn ui(&mut self, ui: &mut Ui, _: &mut eframe::Frame) {
        let (now, notes, quit) = {
            let s = self.shared.lock().unwrap();
            (s.now.clone(), s.notes.clone(), s.quit)
        };
        if quit {
            ui.ctx().send_viewport_cmd(egui::ViewportCommand::Close);
        }
        self.watch(ui.ctx());

        let all = ui.ctx().content_rect();
        let whole = Rect::from_min_max(pos2(0.0, 0.0), pos2(1.0, 1.0));
        ui.painter().image(self.shore.id(), Rect::from_min_size(all.min, SIZE), whole, Color32::WHITE);
        ui.painter().text(all.min + vec2(36.0, 24.0), Align2::LEFT_TOP, "Loamhold", bold(50.0), INK);

        if !notes.is_empty() {
            let r = Rect::from_min_max(pos2(all.max.x - 400.0, 24.0), pos2(all.max.x - 24.0, all.max.y - BAR - 24.0));
            ui.painter().rect_filled(r, 0.0, SOIL.gamma_multiply(0.94));
            inside(ui, r.shrink(20.0), |ui| {
                ui.label(egui::RichText::new("What’s new").font(bold(22.0)).color(SHARD));
                ui.add_space(6.0);
                egui::ScrollArea::vertical().auto_shrink(false).show(ui, |ui| write_notes(ui, &notes));
            });
        }

        let bar = Rect::from_min_max(pos2(all.min.x, all.max.y - BAR), all.max);
        ui.painter().rect_filled(bar, 0.0, SOIL);
        let button = Rect::from_min_size(pos2(bar.max.x - 224.0, bar.min.y + 20.0), vec2(200.0, 58.0));
        let words = Rect::from_min_max(bar.min + vec2(36.0, 20.0), pos2(button.min.x - 32.0, bar.max.y - 14.0));
        self.bar(ui, now, words, button);
    }
}

impl Window {
    fn bar(&mut self, ui: &mut Ui, now: Now, words: Rect, button: Rect) {
        let (head, more, done, can_play) = match &now {
            Now::Looking => ("Looking for updates…".into(), String::new(), None, None),
            Now::Updating(v, Step::Comparing) => (format!("Getting version {v}"), String::new(), Some(0.0), None),
            Now::Updating(v, Step::Downloading { got, all }) => (
                format!("Getting version {v}"),
                format!("{} of {} MB", got / 1_000_000, all.div_ceil(1_000_000)),
                Some(*got as f32 / (*all).max(1) as f32),
                None,
            ),
            Now::Updating(v, Step::Unpacking(part)) => {
                (format!("Getting version {v}"), "Almost there: unpacking".into(), Some(*part), None)
            }
            Now::Ready(v) => (format!("Version {v}"), "You have the newest version.".into(), None, Some(v.clone())),
            Now::Trouble(why, Some(v)) => {
                (format!("Version {v}, maybe not the newest"), why.clone(), None, Some(v.clone()))
            }
            Now::Trouble(why, None) => ("That didn’t work".into(), why.clone(), None, None),
        };
        let more = self.trouble.clone().unwrap_or(more);
        let stuck = matches!(now, Now::Trouble(..)) && self.game.is_some();
        inside(ui, words, |ui| {
            ui.spacing_mut().item_spacing = vec2(18.0, 5.0);
            ui.label(egui::RichText::new(head).font(bold(20.0)).color(SAND));
            if let Some(part) = done {
                let (r, _) = ui.allocate_exact_size(vec2(ui.available_width(), 10.0), Sense::hover());
                ui.painter().rect_filled(r, 0.0, INK);
                let full = Rect::from_min_size(r.min, vec2(r.width() * part.clamp(0.0, 1.0), r.height()));
                ui.painter().rect_filled(full, 0.0, SHARD);
            }
            if !more.is_empty() {
                ui.label(egui::RichText::new(more).size(15.0).color(SAND));
            }
            ui.horizontal(|ui| {
                if stuck && can_play.is_some() && link(ui, "Try again") {
                    self.look_again();
                }
                #[cfg(target_os = "macos")]
                if can_play.is_some() && own::homeless() && link(ui, "Keep the launcher in Applications") {
                    match own::settle() {
                        Ok(()) => ui.ctx().send_viewport_cmd(egui::ViewportCommand::Close),
                        Err(e) => self.trouble = Some(e),
                    }
                }
            });
        });
        if can_play.is_some() {
            let starting = self.started.is_some();
            if big_button(ui, button, if starting { "Starting…" } else { "Play" }, !starting) {
                self.play();
            }
        } else if stuck {
            if big_button(ui, button, "Try again", true) {
                self.look_again();
            }
        } else {
            big_button(ui, button, "Play", false);
        }
    }

    fn look_again(&mut self) {
        self.trouble = None;
        self.shared.lock().unwrap().now = Now::Looking;
        let _ = self.again.send(());
    }

    fn play(&mut self) {
        match self.game.as_ref().unwrap().play() {
            Ok(child) => (self.started, self.trouble) = (Some((child, Instant::now())), None),
            Err(e) => self.trouble = Some(e),
        }
    }

    /// Make way for the game once it runs, or say that it stopped at once.
    fn watch(&mut self, ctx: &egui::Context) {
        let Some((child, since)) = &mut self.started else { return };
        match child.try_wait() {
            Ok(Some(s)) if !s.success() => {
                self.started = None;
                self.trouble = Some(format!("Loamhold stopped right after it started ({s})."));
            }
            _ if since.elapsed() > Duration::from_secs(4) => ctx.send_viewport_cmd(egui::ViewportCommand::Close),
            _ => ctx.request_repaint_after(Duration::from_millis(200)),
        }
    }
}

fn bold(size: f32) -> FontId {
    FontId::new(size, FontFamily::Name("bold".into()))
}

fn inside(ui: &mut Ui, r: Rect, add: impl FnOnce(&mut Ui)) {
    ui.scope_builder(egui::UiBuilder::new().max_rect(r).layout(egui::Layout::top_down(Align::Min)), add);
}

fn link(ui: &mut Ui, text: &str) -> bool {
    let text = egui::RichText::new(text).size(15.0).underline().color(SHARD);
    let r = ui.add(egui::Label::new(text).selectable(false).sense(Sense::click()));
    r.on_hover_cursor(egui::CursorIcon::PointingHand).clicked()
}

fn big_button(ui: &mut Ui, r: Rect, text: &str, on: bool) -> bool {
    let sense = if on { Sense::click() } else { Sense::hover() };
    let b = ui.interact(r, ui.scope_id().with("button"), sense);
    let down = if on && b.is_pointer_button_down_on() { 4.0 } else { 0.0 };
    let (face, side, ink) = match (on, b.hovered()) {
        (false, _) => (Color32::from_rgb(92, 70, 54), Color32::from_rgb(29, 17, 10), Color32::from_rgb(190, 174, 152)),
        (true, false) => (SHARD, SHARD_DARK, INK),
        (true, true) => (Color32::from_rgb(150, 250, 228), SHARD_DARK, INK),
    };
    ui.painter().rect_filled(r.translate(vec2(0.0, 6.0)), 0.0, side);
    let top = r.translate(vec2(0.0, down));
    ui.painter().rect_filled(top, 0.0, face);
    if b.has_focus() {
        ui.painter().rect_stroke(top.expand(3.0), 0.0, Stroke::new(2.0, SAND), egui::StrokeKind::Outside);
    }
    ui.painter().text(top.center(), Align2::CENTER_CENTER, text, bold(24.0), ink);
    if on { b.on_hover_cursor(egui::CursorIcon::PointingHand).clicked() } else { false }
}

/// The notes of a release: paragraphs, "- " points and **bold** words.
fn write_notes(ui: &mut Ui, notes: &str) {
    ui.spacing_mut().item_spacing.y = 8.0;
    for line in notes.lines().map(str::trim).filter(|l| !l.is_empty()) {
        let line = line.trim_start_matches('#').trim_start();
        let (point, line) = line.strip_prefix("- ").map_or((false, line), |l| (true, l));
        let mut job = LayoutJob::default();
        job.wrap.max_width = ui.available_width() - if point { 14.0 } else { 0.0 } - 10.0;
        for (i, piece) in line.split("**").enumerate() {
            let font = if i % 2 == 1 { bold(15.0) } else { FontId::proportional(15.0) };
            job.append(piece, 0.0, TextFormat { font_id: font, color: SAND, line_height: Some(21.0), ..Default::default() });
        }
        ui.horizontal_top(|ui| {
            ui.spacing_mut().item_spacing.x = 0.0;
            if point {
                let (r, _) = ui.allocate_exact_size(vec2(14.0, 21.0), Sense::hover());
                ui.painter().rect_filled(Rect::from_center_size(r.left_center() + vec2(3.0, 0.0), vec2(5.0, 5.0)), 0.0, SHARD);
            }
            // Painted, not a label: in a row, a label's second line would begin under the point.
            let text = ui.painter().layout_job(job);
            let (r, _) = ui.allocate_exact_size(text.size(), Sense::hover());
            ui.painter().galley(r.min, text, SAND);
        });
    }
}
