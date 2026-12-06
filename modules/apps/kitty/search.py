"""Search the original window without granting remote control."""


def main(args):
    try:
        return input("Find (empty clears highlights): ")
    except (EOFError, KeyboardInterrupt):
        return None


def handle_result(args, query, target_window_id, boss):
    window = boss.window_id_map.get(target_window_id)
    if window is None or query is None:
        return
    if not query:
        window.remove_marker()
        return
    window.set_marker(("itext", "1", query))
    window.scroll_to_mark(prev=True)
