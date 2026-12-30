"""Single-line Xcode-style tabs for Kitty."""
import os

from kitty.fast_data_types import get_boss, get_options, truncate_point_for_length, wcswidth
from kitty.tab_bar import as_rgb, color_as_int


def tab_label(tab):
    live = get_boss().tab_for_id(tab.tab_id)
    if live and live.name:
        return live.name
    cwd = live.get_cwd_of_active_window() if live else None
    if not cwd:
        return tab.title
    if cwd == os.path.expanduser('~'):
        return '~'
    return os.path.basename(cwd.rstrip('/')) or '/'


def draw_tab(draw_data, screen, tab, before, max_tab_length, index, is_last, extra_data):
    cursor = screen.cursor
    width = min(max_tab_length, screen.columns - before)
    if width < 1:
        return before

    opts = get_options()
    fg, bg, bold = cursor.fg, cursor.bg, cursor.bold
    accent = as_rgb(color_as_int(opts.active_border_color))
    bar = as_rgb(color_as_int(draw_data.default_bg))
    number = str(index)
    label = ' '.join(tab_label(tab).split()) or '~'
    alert = tab.needs_attention or (not tab.is_active and tab.has_activity_since_last_focus)

    # Give up padding before sacrificing the directory name on narrow tabs.
    spare = width - len(number) - 1 - min(6, wcswidth(label)) - 2 * int(alert)
    divider = not is_last and spare >= 1
    spare -= int(divider)
    pad = ' ' * min(2, max(0, spare // 2))
    number = number[:width]
    remaining = width - len(number) - 2 * len(pad) - int(divider)
    show_dot = alert and remaining >= 4
    available = remaining - 1 - 2 * int(show_dot)
    if available > 0 and wcswidth(label) > available:
        label = label[:truncate_point_for_length(label, available - 1)] + '…'

    screen.draw(pad + number)
    if available > 0:
        screen.draw(' ' + label)
    if show_dot:
        if not tab.is_active:
            cursor.fg = as_rgb(color_as_int(opts.bell_border_color)) if tab.needs_attention else accent
        screen.draw(' •')
    screen.draw(pad)
    if divider:
        cursor.bg = bar
        cursor.bold = False
        border = color_as_int(opts.inactive_border_color)
        cursor.fg = as_rgb(0xcdd0d8 if border == 0xd1d1d6 else border)
        screen.draw(' ' if tab.is_active or (extra_data.next_tab and extra_data.next_tab.is_active) else '│')
    cursor.fg, cursor.bg, cursor.bold = fg, bg, bold
    return cursor.x
