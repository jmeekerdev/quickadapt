//! Which side of its screen the focused window is on, so the shell can put
//! the dock beside it instead of across the screen from it.
//!
//! niri reports a tiled window's column and size but not where the view is
//! scrolled, so this follows the view the way niri moves it with
//! `center-focused-column "never"`: it scrolls only as far as it must to show
//! the focused column. A guess that drifts is corrected at the next edge.

use crate::model::Window;
use std::collections::HashMap;

/// niri's default gap between columns. Only shifts positions a little.
const GAP: f64 = 16.0;
/// Within this fraction of the middle, keep the side we had (a maximized or
/// centered window has no side of its own).
const DEADBAND: f64 = 0.08;

#[derive(Default)]
pub struct Tracker {
    /// Scroll position of each workspace's view.
    views: HashMap<u64, f64>,
    side: Option<&'static str>,
}

impl Tracker {
    /// Update for the current focus and return the side, if there is one yet.
    pub fn update(&mut self, focused: Option<&Window>, windows: &HashMap<u64, Window>, width: f64) -> Option<&'static str> {
        if let Some(center) = focused.and_then(|w| self.center(w, windows, width)) {
            let off = center - width / 2.0;
            if off.abs() > width * DEADBAND || self.side.is_none() {
                self.side = Some(if off < 0.0 { "left" } else { "right" });
            }
        }
        self.side
    }

    /// The focused tile's centre, in screen x.
    fn center(&mut self, win: &Window, windows: &HashMap<u64, Window>, width: f64) -> Option<f64> {
        let layout = win.layout.as_ref()?;
        if let Some((x, _)) = layout.tile_pos_in_workspace_view {
            return Some(x + layout.tile_size.0 / 2.0);
        }
        let (col, _) = layout.pos_in_scrolling_layout?;
        let ws = win.workspace_id?;

        // Column widths on this workspace (a column is as wide as its tiles).
        let mut cols: HashMap<usize, f64> = HashMap::new();
        for w in windows.values().filter(|w| w.workspace_id == Some(ws) && !w.is_floating) {
            if let Some(l) = &w.layout {
                if let Some((c, _)) = l.pos_in_scrolling_layout {
                    let e = cols.entry(c).or_default();
                    *e = e.max(l.tile_size.0);
                }
            }
        }
        let x0: f64 = cols.iter().filter(|(c, _)| **c < col).map(|(_, w)| w + GAP).sum();
        let x1 = x0 + layout.tile_size.0;
        let total: f64 = cols.values().sum::<f64>() + GAP * cols.len().saturating_sub(1) as f64;

        let view = self.views.entry(ws).or_insert(0.0);
        if total <= width {
            *view = 0.0;
        } else {
            if x0 < *view {
                *view = x0;
            } else if x1 > *view + width {
                *view = x1 - width;
            }
            *view = view.clamp(0.0, total - width);
        }
        Some((x0 + x1) / 2.0 - *view)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::WindowLayout;

    fn win(id: u64, col: usize, w: f64) -> Window {
        Window {
            id,
            workspace_id: Some(1),
            layout: Some(WindowLayout { pos_in_scrolling_layout: Some((col, 1)), tile_size: (w, 1000.0), ..Default::default() }),
            ..Default::default()
        }
    }
    fn all(ws: &[Window]) -> HashMap<u64, Window> {
        ws.iter().map(|w| (w.id, w.clone())).collect()
    }

    #[test]
    fn two_halves() {
        let ws = all(&[win(1, 1, 950.0), win(2, 2, 950.0)]);
        let mut t = Tracker::default();
        assert_eq!(t.update(ws.get(&1), &ws, 1920.0), Some("left"));
        assert_eq!(t.update(ws.get(&2), &ws, 1920.0), Some("right"));
    }

    #[test]
    fn follows_scrolling() {
        // Three half-width columns: focusing the third scrolls it to the right
        // edge, then the second is on the left, without scrolling back.
        let ws = all(&[win(1, 1, 950.0), win(2, 2, 950.0), win(3, 3, 950.0)]);
        let mut t = Tracker::default();
        assert_eq!(t.update(ws.get(&1), &ws, 1920.0), Some("left"));
        assert_eq!(t.update(ws.get(&3), &ws, 1920.0), Some("right"));
        assert_eq!(t.update(ws.get(&2), &ws, 1920.0), Some("left"));
        assert_eq!(t.update(ws.get(&1), &ws, 1920.0), Some("left"));
    }

    #[test]
    fn full_width_keeps_side() {
        let ws = all(&[win(1, 1, 950.0), win(2, 2, 950.0), win(3, 3, 1900.0)]);
        let mut t = Tracker::default();
        assert_eq!(t.update(ws.get(&2), &ws, 1920.0), Some("right"));
        assert_eq!(t.update(ws.get(&3), &ws, 1920.0), Some("right"));
        assert_eq!(t.update(ws.get(&1), &ws, 1920.0), Some("left"));
        assert_eq!(t.update(ws.get(&3), &ws, 1920.0), Some("left"));
    }

    #[test]
    fn floating_uses_position() {
        let mut f = win(9, 1, 400.0);
        f.is_floating = true;
        f.layout.as_mut().unwrap().tile_pos_in_workspace_view = Some((1400.0, 100.0));
        let ws = all(&[f]);
        assert_eq!(Tracker::default().update(ws.get(&9), &ws, 1920.0), Some("right"));
    }
}
