"""Keep bookmarked Streamlit URLs usable without connecting to the database."""

import streamlit as st

st.set_page_config(page_title="暗記カード", page_icon="🧠")


def show_web_entry() -> None:
    """Keep old bookmarks usable without exposing the legacy login."""
    st.title("暗記カード")
    st.info("カードの参照・復習・編集は、GoogleログインでWeb版から利用できます。")
    st.link_button(
        "Web版を開く",
        "https://memorization-web.shusukekitaoka1635.workers.dev",
        type="primary",
    )


routes = [
    st.Page(show_web_entry, title="Web版の案内", url_path=path, default=path == "home")
    for path in ("home", "review", "add", "listen", "manage", "stats", "practice")
]
st.navigation(routes, position="hidden").run()
