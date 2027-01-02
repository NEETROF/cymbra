# Design

## Decisions

1. **`data-theme` on the root element, set by an inline script before the first paint.** Each look is
   written once in CSS, and a page never flashes in the other look. Without script the site keeps
   its former look and the button, which could do nothing, is hidden.
2. **`localStorage`, key `cymbra-theme`, written only on a click.** Nothing is sent, and a visitor who
   never uses the button keeps nothing and follows the device.
3. **The Music page keeps its own colours and typefaces**; it only takes light or dark from the site.
