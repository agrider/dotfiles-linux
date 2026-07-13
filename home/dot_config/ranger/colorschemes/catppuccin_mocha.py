# Catppuccin Mocha Blue for ranger.
# Adapted from the Dracula ranger colorscheme structure.

from __future__ import absolute_import, division, print_function

from ranger.gui.color import bold, default, default_colors, normal, reverse
from ranger.gui.colorscheme import ColorScheme

# Nearest xterm-256 approximations for the Catppuccin Mocha palette.
ROSEWATER = 224
FLAMINGO = 224
PINK = 218
MAUVE = 183
RED = 211
MAROON = 181
PEACH = 216
YELLOW = 223
GREEN = 151
TEAL = 116
SKY = 116
SAPPHIRE = 117
BLUE = 111
LAVENDER = 147
TEXT = 189
SUBTEXT_1 = 146
SUBTEXT_0 = 146
OVERLAY_2 = 103
OVERLAY_1 = 103
OVERLAY_0 = 243
SURFACE_2 = 241
SURFACE_1 = 239
SURFACE_0 = 237
BASE = 235
MANTLE = 234
CRUST = 233


class CatppuccinMocha(ColorScheme):
    progress_bar_color = BLUE

    def verify_browser(self, context, fg, bg, attr):
        if context.selected:
            attr = bold
        else:
            attr = normal

        if context.empty or context.error:
            bg = RED
            fg = BASE

        if context.border:
            fg = SAPPHIRE

        if context.document:
            fg = MAUVE

        if context.media:
            if context.image:
                fg = YELLOW
            elif context.video:
                fg = RED
            elif context.audio:
                fg = TEAL
            else:
                fg = GREEN

        if context.container:
            attr |= bold
            fg = MAROON

        if context.directory:
            attr |= bold
            fg = BLUE
        elif context.executable and not any(
            (context.media, context.container, context.fifo, context.socket)
        ):
            attr |= bold
            fg = GREEN

        if context.socket:
            attr |= bold
            fg = PINK

        if context.fifo or context.device:
            fg = YELLOW
            if context.device:
                attr |= bold

        if context.link:
            fg = TEAL if context.good else MAUVE

        if context.tag_marker and not context.selected:
            attr |= bold
            fg = TEXT if fg in (RED, PINK, MAROON) else RED

        if not context.selected and (context.cut or context.copied):
            attr |= bold
            fg = OVERLAY_1

        if context.main_column:
            if context.selected:
                attr |= bold
            if context.marked:
                attr |= bold
                fg = YELLOW

        if context.badinfo:
            if attr & reverse:
                bg = PINK
            else:
                fg = PINK

        if context.inactive_pane:
            fg = OVERLAY_1

        # Apply selection last so file-type colors cannot become blue-on-blue.
        if context.selected and not (context.empty or context.error):
            bg = BLUE
            fg = CRUST
            attr |= bold

        return fg, bg, attr

    def verify_titlebar(self, context, fg, bg, attr):
        attr |= bold
        if context.hostname:
            fg = RED if context.bad else GREEN
        elif context.directory:
            fg = BLUE
        elif context.tab:
            if context.good:
                bg = BLUE
                fg = BASE
        elif context.link:
            fg = TEAL

        return fg, bg, attr

    def verify_statusbar(self, context, fg, bg, attr):
        if context.permissions:
            if context.good:
                fg = GREEN
            elif context.bad:
                bg = PINK
                fg = BASE

        if context.marked:
            attr |= bold | reverse
            fg = YELLOW

        if context.frozen:
            attr |= bold | reverse
            fg = TEAL

        if context.message:
            if context.bad:
                attr |= bold
                fg = RED

        if context.loaded:
            bg = self.progress_bar_color
            fg = BASE

        if context.vcsinfo:
            fg = BLUE
            attr &= ~bold

        if context.vcscommit:
            fg = YELLOW
            attr &= ~bold

        if context.vcsdate:
            fg = TEAL
            attr &= ~bold

        return fg, bg, attr

    def verify_taskview(self, context, fg, bg, attr):
        if context.title:
            fg = BLUE

        if context.selected:
            bg = BLUE
            fg = CRUST
            attr |= bold

        if context.loaded:
            if context.selected:
                fg = CRUST
            else:
                bg = self.progress_bar_color
                fg = BASE

        return fg, bg, attr

    def verify_vcsfile(self, context, fg, bg, attr):
        attr &= ~bold

        if context.vcsconflict:
            fg = PINK
        elif context.vcschanged:
            fg = RED
        elif context.vcsunknown:
            fg = RED
        elif context.vcsstaged:
            fg = GREEN
        elif context.vcssync:
            fg = GREEN
        elif context.vcsignored:
            fg = default

        return fg, bg, attr

    def verify_vcsremote(self, context, fg, bg, attr):
        attr &= ~bold

        if context.vcssync or context.vcsnone:
            fg = GREEN
        elif context.vcsbehind:
            fg = RED
        elif context.vcsahead:
            fg = TEAL
        elif context.vcsdiverged:
            fg = PINK
        elif context.vcsunknown:
            fg = RED

        return fg, bg, attr

    def use(self, context):
        fg, bg, attr = default_colors

        if context.reset:
            return default_colors

        if context.in_browser:
            fg, bg, attr = self.verify_browser(context, fg, bg, attr)
        elif context.in_titlebar:
            fg, bg, attr = self.verify_titlebar(context, fg, bg, attr)
        elif context.in_statusbar:
            fg, bg, attr = self.verify_statusbar(context, fg, bg, attr)

        if context.text and context.highlight:
            attr |= reverse

        if context.in_taskview:
            fg, bg, attr = self.verify_taskview(context, fg, bg, attr)

        if context.vcsfile and not context.selected:
            fg, bg, attr = self.verify_vcsfile(context, fg, bg, attr)
        elif context.vcsremote and not context.selected:
            fg, bg, attr = self.verify_vcsremote(context, fg, bg, attr)

        return fg, bg, attr
