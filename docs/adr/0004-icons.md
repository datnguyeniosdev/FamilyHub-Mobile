# Icons: 44 single-path SVG files

Status: accepted

## Decision
Stroke SVGs (about 250 bytes each, 10 KB total) rendered by flutter_svg with a colour filter. No icon font, no raster.

## Why
One asset serves all three themes and any colour. Smaller than Material Icons font. Optional next step: compile to vector_graphics at build time for faster decode. Decorative icons are hidden from screen readers.
