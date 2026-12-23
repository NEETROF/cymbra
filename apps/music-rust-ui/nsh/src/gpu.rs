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

//! The cascade drawn by the graphics processor: a trial, behind `CYMBRA_GPU`
//! (see `PERF.md`).
//!
//! A canvas of nsh's is replayed by the processor on Apple's systems, where a
//! blur is arithmetic on every pixel it covers. nsh also has views an app draws
//! itself with wgpu (`nsh-gpu`), on a thread of their own. This is the cascade
//! as one of those: the same marks the canvas replays
//! ([`crate::stage::cascade_marks`]), each one rectangle the graphics processor
//! fills, with the distance to the mark's edge worked out per pixel — which
//! gives its rounded corners, its outline, and its halo.
//!
//! The main thread lists the marks of each frame onto a [`Board`]; the render
//! thread draws what the board holds.
//!
//! On Android nsh drew nothing for such a view before 0.10.0; it does since,
//! and `CYMBRA_GPU` gives the same view there. From the time it did not, the
//! same [`Painter`] also draws onto a surface of the app's own, behind
//! `CYMBRA_SURFACE` (`android/src/surface.rs`), which is still the cheaper of
//! the two (see `PERF.md`). There the board can also be left a picture that
//! moves by itself ([`Board::play`]): the render thread then draws a frame at
//! every refresh of the screen, whether or not the main thread listed one.

use std::sync::{Arc, Mutex, PoisonError};
use std::time::{Duration, Instant};

use nsh_core::prelude::*;
pub use nsh_gpu::wgpu;
#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
use nsh_gpu::{GpuFrame, GpuRenderer};

use crate::stage::{Mark, Paint, Shape};

/// How many numbers a mark is for the graphics processor: its box, its four
/// corners, its colour at the top and at the bottom, and how it is laid down.
pub(crate) const NUMBERS: usize = 20;

/// A colour as the shader takes it: red, green, blue and opacity, each from
/// nought to one, not yet multiplied by one another.
fn channels(colour: Hsla) -> [f32; 4] {
    let Rgba { r, g, b, a } = Rgba::from(colour);
    [r, g, b, a]
}

/// A mark as the shader takes it.
pub(crate) fn numbers(mark: &Mark) -> [f32; NUMBERS] {
    let (rect, corners) = match mark.shape {
        Shape::Box {
            x,
            y,
            w,
            h,
            corners,
        } => ([x, y, w, h], corners),
        Shape::Disc { x, y, radius } => (
            [x - radius, y - radius, radius * 2.0, radius * 2.0],
            [radius; 4],
        ),
    };
    let (top, bottom, width, sigma) = match mark.paint {
        Paint::Fill(colour) => (colour, colour, 0.0, 0.0),
        Paint::Fade(top, bottom) => (top, bottom, 0.0, 0.0),
        Paint::Stroke(colour, width) => (colour, colour, width, 0.0),
        Paint::Halo(colour, sigma) => (colour, colour, 0.0, sigma),
    };
    let mut numbers = [0.0; NUMBERS];
    numbers[..4].copy_from_slice(&rect);
    numbers[4..8].copy_from_slice(&corners);
    numbers[8..12].copy_from_slice(&channels(top));
    numbers[12..16].copy_from_slice(&channels(bottom));
    numbers[16] = width;
    numbers[17] = sigma;
    numbers
}

/// A picture that moves between two listings: its marks, this long after it
/// was left.
type Moving = Box<dyn Fn(Duration) -> Vec<Mark> + Send>;

/// What the main thread last listed, for the render thread to draw.
#[derive(Default)]
struct Listed {
    /// Which listing this is: it changes with every one.
    turn: u64,
    marks: Vec<f32>,
    /// When the listing was left and how it goes on from there, if it moves by
    /// itself.
    moving: Option<(Instant, Moving)>,
}

impl Listed {
    fn write(&mut self, marks: &[Mark]) {
        self.marks.clear();
        for mark in marks {
            self.marks.extend_from_slice(&numbers(mark));
        }
    }
}

/// Where the marks of the frame to draw are left: written by the main thread,
/// read by the render thread.
#[derive(Clone, Default)]
pub struct Board(Arc<Mutex<Listed>>);

