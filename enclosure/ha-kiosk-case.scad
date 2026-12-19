// HA kiosk counter case: Raspberry Pi 5 + Armor Lite V5 cooler + HC-SR501 PIR
//
// Box coordinates (mm), viewed from the front:
//   x = left -> right, y = front (0) -> back, z = up.
// Layout: PIR dome on the front face (next to the GPIO header),
//         power + micro-HDMI out the back, USB/Ethernet out the LEFT side,
//         microSD slot on the right, fan grille in the lid.
//
// Export one part at a time:  openscad -D 'part="base"' -o base.stl ha-kiosk-case.scad
part = "assembly"; // [base, lid, lid_inlay, lid_color, fit_test, assembly]

$fn = 56;

// ---------- General ----------
wall     = 2.5;
floor_t  = 2;
lid_t    = 2;
corner_r = 3;
fit      = 0.3;   // lid lip clearance per side

// ---------- Raspberry Pi 5 (+ Armor Lite V5), measured Dec 2026 ----------
pcb        = [85, 56, 1.6];
hole_from_sd   = [3.5, 61.5];  // mounting holes, from the microSD (non-USB) end
hole_from_gpio = [3.5, 52.5];  // mounting holes, from the GPIO long edge
standoff_h = 5;     // clears the cooler's push-pins and the SD card under the board
standoff_d = 6;
pi_mount   = "peg"; // "peg" = push-fit pins, no hardware; "screw" = M2.5 self-tapping
peg_d      = 2.6;   // Pi holes are 2.75 mm
peg_h      = 2.8;
pilot_d    = 2.2;   // M2.5 self-tap pilot (screw mode)
stack_h    = 17.4;  // measured: PCB bottom -> top of USB stack / fan
gpio_h     = 18.5;  // measured: PCB bottom -> top of GPIO jumper plugs
wire_room  = 10;    // jumper wires bend over the plugs
// Back-edge port centres, from the microSD end
usbc_x  = 11.2;
hdmi0_x = 25.8;
hdmi1_x = 39.2;
plug_w  = 13;       // room for each plug's overmold
plug_h  = 11;

// ---------- HC-SR501 PIR ----------
pir_pcb     = [32.5, 24.5];  // width x height
pir_depth   = 21.8;          // measured: PCB front -> back of the plugs
pir_dome_d  = 23.6;          // lens hole
pir_flange  = 3;             // lens base thickness between wall and PCB: CHECK with fit_test
pir_hole_dx = 28;            // PCB mounting holes, horizontal spacing
pir_pilot_d = 1.7;           // M2 self-tap pilot
pir_boss_d  = 5;
pir_gap     = 4;             // PIR plugs -> Pi front edge

// ---------- Derived ----------
pcb_x0 = wall + 0.5;                                   // USB end (left); ports poke into the side opening
pcb_y0 = wall + pir_flange + pir_depth + pir_gap;      // GPIO edge
pcb_z  = floor_t + standoff_h;                         // PCB bottom
inner_w = 0.5 + pcb.x + 3.5;                           // 3.5 mm on the SD side for the card
inner_d = (pcb_y0 - wall) + pcb.y + 0.5;
wall_top = pcb_z + gpio_h + wire_room;
outer = [inner_w + 2*wall, inner_d + 2*wall, wall_top];
pir_cx = outer.x / 2;
pir_cz = floor_t + (wall_top - floor_t) / 2;

// Board coordinates -> box coordinates (USB end on the left, GPIO edge at the front)
function bx(from_sd)   = pcb_x0 + pcb.x - from_sd;
function by(from_gpio) = pcb_y0 + from_gpio;

echo(str("Outer size: ", outer.x, " x ", outer.y, " x ", outer.z + lid_t, " mm (with lid)"));

// ---------- Helpers ----------
module rbox(size, r) {
  linear_extrude(size.z) offset(r) offset(-r) square([size.x, size.y]);
}

module mount_points() {
  for (sx = hole_from_sd, gy = hole_from_gpio) translate([bx(sx), by(gy), 0]) children();
}

// ---------- Base ----------
module base() {
  difference() {
    union() {
      difference() {
        rbox(outer, corner_r);
        translate([wall, wall, floor_t]) cube([inner_w, inner_d, wall_top]);
      }
      // Pi standoffs
      mount_points() {
        cylinder(d = standoff_d, h = pcb_z);
        if (pi_mount == "peg") translate([0, 0, pcb_z])
          cylinder(d1 = peg_d, d2 = peg_d - 0.4, h = peg_h);  // through the 1.6 mm board + 1.2 mm
      }
      // PIR bosses: the PIR board rests on these, lens through the front wall
      for (s = [-1, 1]) translate([pir_cx + s * pir_hole_dx / 2, wall - 0.01, pir_cz])
        rotate([-90, 0, 0]) cylinder(d = pir_boss_d, h = pir_flange + 0.01);
    }
    // Pi screw pilots
    if (pi_mount == "screw") mount_points() translate([0, 0, floor_t]) cylinder(d = pilot_d, h = 20);
    // PIR lens hole + screw pilots
    translate([pir_cx, -1, pir_cz]) rotate([-90, 0, 0]) cylinder(d = pir_dome_d, h = wall + 2);
    for (s = [-1, 1]) translate([pir_cx + s * pir_hole_dx / 2, wall + 0.5, pir_cz])
      rotate([-90, 0, 0]) cylinder(d = pir_pilot_d, h = pir_flange + 1);
    // Back: USB-C + both micro-HDMI
    translate([bx(hdmi1_x) - plug_w / 2, outer.y - wall - 1, pcb_z - 2])
      cube([bx(usbc_x) - bx(hdmi1_x) + plug_w, wall + 2, plug_h]);
    // Left: USB + Ethernet
    translate([-1, by(1), pcb_z - 1]) cube([wall + 2, pcb.y - 2, stack_h + 1.5]);
    // Right: microSD (under the board)
    translate([outer.x - wall - 1, by(pcb.y / 2) - 7, floor_t + 0.5]) cube([wall + 2, 14, pcb_z - floor_t + 2]);
    // Right: vent slots high on the wall
    for (i = [0 : 2]) translate([outer.x - wall - 1, by(8), pcb_z + 8 + i * 5])
      cube([wall + 2, pcb.y - 16, 2]);
  }
}

