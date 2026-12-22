"""Shared UI checks in Windows preview mode; does not certify native Windows APIs.
Run a Vite server on port 1420, then python windows/tests/ui.py.
"""
import json
import os
import struct
from pathlib import Path
from playwright.sync_api import sync_playwright, expect

out = Path(os.environ.get("AFTERGLOW_TEST_OUTPUT", "/tmp/afterglow-windows-ui"))
out.mkdir(parents=True, exist_ok=True)
url = os.environ.get("AFTERGLOW_TEST_URL", "http://127.0.0.1:1420/?platform=windows")
chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
store = "afterglow-linux-preview"

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, executable_path=chrome if os.path.exists(chrome) else None)
    page = browser.new_page(viewport={"width": 1200, "height": 800}, reduced_motion="reduce")
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.goto(url)
    page.wait_for_load_state("networkidle")
    def show(tab):
        if page.locator("#utility-panel").is_visible():
            page.locator("#close-utility").click()
            expect(page.locator("#utility-panel")).not_to_be_visible()
        if not page.locator("#panel").is_visible(): page.locator("#controls").click()
        if tab == "appearance": return
        if tab == "collections":
            page.locator("#appearance-collections").click(); return
        page.locator("#appearance-help").click()
        if page.locator("#notice").is_visible(): page.locator("#dismiss-notice").click()
        if tab == "help": return
        if tab in ["lyrics", "cards", "advanced", "capture"]: page.locator(".other-tools summary").click()
        page.locator(f'[data-tab="{tab}"]').last.click()
    reminder = page.locator("#shortcut-reminder")
    expect(reminder).to_be_visible()
    expect(reminder).to_contain_text("Ctrl + Shift + D")
    reminder.get_by_role("button", name="Dismiss shortcuts").click(position={"x": 6, "y": 12})
    assert reminder.count() == 0
    page.keyboard.press("Control+k")
    expect(page.locator("#panel")).to_be_visible()
    page.locator("#done-panel").click()
    expect(page.locator(".brand")).to_have_count(0)
    expect(page.locator(".top-actions button")).to_have_count(1)
    expect(page.locator(".top-actions #controls")).to_be_visible()
    expect(page.locator(".preview-note")).to_contain_text("Windows")
    page.set_viewport_size({"width": 640, "height": 480})
    rect = page.locator("#demo").bounding_box()
    assert rect["y"] + rect["height"] <= 480, "Demo action clipped at minimum size"
    page.set_viewport_size({"width": 1200, "height": 800})
    page.get_by_role("button", name="Try the silent demo", exact=True).click()
    expect(page.locator("#title")).to_have_text("Afterglow")
    page.locator("#seek").fill("3")
    page.locator("#seek").dispatch_event("change")
    page.evaluate("document.activeElement.blur()");page.keyboard.press("Space")
    expect(page.locator("#graph svg")).to_be_visible()
    paused = page.locator("#time").inner_text()
    page.wait_for_timeout(1100)
    assert page.locator("#time").inner_text() == paused
    expect(page.locator("#lyric-source")).to_be_hidden()

    page.locator("#controls").click()
    expect(page.locator("#panel")).to_have_attribute("data-tab", "appearance")
    expect(page.locator("#panel > .tabs")).not_to_be_visible()
    expect(page.locator("#configure-audio")).to_have_count(0)
    expect(page.locator("#panel-body")).not_to_contain_text("Capture & export")
    for width,height in [(1200,800),(832,762)]:
        page.set_viewport_size({"width":width,"height":height})
        assert page.locator("#panel-body").evaluate('el=>el.scrollHeight<=el.clientHeight+1'), 'Appearance should fit without scrolling'
    page.set_viewport_size({"width":1200,"height":800})
    expect(page.locator("#preview-graph svg")).to_be_visible()
    expect(page.locator("#preview-status")).to_contain_text("Paused preview")
    if page.locator("#notice").is_visible(): page.locator("#dismiss-notice").click()
    page.screenshot(path=str(out / "appearance-preview.png"))
    clock = page.locator('[data-setting="clockSize"]')
    assert clock.get_attribute("min") == "70" and clock.get_attribute("max") == "140"
    page.locator("#customize-clock").click()
    for style in ["Minimal", "Flip", "Rounded", "Glass", "Ring", "Analog", "Classic", "Split", "Editorial", "Orbit"]:
        page.locator(f'.clock-style-choice:has(input[value="{style}"])').click()
        expect(page.locator("#clock")).to_have_attribute("data-style", style)
    for marker in ["diamond", "circle", "triangle", "star", "octagon", "rectangle", "sparkle"]:
        page.locator('[data-setting="marker"]').select_option(marker)
        expect(page.locator("#graph")).to_have_attribute("data-marker", marker)
    page.keyboard.press("Escape")
    show("advanced")
    page.locator('[data-setting="emoji"]').fill("🌙")
    show("appearance")
    page.get_by_role("button", name="Choose color", exact=True).click()
    page.locator("#custom-color-button").click()
    page.locator('[data-setting="tint"]').fill("#22ccaa")
    page.keyboard.press("Escape")
    page.locator('[data-setting="waveAmplitude"]').fill("175")
    page.locator('[data-setting="waveAmplitude"]').dispatch_event("input")
    expect(page.locator("#wave-amplitude-value")).to_have_text("175%")
    page.locator("#save-scene").click()
    expect(page.locator("#save-scene")).to_be_visible()
    show("capture")
    with page.expect_download() as download:
        page.get_by_role("button", name="Export lyric map", exact=True).click()
    download.value.save_as(out / "lyric-map.png")
    with page.expect_download() as screenshot:
        page.locator("#capture-screen-appearance").click()
    screenshot.value.save_as(out / "screenshot.png")
    png = (out / "screenshot.png").read_bytes()
    assert struct.unpack(">II", png[16:24]) == (2400, 1600), "Screenshot must match the actual screen aspect ratio"

    assert struct.unpack(">II", (out / "lyric-map.png").read_bytes()[16:24]) == (1600, 1000)

    show("appearance")
    page.locator("#custom-color-button").click()
    page.locator("#saved-color-name").fill("Moonlight")
    page.get_by_role("button", name="Save this color", exact=True).click()
    expect(page.locator('[data-color-name="0"]')).to_have_value("Moonlight")
    page.locator("#custom-color-button").click()
    page.locator('[data-color-name="0"]').fill("Ocean")
    page.locator('[data-color-name="0"]').press("Tab")
    page.locator('[data-preset="lyrics"]').select_option("#6bb0f7")
    expect(page.locator('[data-setting="tint"]')).to_have_value("#6bb0f7")
    page.locator("#custom-color-button").click()
    page.locator('[data-preset="lyrics"]').select_option("#22ccaa")
    show("collection-manager")
    page.locator("#collection-name").fill("LIKED")
    page.get_by_role("button", name="Create collection", exact=True).click()
    expect(page.locator("#collection-name")).to_have_attribute("aria-invalid", "true")
    assert page.locator(".collection").count() == 2
    show("collections")
    page.locator('[data-membership="liked"]').check()
    expect(page.locator('[data-membership="liked"]')).to_be_checked()
    page.locator('[data-membership="liked"]').uncheck()
    page.locator("#collection-name").fill("Late nights")
    page.locator("#new-collection").click()
    expect(page.locator(".collection-choice").filter(has_text="Late nights").locator("input")).to_be_checked()
    show("collection-manager")
    section = page.locator(".collection").filter(has=page.locator('input[value="Late nights"]'))
    expect(page.locator(".saved-song")).to_have_count(1)
    section.locator('[data-collection-mode]').select_option("album")
    expect(section.locator('[data-collection-mode]')).to_have_value("album")
    section.locator('[data-collection-mode]').select_option("#6bb0f7")
    expect(section.locator('[data-collection-color]')).to_have_value("#6bb0f7")
    show("appearance")
    page.get_by_role("button", name="Album cover", exact=True).click()
    page.get_by_role("button", name="Album cover", exact=True).click()
    page.get_by_role("button", name="Choose color", exact=True).click()
    expect(page.locator('[data-setting="tint"]')).to_have_value("#6bb0f7")
    show("collection-manager")
    section.get_by_role("button", name="Delete collection", exact=True).click()
    deletion = page.get_by_role("dialog", name="Delete Late nights?")
    expect(deletion).to_be_visible()
    expect(page.locator("#cancel-delete")).to_be_focused()
    page.keyboard.press("Escape")
    expect(deletion).to_have_count(0)
    expect(page.locator(".saved-song")).to_have_count(1)
    section.get_by_role("button", name="Delete collection", exact=True).click()
    page.locator("#confirm-delete").click()
    expect(page.locator(".collection")).to_have_count(2)

    show("cards")
    page.locator('[data-card-line="0"]').check()
    page.locator('[data-card-line="1"]').check()
    page.get_by_role("button", name="Save excerpt", exact=True).click()
    expect(page.locator("[data-delete-excerpt]")).to_have_count(1)
    with page.expect_download() as download:
        page.get_by_role("button", name="Export PNG", exact=True).click()
    download.value.save_as(out / "lyric-card.png")
    assert struct.unpack(">II", (out / "lyric-card.png").read_bytes()[16:24]) == (1080, 1350)
    show("help")
    expect(page.get_by_role("heading", name="A little help", exact=True)).to_be_visible()
    assert "MPRIS" not in page.locator("#panel-body").inner_text()
    assert "Wayland" not in page.locator("#panel-body").inner_text()
    page.locator(".other-tools summary").click()
    page.get_by_role("button", name="Enable global shortcuts", exact=True).click()
    expect(page.locator("#notice")).to_contain_text("installed Windows app")

    # Native API availability errors must not break the UI or silently emulate audio.
    show("audio")
    expect(page.locator("#audio-list")).to_contain_text("installed Windows app")
    show("lyrics")
    page.locator("#timing").fill("1.5")
    page.locator("#timing").dispatch_event("input")
    for width, height in [(1440, 900), (1024, 768), (768, 1024), (640, 480)]:
        page.set_viewport_size({"width": width, "height": height})
        assert page.evaluate("document.documentElement.scrollWidth <= innerWidth"), f"Overflow at {width}"
        assert page.locator("#panel").bounding_box()["width"] <= width
        page.locator("#panel-body").evaluate("node => node.scrollTop = node.scrollHeight")
        assert page.locator("#close-panel").is_visible()
    page.set_viewport_size({"width": 1200, "height": 800})
    show("appearance")
    page.locator("#close-panel").click()
    page.screenshot(path=str(out / "demo.png"))
    page.wait_for_timeout(400)
    saved = page.evaluate(f"JSON.parse(localStorage.getItem('{store}'))")
    assert len(saved["excerpts"]) == 1 and saved["timing"]
    assert saved["settings"]["waveAmplitude"] == 175
    assert any(scene.get("waveAmplitude") == 175 for scene in saved["scenes"].values())
    assert saved["colors"] == [{"name": "Ocean", "color": "#22ccaa"}]
    assert all("allowTimedFallback" not in scene for scene in saved["scenes"].values())
    page.reload()
    page.wait_for_load_state("networkidle")
    page.get_by_role("button", name="Try the silent demo", exact=True).click()
    page.locator("#controls").click()
    show("cards")
    expect(page.locator("[data-delete-excerpt]")).to_have_count(1)
    # Invalid saved libraries must be preserved, never overwritten with blank defaults.
    page.evaluate(f"localStorage.setItem('{store}', '{{\"version\":99,\"keep\":\"evidence\"}}')")
    page.reload()
    page.wait_for_load_state("networkidle")
    expect(page.locator("#notice")).to_contain_text("original file has been preserved")
    page.get_by_role("button", name="Try the silent demo", exact=True).click()
    page.locator("#controls").click()
    show("appearance")
    page.get_by_role("button", name="Choose color", exact=True).click()
    page.locator("#custom-color-button").click()
    page.locator('[data-setting="tint"]').fill("#abcdef")
    page.wait_for_timeout(400)
    assert json.loads(page.evaluate(f"localStorage.getItem('{store}')"))["keep"] == "evidence"
    assert not errors, errors
    report = {"passed": True, "browser": "Chromium", "platformMode": "Windows preview", "nativeWindowsRuntime": False, "errors": errors, "artifacts": str(out)}
    (out / "report.json").write_text(json.dumps(report, indent=2))
    print("PASS Windows-mode demo, timing, seven clocks/markers, scenes, cards/maps, collection validation/delete/cancel, persistence, invalid-library preservation, native-unavailable errors and narrow layout")
    browser.close()