impl std::fmt::Debug for Board {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("Board").field("turn", &self.turn()).finish()
    }
}

/// The name the Android surface that draws a [`Board`] is registered under
/// (`android/src/surface.rs`).
pub const SURFACE: &str = "cymbra/cascade-surface";

impl Board {
    /// The one board a surface of the app's own draws: nsh makes that view,
    /// not the app, so the two meet here.
    pub fn shared() -> Self {
        static SHARED: std::sync::OnceLock<Board> = std::sync::OnceLock::new();
        SHARED.get_or_init(Board::default).clone()
    }

    /// Which listing the board holds: it changes with every one.
    pub fn turn(&self) -> u64 {
        self.0.lock().unwrap_or_else(PoisonError::into_inner).turn
    }

    /// These are the marks to draw now. Returns a number that differs from the
    /// last one: handed to the view as a prop, it is what asks for a frame.
    pub(crate) fn show(&self, marks: &[Mark]) -> u64 {
        let mut listed = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        listed.write(marks);
        listed.moving = None;
        listed.turn += 1;
        listed.turn
    }

    /// The picture is `picture(since)`, `since` being the time passed since
    /// this call: until the next listing the render thread can draw frames of
    /// its own ([`Self::roll`]). Returns a number as [`Self::show`] does.
    #[cfg(any(target_os = "android", test))]
    pub(crate) fn play(&self, picture: impl Fn(Duration) -> Vec<Mark> + Send + 'static) -> u64 {
        let mut listed = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        listed.write(&picture(Duration::ZERO));
        listed.moving = Some((Instant::now(), Box::new(picture)));
        listed.turn += 1;
        listed.turn
    }

    /// Brings a picture that moves by itself to `now`. Says whether the board
    /// holds one: if not, what it holds only changes with the next listing.
    pub fn roll(&self, now: Instant) -> bool {
        let mut listed = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        let marks = match listed.moving.as_ref() {
            Some((left, picture)) => picture(now.saturating_duration_since(*left)),
            None => return false,
        };
        listed.write(&marks);
        true
    }

    /// The marks, as the bytes the graphics processor reads.
    fn bytes(&self) -> Vec<u8> {
        let listed = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        listed
            .marks
            .iter()
            .flat_map(|number| number.to_ne_bytes())
            .collect()
    }
}

/// The shader: one rectangle per mark, a little larger than the mark, and for
/// each of its pixels how much of the mark covers it.
const SHADER: &str = r"
struct View {
    // The view's size in points, and its pixels per point.
    size: vec2<f32>,
    scale: f32,
    spare: f32,
};
@group(0) @binding(0) var<uniform> view: View;

struct Mark {
    @location(0) rect: vec4<f32>,
    // Top left, top right, bottom right, bottom left.
    @location(1) corners: vec4<f32>,
    @location(2) top: vec4<f32>,
    @location(3) bottom: vec4<f32>,
    // The outline's width (0: filled), the halo's sigma (0: no blur).
    @location(4) how: vec4<f32>,
};

struct Pixel {
    @builtin(position) position: vec4<f32>,
    // From the mark's centre, in points; `semi` is half its size. (`half` is
    // a word of Metal's shading language, which the translation trips on.)
    @location(0) at: vec2<f32>,
    @location(1) @interpolate(flat) semi: vec2<f32>,
    @location(2) @interpolate(flat) corners: vec4<f32>,
    @location(3) @interpolate(flat) top: vec4<f32>,
    @location(4) @interpolate(flat) bottom: vec4<f32>,
    @location(5) @interpolate(flat) how: vec4<f32>,
};

@vertex
fn vertex(@builtin(vertex_index) corner: u32, mark: Mark) -> Pixel {
    let unit = vec2<f32>(f32(corner & 1u), f32(corner >> 1u)) * 2.0 - 1.0;
    let semi = mark.rect.zw * 0.5;
    // Room for half the outline, for a halo's reach, and for a soft edge.
    let reach = semi + vec2<f32>(mark.how.x * 0.5 + mark.how.y * 3.0 + 1.0);
    let at = unit * reach;
    let spot = (mark.rect.xy + semi + at) / view.size;
    var pixel: Pixel;
    pixel.position = vec4<f32>(spot.x * 2.0 - 1.0, 1.0 - spot.y * 2.0, 0.0, 1.0);
    pixel.at = at;
    pixel.semi = semi;
    pixel.corners = min(mark.corners, vec4<f32>(min(semi.x, semi.y)));
    pixel.top = mark.top;
    pixel.bottom = mark.bottom;
    pixel.how = mark.how;
    return pixel;
}