// ---------- Lid ----------
lip_h = 3; lip_t = 1.6;
bump_r = fit + 0.25;   // reaches 0.25 mm past the wall: snug push fit (raise for tighter)
module bump() {
  // round rib centered on the lip face; tapers to nothing at the lip tip for a lead-in
  hull() {
    translate([0, 0, -lip_h]) cylinder(r = 0.01, h = 0.01, $fn = 16);
    translate([0, 0, -lip_h + 1.5]) cylinder(r = bump_r, h = 1.5, $fn = 16);
  }
}
// Signature: two-color inlay on the solid strip above the PIR (lid_inlay = second filament)
sig_text = "AyeJez Kiosk";
sig_font = "Liberation Sans:style=Bold";
sig_size = 8.5;   // cap height-ish, mm
sig_d    = 0.6;   // inlay depth = 3 layers at 0.2 mm
sig_y    = (wall + by(6)) / 2;
module sig(h) {
  translate([outer.x / 2, sig_y, lid_t - sig_d]) linear_extrude(h)
    text(sig_text, size = sig_size, font = sig_font, halign = "center", valign = "center");
}
module lid_inlay() { sig(sig_d); }
module lid() {
  difference() {
    union() {
      rbox([outer.x, outer.y, lid_t], corner_r);
      // lip that drops inside the walls
      translate([wall + fit, wall + fit, -lip_h]) difference() {
        cube([inner_w - 2*fit, inner_d - 2*fit, lip_h]);
        translate([lip_t, lip_t, -1]) cube([inner_w - 2*fit - 2*lip_t, inner_d - 2*fit - 2*lip_t, lip_h + 2]);
      }
      // friction bumps: vertical ribs on the lip's outer faces, ramped at the tip
      x0 = wall + fit; x1 = wall + inner_w - fit;
      y0 = wall + fit; y1 = wall + inner_d - fit;
      for (p = [[x0, y0 + (y1-y0)/4], [x0, y0 + 3*(y1-y0)/4], [x1, y0 + (y1-y0)/4], [x1, y0 + 3*(y1-y0)/4],
                [x0 + (x1-x0)/4, y0], [x0 + 3*(x1-x0)/4, y0], [x0 + (x1-x0)/4, y1], [x0 + 3*(x1-x0)/4, y1]])
        translate([p.x, p.y, 0]) bump();
    }
    sig(sig_d + 1);   // pocket for the inlay
    // fan grille over the Pi
    for (x = [bx(80) : 5 : bx(5)]) translate([x, by(6), -1]) cube([2.5, pcb.y - 12, lid_t + 2]);
  }
}

// ---------- Fit test: PIR wall strip + Pi standoff frame (quick, cheap print) ----------
module fit_test() {
  // Front wall strip with the lens hole and PIR bosses (prints standing up)
  intersection() {
    base();
    translate([pir_cx - 22, -1, 0]) cube([44, wall + pir_flange + 1.5, wall_top]);
  }
  // Standoff pattern on a thin frame, placed beside it
  translate([0, 20, 0]) {
    for (sx = hole_from_sd, gy = hole_from_gpio) translate([bx(sx), by(gy) - pcb_y0, 0]) {
      cylinder(d = standoff_d, h = 1.2 + 3);
      if (pi_mount == "peg") translate([0, 0, 4.2]) cylinder(d1 = peg_d, d2 = peg_d - 0.4, h = peg_h);
    }
    for (gy = hole_from_gpio) hull() for (sx = hole_from_sd) translate([bx(sx), by(gy) - pcb_y0, 0]) cylinder(d = 5, h = 1.2);
    for (sx = hole_from_sd) hull() for (gy = hole_from_gpio) translate([bx(sx), by(gy) - pcb_y0, 0]) cylinder(d = 5, h = 1.2);
  }
}

// ---------- Assembly preview (board + PIR as ghosts) ----------
module assembly() {
  color("#C8551A") base();
  color("#C8551A", 0.85) translate([0, 0, wall_top + 25]) lid();
  %translate([pcb_x0, pcb_y0, pcb_z]) cube([pcb.x, pcb.y, stack_h - 0]);
  %translate([pir_cx - pir_pcb.x / 2, wall + pir_flange, pir_cz - pir_pcb.y / 2]) cube([pir_pcb.x, 1.6, pir_pcb.y]);
}

if (part == "base") base();
else if (part == "lid") rotate([180, 0, 0]) lid();   // print top-down
else if (part == "lid_inlay") rotate([180, 0, 0]) lid_inlay();   // same placement as lid
else if (part == "lid_color") { color("#222") lid(); color("white") lid_inlay(); }   // preview only
else if (part == "fit_test") fit_test();
else assembly();