// The error function, to a thousandth (Abramowitz and Stegun, 7.1.27).
fn erf(x: f32) -> f32 {
    let a = abs(x);
    var t = 1.0 + (0.278393 + (0.230389 + 0.078108 * (a * a)) * a) * a;
    t = t * t;
    return sign(x) * (1.0 - 1.0 / (t * t));
}

// How far `at` is outside the rounded box (negative: inside), in points.
fn outside(at: vec2<f32>, semi: vec2<f32>, corners: vec4<f32>) -> f32 {
    let above = select(corners.x, corners.y, at.x > 0.0);
    let below = select(corners.w, corners.z, at.x > 0.0);
    let radius = select(above, below, at.y > 0.0);
    let q = abs(at) - semi + vec2<f32>(radius);
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2<f32>(0.0))) - radius;
}

@fragment
fn fragment(pixel: Pixel) -> @location(0) vec4<f32> {
    let down = clamp((pixel.at.y + pixel.semi.y) / max(pixel.semi.y * 2.0, 0.0001), 0.0, 1.0);
    let colour = mix(pixel.top, pixel.bottom, down);
    var cover: f32;
    if (pixel.how.y > 0.0) {
        // A blurred rectangle is the blur of its width times the blur of its
        // height; its corners, far smaller than the blur, are left square.
        let k = 0.70710678 / pixel.how.y;
        let wide = erf((pixel.at.x + pixel.semi.x) * k) - erf((pixel.at.x - pixel.semi.x) * k);
        let high = erf((pixel.at.y + pixel.semi.y) * k) - erf((pixel.at.y - pixel.semi.y) * k);
        cover = 0.25 * wide * high;
    } else {
        var away = outside(pixel.at, pixel.semi, pixel.corners);
        if (pixel.how.x > 0.0) {
            away = abs(away) - pixel.how.x * 0.5;
        }
        // One pixel of soft edge.
        cover = clamp(0.5 - away * view.scale, 0.0, 1.0);
    }
    let opacity = colour.a * cover;
    return vec4<f32>(colour.rgb * opacity, opacity);
}
";

/// What the renderer builds once it knows what it draws into.
struct Tools {
    format: wgpu::TextureFormat,
    pipeline: wgpu::RenderPipeline,
    /// The view's size and scale, for the shader.
    view: wgpu::Buffer,
    bound: wgpu::BindGroup,
    /// The marks, and how many bytes of them there is room for.
    marks: wgpu::Buffer,
    room: u64,
}

fn marks_buffer(device: &wgpu::Device, room: u64) -> wgpu::Buffer {
    device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("cascade marks"),
        size: room,
        usage: wgpu::BufferUsages::VERTEX | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    })
}

impl Tools {
    fn new(device: &wgpu::Device, format: wgpu::TextureFormat) -> Self {
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("cascade"),
            source: wgpu::ShaderSource::Wgsl(SHADER.into()),
        });
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("cascade view"),
            entries: &[wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::VERTEX_FRAGMENT,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            }],
        });
        let view = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("cascade view"),
            size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let bound = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("cascade view"),
            layout: &layout,
            entries: &[wgpu::BindGroupEntry {
                binding: 0,
                resource: view.as_entire_binding(),
            }],
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("cascade"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("cascade"),
            layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &shader,
                entry_point: Some("vertex"),
                compilation_options: wgpu::PipelineCompilationOptions::default(),
                buffers: &[Some(wgpu::VertexBufferLayout {
                    array_stride: (NUMBERS * 4) as wgpu::BufferAddress,
                    step_mode: wgpu::VertexStepMode::Instance,
                    attributes: &wgpu::vertex_attr_array![
                        0 => Float32x4,
                        1 => Float32x4,
                        2 => Float32x4,
                        3 => Float32x4,
                        4 => Float32x4,
                    ],
                })],
            },
            primitive: wgpu::PrimitiveState {
                topology: wgpu::PrimitiveTopology::TriangleStrip,
                ..Default::default()
            },
            depth_stencil: None,
            multisample: wgpu::MultisampleState::default(),
            fragment: Some(wgpu::FragmentState {
                module: &shader,
                entry_point: Some("fragment"),
                compilation_options: wgpu::PipelineCompilationOptions::default(),
                targets: &[Some(wgpu::ColorTargetState {
                    format,
                    // Colours come out already multiplied by their opacity.
                    blend: Some(wgpu::BlendState::PREMULTIPLIED_ALPHA_BLENDING),
                    write_mask: wgpu::ColorWrites::ALL,
                })],
            }),
            multiview_mask: None,
            cache: None,
        });
        let room = (NUMBERS * 4 * 256) as u64;
        Self {
            format,
            pipeline,
            view,
            bound,
            marks: marks_buffer(device, room),
            room,
        }
    }
}

/// Draws what a [`Board`] holds into a picture of the graphics processor's:
/// the part nsh's view and the Android surface have in common.
pub struct Painter {
    board: Board,
    tools: Option<Tools>,
}

/// What a [`Painter`] draws into: the picture, how its colours are stored, and
/// its size in points with the pixels there are to a point.
#[derive(Debug)]
pub struct Sheet<'a> {
    /// The picture.
    pub target: &'a wgpu::TextureView,
    /// How its colours are stored.
    pub format: wgpu::TextureFormat,
    /// Its width and height, in points.
    pub size: (f32, f32),
    /// The pixels to a point.
    pub scale: f32,
    /// What it is cleared to before the marks.
    pub ground: wgpu::Color,
}

impl std::fmt::Debug for Painter {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("Painter").finish_non_exhaustive()
    }
}

impl Painter {
    /// A painter of what `board` holds.
    pub fn new(board: Board) -> Self {
        Self { board, tools: None }
    }

    /// Encodes the board's marks onto `sheet`.
    pub fn paint(
        &mut self,
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        encoder: &mut wgpu::CommandEncoder,
        sheet: &Sheet<'_>,
    ) {
        let bytes = self.board.bytes();
        let view: Vec<u8> = [sheet.size.0, sheet.size.1, sheet.scale, 0.0]
            .iter()
            .flat_map(|number| number.to_ne_bytes())
            .collect();
        if self
            .tools
            .as_ref()
            .is_none_or(|tools| tools.format != sheet.format)
        {
            self.tools = Some(Tools::new(device, sheet.format));
        }
        let Some(tools) = self.tools.as_mut() else {
            return;
        };
        if bytes.len() as u64 > tools.room {
            tools.room = (bytes.len() as u64).next_power_of_two();
            tools.marks = marks_buffer(device, tools.room);
        }
        queue.write_buffer(&tools.view, 0, &view);
        queue.write_buffer(&tools.marks, 0, &bytes);
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            label: Some("cascade"),
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: sheet.target,
                depth_slice: None,
                resolve_target: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(sheet.ground),
                    store: wgpu::StoreOp::Store,
                },
            })],
            depth_stencil_attachment: None,
            timestamp_writes: None,
            occlusion_query_set: None,
            multiview_mask: None,
        });
        if bytes.is_empty() {
            return;
        }
        pass.set_pipeline(&tools.pipeline);
        pass.set_bind_group(0, &tools.bound, &[]);
        pass.set_vertex_buffer(0, tools.marks.slice(..bytes.len() as u64));
        pass.draw(0..4, 0..(bytes.len() / (NUMBERS * 4)) as u32);
    }
}

/// The cascade's renderer in a view of nsh's: draws what its [`Board`] holds.
#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
pub(crate) struct Cascade(Painter);

#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
impl Cascade {
    pub(crate) fn new(board: Board) -> Self {
        Self(Painter::new(board))
    }
}

#[cfg(any(target_os = "macos", target_os = "ios", target_os = "android"))]
impl GpuRenderer for Cascade {
    fn render(&mut self, frame: &mut GpuFrame<'_>) {
        crate::measure::drawn();
        let size = frame.size();
        let (device, queue) = (frame.device().clone(), frame.queue().clone());
        let (format, scale, target) = (frame.format(), frame.scale(), frame.target().clone());
        self.0.paint(
            &device,
            &queue,
            frame.encoder(),
            &Sheet {
                target: &target,
                format,
                size: (size.width.0, size.height.0),
                scale,
                ground: wgpu::Color::TRANSPARENT,
            },
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::theme::{c, ca};

    #[test]
    fn a_mark_is_its_box_its_corners_its_colours_and_how_it_is_laid() {
        let fade = numbers(&Mark {
            shape: Shape::Box {
                x: 10.0,
                y: 20.0,
                w: 30.0,
                h: 40.0,
                corners: [0.0, 0.0, 4.0, 4.0],
            },
            paint: Paint::Fade(ca(0xFF0000, 0.5), c(0x0000FF)),
        });
        assert_eq!(fade[..8], [10.0, 20.0, 30.0, 40.0, 0.0, 0.0, 4.0, 4.0]);
        let near = |got: &[f32], wanted: [f32; 4]| {
            got.iter()
                .zip(wanted)
                .all(|(got, wanted)| (got - wanted).abs() < 0.01)
        };
        assert!(near(&fade[8..12], [1.0, 0.0, 0.0, 0.5]));
        assert!(near(&fade[12..16], [0.0, 0.0, 1.0, 1.0]));
        assert_eq!(fade[16..18], [0.0, 0.0]);
    }

    #[test]
    fn a_disc_is_a_box_as_round_as_it_is_wide_and_a_halo_carries_its_blur() {
        let ring = numbers(&Mark {
            shape: Shape::Disc {
                x: 50.0,
                y: 60.0,
                radius: 8.0,
            },
            paint: Paint::Stroke(c(0xFFFFFF), 2.0),
        });
        assert_eq!(ring[..8], [42.0, 52.0, 16.0, 16.0, 8.0, 8.0, 8.0, 8.0]);
        assert_eq!(ring[16..18], [2.0, 0.0]);
        let halo = numbers(&Mark {
            shape: Shape::Disc {
                x: 0.0,
                y: 0.0,
                radius: 1.0,
            },
            paint: Paint::Halo(c(0xFFFFFF), 8.0),
        });
        assert_eq!(halo[16..18], [0.0, 8.0]);
    }

    #[test]
    fn a_board_holds_the_last_marks_listed_and_says_each_listing_is_new() {
        let board = Board::default();
        let mark = Mark {
            shape: Shape::Disc {
                x: 0.0,
                y: 0.0,
                radius: 1.0,
            },
            paint: Paint::Fill(c(0xFFFFFF)),
        };
        let first = board.show(&[mark, mark]);
        assert_eq!(board.bytes().len(), 2 * NUMBERS * 4);
        let second = board.show(&[mark]);
        assert_ne!(first, second);
        assert_eq!(board.bytes().len(), NUMBERS * 4);
    }

    #[test]
    fn a_picture_left_moving_is_brought_to_the_moment_it_is_drawn_at() {
        let board = Board::default();
        let disc = |x: f32| Mark {
            shape: Shape::Disc {
                x,
                y: 0.0,
                radius: 1.0,
            },
            paint: Paint::Fill(c(0xFFFFFF)),
        };
        let left = |board: &Board| {
            let bytes = board.bytes();
            f32::from_ne_bytes([bytes[0], bytes[1], bytes[2], bytes[3]])
        };
        // A listing that stands still stays what it is.
        board.show(&[disc(5.0)]);
        assert!(!board.roll(Instant::now()));
        assert!((left(&board) - 4.0).abs() < 1e-6);

        // One that moves is where its time says, from the moment it is left.
        let before = Instant::now();
        board.play(move |since| vec![disc(since.as_secs_f32() * 100.0)]);
        assert!((left(&board) + 1.0).abs() < 1e-6);
        assert!(board.roll(before + Duration::from_secs(60)));
        let after_a_minute = left(&board);
        assert!((5990.0..=5999.0).contains(&after_a_minute));
        // Asked about a moment before it was left, it has not moved.
        assert!(board.roll(before));
        assert!((left(&board) + 1.0).abs() < 1e-6);

        // The next listing that stands still stops it.
        board.show(&[disc(5.0)]);
        assert!(!board.roll(Instant::now()));
    }
}
